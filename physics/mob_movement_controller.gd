## Moves a mob with its wandering and chasing behaviour (the client's CVecCtrlMob).
##
## Mobs pick a random direction (or walk towards their target) for a random number of ticks, walkers turn
## around before walking off a walkway, jumpers jump onto ledges and towards targets on other platforms (alpha
## 0x56EA70, v83 CVecCtrlMob 0x9BCA2A). v83 draws from two CRand32 generators per mob ([member random] for
## chasing and everything jumpers decide, [member wander_random] for walkers' wandering); the alpha uses the C
## runtime's rand().
class_name MobMovementController
extends MovementController

## How a mob template moves, from the animations it has ("fly", "jump", "move").
enum MoveAbility {
	STOP,
	WALK,
	JUMP,
	FLY,
}

## Walkers turn around this far before the end of their walkway.
const EDGE_MARGIN: float = 20.0
## Classic World: a jump's landing probes, ahead of the mob, and how far from home they may reach.
const JUMP_PROBE_NEAR: int = 4
const JUMP_PROBE_FAR: int = 50
const HOME_RANGE: int = 400
## Margin kept inside a jumper's allowed horizontal range.
const RANGE_MARGIN: int = 20
## Distance ahead in which jumpers look for a wall to jump onto.
const WALL_LOOKAHEAD: float = 40.0
## A flyer steers on an axis only while it is at least this far from its destination (v83 0x9BD799).
const FLY_STEER_DISTANCE: int = 10
## A flyer has arrived within this many pixels of its destination.
const FLY_ARRIVAL: int = 11
## A chasing flyer picks a new point once its target is this far from the current one.
const FLY_TARGET_LEASH: int = 150
## A flyer pushed back from the map bounds heads this far back inside.
const FLY_BOUNCE: int = 30
## Within this horizontal distance a chasing mob keeps its current direction.
const CHASE_HOLD_DISTANCE: int = 100
## Base and random chase duration after being provoked, in milliseconds.
const CHASE_TIME_MS: int = 180000
const CHASE_TIME_RANDOM_MS: int = 60000
## Chase time is cut to 3-6 seconds when the mob gets stuck.
const STUCK_CHASE_TIME_MS: int = 3000
## Mobs think (and count their decision timers) once per this many milliseconds, while they move every tick;
## decision durations are converted from milliseconds to AI steps by dividing by it.
const AI_INTERVAL_MS: int = 90
const DECISION_DIVISOR: int = AI_INTERVAL_MS
## Largest value of the C runtime's rand().
const RAND_MAX: int = 32767
## v83: a chunk is simulated in AI steps of this length (CVecCtrlMob vtable +36, 0x9BBC89) ...
const CHUNK_STEP_MS: int = 90
## ... at most this many per chunk (CMob 0x66B6FC).
const MAX_CHUNK_STEPS: int = 55
## Actions shorter than this don't hold the mob still (CMob 0x66B6FC).
const MIN_HOLD_MS: int = 90
## A hit pushes the mob away at this speed (px/s), slowing by this deceleration (divided by its mass), for basic
## attacks (knockback type 1, 0x66B6FC).
const HIT_KNOCKBACK_SPEED: float = 130.0
const HIT_KNOCKBACK_DECELERATION: float = 40000.0

var move_ability: MoveAbility = MoveAbility.STOP
## Foothold group the mob spawned in; jumpers stay within it and their current group.
var home_group: int = 0
## Controller of the character being chased, or null while wandering.
var target: MovementController
## Classic World: where the mob spawned and the foothold it spawned on (null for none: bosses and mobs
## without a spawn point). It keeps idle jumps near home and lets jumpers drop through footholds
## (CVecCtrlMob +4272..+4284, set by CMob::CreateVecCtrl 0x141CAE209 from the spawn).
var home := Vector2i.ZERO
var home_foothold: Foothold
## True while the mob cannot move (stunned, frozen...).
var stunned: bool = false

## v83 generator for chasing and jumpers' decisions (CVecCtrlMob +608).
var random := CRand32.new(randi(), randi(), randi())
## v83 generator for walkers' wandering (CVecCtrlMob +700).
var wander_random := CRand32.new(randi(), randi(), randi())
## Remaining chase time in milliseconds.
var chase_ms: int = 0
## Current walking direction (-1, 0, 1); input may differ briefly (turning at walkway ends).
var direction: int = 0
## AI steps until the next decision.
var decision_ticks: int = 0
## Time since the last AI step.
var ai_elapsed_ms: int = 0

## v83 flyer generators (CVecCtrlMob +656, +752, +796, +856, +900, +944): the foothold group to roam, the
## offset from a chased target, and the foothold, position along it and height above it to fly to.
var area_random := CRand32.new(randi(), randi(), randi())
var chase_x_random := CRand32.new(randi(), randi(), randi())
var chase_y_random := CRand32.new(randi(), randi(), randi())
var foothold_random := CRand32.new(randi(), randi(), randi())
var offset_random := CRand32.new(randi(), randi(), randi())
var height_random := CRand32.new(randi(), randi(), randi())
## Flyers: the point being flown to, whether it is still being headed for, the foothold group being roamed
## (-1 while chasing) and the decisions left before roaming elsewhere (or before giving up a chase).
var fly_destination := Vector2i.ZERO
var fly_heading: bool = false
var fly_group: int = -1
var fly_counter: int = 0

var _alpha_random := RandomNumberGenerator.new()
var _jump_check_pending: bool = false
var _jump_check_y: int = 0


## Configures the mob's movement for its template.
func setup(ability: MoveAbility, spawn_group: int, movement: MovementAttributes) -> void:
	move_ability = ability
	home_group = spawn_group
	attributes = movement


## Makes [param at], on [param on], the mob's home (Classic World).
func set_home(at: Vector2i, on: Foothold) -> void:
	home = at
	home_foothold = on


## Classic World: whether a jump in [param towards] (-1, 1; 0 always can) has somewhere to go
## (CVecCtrlMob 0x142BAFDC0): it probes 4 and 50 px ahead, and can when both find ground to land on, within
## 70 and 90 px below, or ledges within 75 and 100 px above. Near a home the probes must stay within
## [constant HOME_RANGE] of it, the landing search reaches at least home height + 75 / + 100, and ledges may
## be at most 100 px above home.
func can_jump_toward(towards: int) -> bool:
	if towards == 0:
		return true
	var at_x: int = int(x)
	var at_y: int = int(y)
	var near_x: int = at_x + (JUMP_PROBE_NEAR if towards > 0 else -JUMP_PROBE_NEAR)
	var far_x: int = at_x + (JUMP_PROBE_FAR if towards > 0 else -JUMP_PROBE_FAR)
	var near_depth: int = at_y + 70
	var far_depth: int = at_y + 90
	if home_foothold != null:
		if absi(near_x - home.x) > HOME_RANGE or absi(far_x - home.x) > HOME_RANGE:
			return false
		near_depth = maxi(home.y + 75, near_depth)
		far_depth = maxi(home.y + 100, far_depth)
	var below: bool = space.find_foothold_below(near_x, at_y, near_depth)[0] != null \
			and space.find_foothold_below(far_x, at_y, far_depth)[0] != null
	var near_ledge: Foothold = space.find_floor_at_or_above(near_x, at_y, at_y - 75)[0]
	var far_ledge: Foothold = space.find_floor_at_or_above(far_x, at_y, at_y - 100)[0]
	var above: bool = near_ledge != null and far_ledge != null
	var low_enough: bool = true
	if home_foothold != null and above:
		var highest: int = mini(mini(near_ledge.y1, near_ledge.y2), mini(far_ledge.y1, far_ledge.y2))
		low_enough = highest >= home.y - 100
	if below:
		return not above or low_enough
	return above and low_enough


## Classic World: whether a jumper can drop through its foothold (CVecCtrlMob 0x142BB0FA0): there is a
## foothold from 5 px below it down to home height + 80 (at most 200 px down). Without a home the search
## ends above where it starts, so it never can.
func can_drop_down() -> bool:
	var at_y: int = int(y)
	var deepest: int = mini(home.y + 80, at_y + 200) if home_foothold != null else at_y
	return space.find_foothold_below(int(x), at_y + 5, deepest)[0] != null


## Starts chasing [param chased] (or stops when null) for a random 180-240 seconds.
func set_target(chased: MovementController) -> void:
	if chased == null:
		target = null
		return
	chase_ms = _chase_rand() % CHASE_TIME_RANDOM_MS + CHASE_TIME_MS
	if target == null:
		target = chased
		direction = 0
		decision_ticks = 0


## Starts the next chunk from the drawn copy's state (v83 CMob 0x66B6FC: CVecCtrlMob::SetState 0x9BBD3D): the
## state is taken as whole numbers, the chase and the direction / flying decisions start over, and a new path
## is recorded.
func begin_chunk(chunk_x: int, chunk_y: int, chunk_vx: int, chunk_vy: int, action: int,
		on_foothold: Foothold) -> void:
	place(chunk_x, chunk_y, chunk_vx, chunk_vy, action, on_foothold)
	target = null
	direction = 0
	decision_ticks = 0
	fly_destination = Vector2i.ZERO
	fly_heading = false
	fly_group = 0
	fly_counter = 0
	ai_elapsed_ms = 0
	if path == null:
		path = MovePath.new()
	path.begin(int(x), int(y), int(vx), int(vy))


## Simulates AI steps until the path is ready to send (at most [constant MAX_CHUNK_STEPS]).
func simulate_chunk() -> void:
	for step: int in MAX_CHUNK_STEPS:
		if path.is_ready_to_send(move_ability == MoveAbility.FLY):
			return
		work(CHUNK_STEP_MS)


func update(elapsed_ms: int) -> void:
	ai_elapsed_ms += elapsed_ms
	if ai_elapsed_ms >= AI_INTERVAL_MS:
		ai_elapsed_ms -= AI_INTERVAL_MS
		_think(AI_INTERVAL_MS)
	super.update(elapsed_ms)


## Runs one AI step: picks the direction/jumps and counts down the chase.
func _think(elapsed_ms: int) -> void:
	if stunned:
		input_x = 0
		input_y = 0
		move_action = _resolve_move_action(0, 0, move_action)
	else:
		match move_ability:
			MoveAbility.WALK:
				_think_wander()
			MoveAbility.FLY:
				if ClientRules.alpha:
					_think_wander()
				else:
					_think_flyer()
			MoveAbility.JUMP:
				_think_jumper()
	if target != null:
		chase_ms -= elapsed_ms
		if chase_ms < 0:
			set_target(null)


func _resolve_move_action(horizontal: int, _vertical: int, current: int) -> int:
	var facing_left: bool = MoveAction.is_facing_left(current)
	match move_ability:
		MoveAbility.STOP:
			return MoveAction.make(MoveAction.STAND, horizontal < 0 if horizontal != 0 else facing_left)
		MoveAbility.WALK:
			return _walk_or_stand(horizontal, facing_left)
		MoveAbility.JUMP:
			if foothold != null:
				return _walk_or_stand(horizontal, facing_left)
			return MoveAction.make(MoveAction.JUMP, horizontal < 0 if horizontal != 0 else facing_left)
		MoveAbility.FLY:
			return MoveAction.make(MoveAction.FLY, horizontal < 0 if horizontal != 0 else facing_left)
	return 0


func _walk_or_stand(horizontal: int, facing_left: bool) -> int:
	if horizontal != 0:
		return MoveAction.make(MoveAction.WALK, horizontal < 0)
	return MoveAction.make(MoveAction.STAND, facing_left)


func _think_wander() -> void:
	if decision_ticks <= 0:
		_set_direction(_pick_direction())
	decision_ticks -= 1


func _think_jumper() -> void:
	if not ClientRules.alpha:
		_think_jumper_v83()
		return
	if foothold != null and _should_jump_at_wall():
		jump_requested = true
		decision_ticks -= 1
		return
	if foothold != null and target != null:
		var target_group: int = target.group
		if foothold.group != target_group and int(target.y) < y:
			var reach: Vector2i = space.get_group_range(target_group)
			if reach.x < x and reach.y > x and _chase_rand() % 3 == 0:
				direction = 0
				decision_ticks = 0
				jump_requested = true
				decision_ticks -= 1
				return
	if foothold != null and decision_ticks <= 0:
		if target == null and _chase_rand() % 5 == 0:
			_jump()
			decision_ticks -= 1
			return
		_set_direction(_pick_direction())
	decision_ticks -= 1


## v83 jumping (0x9BCF48): wall and chase jumps only while a decision is still running, and a turn-around
## when such a jump left the mob at the same height. Classic World (0x142B7B430) only takes an idle jump with
## somewhere to land ([method can_jump_toward]), and otherwise, with another one in five, drops through its
## foothold when it can ([method can_drop_down]).
func _think_jumper_v83() -> void:
	if foothold != null:
		if _jump_check_pending:
			_jump_check_pending = false
			if input_x != 0 and round_half_up(y) == _jump_check_y:
				_steer(-input_x)
		if _should_jump_at_wall() and decision_ticks > 0:
			_jump_and_check()
		elif target == null:
			if decision_ticks <= 0:
				if ClientRules.classic_world:
					if random.next() % 5 == 0 and can_jump_toward(direction):
						request_jump()
					elif random.next() % 5 == 0 and can_drop_down():
						request_drop(foothold)
					else:
						_set_direction(_pick_direction())
				elif random.next() % 5 != 0:
					_set_direction(_pick_direction())
				else:
					request_jump()
		elif not _chase_jump() and decision_ticks <= 0:
			_set_direction(_pick_direction())
	decision_ticks -= 1


## Jumps towards a chased target standing on a higher foothold group above the mob (one in three times).
## Returns true when it jumped.
func _chase_jump() -> bool:
	if decision_ticks <= 0 or foothold.group == target.group or _target_position().y >= y:
		return false
	var reach: Vector2i = space.get_group_range(target.group)
	if not (reach.x < x and x < reach.y) or random.next() % 3 != 0:
		return false
	direction = 0
	decision_ticks = 0
	_jump_and_check()
	return true


## Requests a jump and checks on the next AI step whether it got the mob off its height (v83 0x9BD43A).
func _jump_and_check() -> void:
	_jump_check_pending = true
	request_jump()
	_jump_check_y = round_half_up(y)


## v83 flying (0x9BD799): heads for a point near the target, or for a random point above a random foothold of
## a randomly chosen foothold group, rising with jumps; picks the next point on arrival.
func _think_flyer() -> void:
	if fly_heading:
		var horizontal: int = 0
		if absi(int(fly_destination.x - x)) >= FLY_STEER_DISTANCE:
			horizontal = 1 if fly_destination.x >= x else -1
		var vertical: int = 0
		if absi(int(fly_destination.y - y)) >= FLY_STEER_DISTANCE:
			if fly_destination.y < y and _jump():
				# Flaps right away, before steering (0x9B2202), so the jump keeps the old facing.
				_record_path_event(MovePath.KIND_JUMP)
		else:
			vertical = -1
		input_x = horizontal
		input_y = vertical
		move_action = _resolve_move_action(horizontal, vertical, move_action)
		var here := Vector2i(int(x), int(y))
		var arrival := Rect2i(fly_destination - Vector2i.ONE * FLY_ARRIVAL, Vector2i.ONE * FLY_ARRIVAL * 2)
		var leash := Rect2i(fly_destination - Vector2i.ONE * FLY_TARGET_LEASH, Vector2i.ONE * FLY_TARGET_LEASH * 2)
		if arrival.has_point(here) or (target != null and not leash.has_point(_target_position())):
			fly_heading = false
	if fly_heading:
		return
	if target != null:
		if fly_counter == 0:
			fly_counter = random.next() % 60 + 60
		var chased: Vector2i = _target_position()
		fly_destination = Vector2i(chased.x + chase_x_random.next() % 240 - 120,
				chased.y + chase_y_random.next() % 80 - 40)
		fly_group = -1
		fly_counter -= 1
		fly_heading = true
		if fly_counter <= 0:
			set_target(null)
		return
	if fly_counter <= 0 or fly_group < 0:
		var pick: int = area_random.next()
		if not space.group_order.is_empty():
			pick %= space.group_order.size()
		fly_group = space.group_order[pick]
		var reach: Vector2i = space.get_group_range(fly_group)
		fly_counter = (reach.y - reach.x + random.next() % 200 + 40) >> 3
	var footholds: Array = space.group_footholds[fly_group]
	var index: int = foothold_random.next()
	if not footholds.is_empty():
		index %= footholds.size()
	var on: Foothold = footholds[index]
	var length: int = int(on.length)
	var along: int = offset_random.next()
	if length > 0:
		along %= length
	fly_destination.x = int(on.direction_x * along + on.x1)
	fly_destination.y = int(on.direction_y * along + float(height_random.next() % 60) + on.y1 - 50.0)
	fly_counter -= 1
	fly_heading = true


## Returns the next direction and resets the decision countdown, chasing the target when there is one.
func _pick_direction() -> int:
	if target != null:
		@warning_ignore("integer_division")
		decision_ticks = (_chase_rand() % 400 + 800) / DECISION_DIVISOR
		if direction != 0 and absi(int(_target_position().x - x)) < CHASE_HOLD_DISTANCE:
			if ClientRules.alpha:
				return direction
			# v83 turns a mob pinned against its movement bounds.
			if x == left:
				return 1
			if x == right:
				return -1
			return direction
		return 1 if _target_position().x >= x else -1
	@warning_ignore("integer_division")
	decision_ticks = (_wander_rand() % 2000 + 1000) / DECISION_DIVISOR
	return _wander_rand() % 3 - 1


## Sets the wandering direction and steers towards it.
func _set_direction(new_direction: int) -> void:
	direction = new_direction
	_steer(new_direction)


## Changes the current input only; the wandering direction is kept.
func _steer(horizontal: int) -> void:
	input_x = horizontal
	input_y = 0
	move_action = _resolve_move_action(horizontal, 0, move_action)


## Returns true when a jumper walks towards a rising wall it should jump onto; turns it around instead
## when it is already pressed against one.
func _should_jump_at_wall() -> bool:
	if input_x == 0:
		return false
	var heading: float = input_x
	var ahead: float = foothold_distance if heading < 0.0 else foothold.length - foothold_distance
	var lookahead: float = WALL_LOOKAHEAD - ahead
	var segment: Foothold = foothold
	var wall: Foothold = null
	while lookahead > 0.0:
		segment = segment.next if heading >= 0.0 else segment.prev
		if segment == null:
			return false
		if not segment.is_floor():
			wall = segment
			break
		lookahead = lookahead - segment.length
	if wall == null or wall.direction_y * heading >= 0.0:
		return false
	var adjacent: Foothold = foothold.next if input_x >= 0 else foothold.prev
	if adjacent == null or adjacent.is_floor() or adjacent.direction_y * heading >= 0.0:
		return true
	var pressed_against: bool = (foothold_distance < 1.0) if input_x < 0 \
			else (foothold.length - 1.0 < foothold_distance)
	if pressed_against:
		_steer(-input_x)
		return false
	return true


func _collision_detect_walk(start_distance: float, start_speed: float) -> bool:
	var moved: float = foothold_distance - start_distance
	if moved == 0.0:
		return super._collision_detect_walk(start_distance, start_speed)
	match move_ability:
		MoveAbility.WALK:
			if _stop_at_edge(moved):
				_shorten_chase()
		MoveAbility.JUMP:
			var result: Variant = _keep_jumper_in_range(moved, start_distance, start_speed)
			if result != null:
				return result
	return super._collision_detect_walk(start_distance, start_speed)


func _collision_detect_float(start_x: float, start_y: float, start_vx: float, start_vy: float,
		first_pass: bool) -> bool:
	if move_ability == MoveAbility.FLY and not ClientRules.alpha:
		_keep_flyer_inside()
		return false
	if move_ability == MoveAbility.JUMP:
		var reach: Vector2i = _jumper_range(last_foothold.group if last_foothold != null else home_group)
		if x < reach.x:
			x = reach.x
			if direction != 0:
				_steer(1)
		elif x > reach.y:
			x = reach.y
			if direction != 0:
				_steer(-1)
	return super._collision_detect_float(start_x, start_y, start_vx, start_vy, first_pass)


## v83 flyers pass through footholds; they are only kept inside the map, heading back in when pushed (0x9BE14F).
func _keep_flyer_inside() -> void:
	var pushed_x: bool = false
	if x < left or x > right - 1:
		x = clampf(x, left, right - 1)
		pushed_x = true
	var pushed_y: bool = false
	if y < top or y > bottom - 1:
		y = clampf(y, top, bottom - 1)
		pushed_y = true
	if pushed_x:
		fly_destination.x = int(x + FLY_BOUNCE if x == left else x - FLY_BOUNCE)
	if pushed_y:
		fly_destination.y = int(y + FLY_BOUNCE if y == top else y - FLY_BOUNCE)


## Stops a walker short of the end of its walkway and turns it around. Returns true when it stopped. Classic
## World walks on off the end while chasing, or when [method can_jump_toward] finds ground ahead
## (CVecCtrlMob::CollisionDetectWalk 0x142B49070).
func _stop_at_edge(moved: float) -> bool:
	var on: Foothold = foothold
	var beyond: Foothold = on.prev if moved <= 0.0 else on.next
	if beyond != null and beyond.is_floor():
		return false
	if ClientRules.classic_world and (target != null or can_jump_toward(-1 if moved < 0.0 else 1)):
		return false
	if moved > 0.0 and on.length - foothold_distance >= EDGE_MARGIN:
		return false
	if moved < 0.0 and foothold_distance >= EDGE_MARGIN:
		return false
	foothold_distance = clampf(EDGE_MARGIN if moved <= 0.0 else on.length - EDGE_MARGIN, 0.0, on.length)
	foothold_speed = 0.0
	if direction != 0:
		_steer(-1 if moved > 0.0 else 1)
	return true


## Keeps a jumper inside its range and decides whether it jumps off walkway ends. Returns the collision
## result when it overrides the walk, or null to continue with the normal walk resolution.
func _keep_jumper_in_range(moved: float, start_distance: float, start_speed: float) -> Variant:
	var on: Foothold = foothold
	var reach: Vector2i = _jumper_range(on.group)
	var walk_x: float = on.direction_x * foothold_distance + on.x1
	if walk_x > reach.y or walk_x < reach.x:
		var bound: int = reach.x if moved <= 0.0 else reach.y
		foothold_speed = 0.0
		foothold_distance = (bound - on.x1) / on.direction_x
		if direction != 0:
			_steer(-1 if moved > 0.0 else 1)
		_shorten_chase()
		return null
	var beyond: Foothold = null
	if moved < 0.0 and foothold_distance < 0.0:
		beyond = on.prev
	elif moved > 0.0 and on.length < foothold_distance:
		beyond = on.next
	else:
		return null
	if beyond != null and beyond.is_floor():
		return null
	if beyond != null and beyond.direction_y * moved > 0.0:
		if (target == null or target.group == group) \
				and ((moved < 0.0 and reach.x < on.x1) or (moved > 0.0 and reach.y > on.x2)):
			return null
	if target != null and _target_position().y > y and _chase_rand() % 2 != 0:
		return null
	foothold_distance = start_distance
	foothold_speed = start_speed
	jump_requested = true
	return false


## Returns the horizontal range a jumper may roam: its home group joined with [param current_group],
## shrunk by the margin when wide enough.
func _jumper_range(current_group: int) -> Vector2i:
	var current: Vector2i = space.get_group_range(current_group)
	var spawned: Vector2i = space.get_group_range(home_group)
	var low: int = mini(current.x, spawned.x)
	var high: int = maxi(current.y, spawned.y)
	if high - low > 2 * RANGE_MARGIN:
		low += RANGE_MARGIN
		high -= RANGE_MARGIN
	return Vector2i(low, high)


func _shorten_chase() -> void:
	if target != null:
		chase_ms = mini(chase_ms, _chase_rand() % STUCK_CHASE_TIME_MS + STUCK_CHASE_TIME_MS)


## Where the chased character is for the AI: its current position rounded like the client shows it
## (CUserLocal +0x116C).
func _target_position() -> Vector2i:
	return target.get_snapshot(0.0)


## Next value for chasing and jumper decisions.
func _chase_rand() -> int:
	return _alpha_random.randi_range(0, RAND_MAX) if ClientRules.alpha else random.next()


## Next value for a walker's wandering (jumpers wander with the chase generator in v83).
func _wander_rand() -> int:
	if ClientRules.alpha:
		return _alpha_random.randi_range(0, RAND_MAX)
	return wander_random.next() if move_ability != MoveAbility.JUMP else random.next()
