## Moves the local character's pet after its owner (decomp/spec/pets.md "Movement" 1, rewritten 2026-10-28). The pet
## aims [constant AHEAD] px to the side its owner faces. At or beyond the stop distance ([constant STOP_DISTANCE],
## [constant SETTLED_STOP_DISTANCE] once the target has been still for [constant SETTLE_MS] and the pet is right of it)
## a pet that stood still last tick, or one farther than [constant REACH] + [constant REACH_SLACK], heads for the
## target, else it keeps last tick's input; inside it the pet stands, except that after the target has been still
## for [constant SETTLE_MS] it creeps to within [constant CREEP_DISTANCE]. It walks on its owner's shoe at
## (1 + r) / 2 of its walk speed, r = distance / stop distance. It jumps (the owner's jump) toward an owner above on
## another platform, up a rising wall ahead, and at a ledge when the owner is level or above (else half the time it
## walks off); it down-jumps to an owner level or below on another platform. It warps to the owner when the owner is
## outside x ± [constant WARP_X] / y ± [constant WARP_Y] of it and near the ground, or after [constant AIR_WARP_MS]
## without a foothold. On the owner's ladder or rope it warps to the owner's spot and climbs with them; when the owner
## leaves it, the pet stays on it [constant LADDER_WAIT_MS] (in the jump action) and jumps off the way the owner did. With the auto-move skill it walks to
## [member drop_x] instead while one is set (pets.md "Pickup" 3). Like the player's, it records its path for the
## others. In a house set to Roam Freely ([member roaming]) it wanders on its own instead ([method _roam]).
class_name PetMovementController
extends MovementController

## Emitted when the pet warps to its owner (the warp effect plays).
signal warped

const AHEAD: int = 60
const STOP_DISTANCE: int = 100
const SETTLED_STOP_DISTANCE: int = 40
## A pet whose x moved last tick heads for the target only past this + [constant REACH_SLACK] (150 for the
## long-range pets).
const REACH: int = 60
const LONG_REACH: int = 150
const REACH_SLACK: int = 20
const LONG_RANGE_PETS: Array[int] = [5000023, 5000032]
const SETTLE_MS: int = 3000
const CREEP_DISTANCE: int = 10
## The 3 s creep restarts only when the pet moved less than this last tick.
const CREEP_RESTART_MOVED: float = 5.0
## The target is clamped to the owner's platform when the ground under it is this far below the owner.
const TARGET_DROP_LIMIT: int = 30
const WALL_AHEAD: int = 40
const WATER_BELOW: int = 50
const WARP_X: int = 800
const WARP_Y: int = 200
## The owner must be this close above the ground for a warp.
const WARP_GROUND: int = 50
const AIR_WARP_MS: int = 5000
## The pet stays on the ladder this long after its owner left it (7 ticks; RE 2026-10-28, pets.md "Movement").
const LADDER_WAIT_MS: int = 210
## Stops this close to a ledge.
const LEDGE_MARGIN: float = 4.0
## The hop off a ladder toward the owner (px/s; assumed).
const LADDER_HOP_VX: float = 120.0
const LADDER_HOP_VY: float = -200.0
## Roam Freely (Home Management's PET BEHAVIOR 1): Etc/HousingPetBehavior.img's values. CW's roaming pet is
## undecompiled (its pathfinder walks links, jumps across, climbs ladders: the strings in bindiff 2026-10-21); the
## clone's reading of the keys is assumed: a target on the pet's platform (edgeMargin from its ends, at least
## minTargetDist away; hungry, at most hungryMaxTargetDist), or now and then (ownerTargetChance %, hungry
## hungryOwnerTargetChance %) a spot within ownerTargetRange of the owner, reached like following; arrived within
## arriveDist, it idles (weight 70, 1-3 s) or jumps in place (weight 30, hungry x 10 %; 2-4 jumps 300 ms apart), and
## gives a target up after moveTimeout. An owner over follow/maxDist away for follow/graceTime calls it back (a warp).
const ROAM_EDGE_MARGIN: float = 15.0
const ROAM_MIN_TARGET_DIST: float = 40.0
const ROAM_ARRIVE_DIST: float = 4.0
const ROAM_MOVE_TIMEOUT_MS: int = 20000
const ROAM_OWNER_TARGET_CHANCE: int = 10
const ROAM_OWNER_TARGET_RANGE: float = 80.0
const ROAM_HUNGRY_MAX_TARGET_DIST: float = 150.0
const ROAM_HUNGRY_OWNER_TARGET_CHANCE: int = 60
const ROAM_IDLE_WEIGHT: int = 70
const ROAM_IDLE_MIN_MS: int = 1000
const ROAM_IDLE_MAX_MS: int = 3000
const ROAM_HOP_WEIGHT: int = 30
const ROAM_HOP_MIN_COUNT: int = 2
const ROAM_HOP_MAX_COUNT: int = 4
const ROAM_HOP_INTERVAL_MS: int = 300
const ROAM_HOP_HUNGRY_RATE: int = 10
const ROAM_FOLLOW_MAX_DIST: float = 1000.0
const ROAM_FOLLOW_GRACE_MS: int = 5000

enum RoamState {
	PICK,
	WALK,
	IDLE,
	HOP,
}

## The owner's movement.
var followed: MovementController
## The x of the drop the pet walks to (auto-move), or NAN to follow the owner.
var drop_x: float = NAN
## The pet's item id (the long-range pets start walking farther away).
var pet_id: int = 0
## The ledge coin flip's generator (seedable for tests).
var random := RandomNumberGenerator.new()
var _air_ms: int = 0
var _left_ladder_ms: int = -1
## The way the owner jumped off the ladder (−1, 0, 1): the pet hops off the same way.
var _ladder_exit: int = 0
var _direction: int = 0
## The target x and how long it has stayed there.
var _target_x: float = NAN
var _target_still_ms: int = 0
var _tick_ms: int = 0
## The pet's x at the last steering tick (NAN before the first).
var _last_x: float = NAN
## Whether the pet roams on its own (a house set to Roam Freely) instead of following.
var roaming: bool = false
## Whether the pet is hungry (its fullness low): it roams closer and seeks its owner more.
var hungry: bool = false
var roam_state: RoamState = RoamState.PICK
## The roam target's x (a spot on the pet's platform), unused while heading for the owner.
var _roam_target_x: float = 0.0
## Whether the roam target is the owner (their x + [member _roam_owner_offset]).
var _roam_to_owner: bool = false
var _roam_owner_offset: float = 0.0
## How long the pet has walked to its target, waits in the idle / hop state, and hops left.
var _roam_walk_ms: int = 0
var _roam_wait_ms: int = 0
var _roam_hops: int = 0
## How long the owner has been over [constant ROAM_FOLLOW_MAX_DIST] away.
var _roam_far_ms: int = 0


func _init(physical_space: PhysicalSpace, owner_movement: MovementController) -> void:
	super(physical_space)
	followed = owner_movement


## Starts the pet by its owner, facing like them.
func place_by_owner() -> void:
	place(
		int(followed.x),
		int(followed.y),
		0.0,
		0.0,
		MoveAction.make(MoveAction.STAND, MoveAction.is_facing_left(followed.move_action)),
		followed.foothold,
	)


func update(elapsed_ms: int) -> void:
	_tick_ms = elapsed_ms
	if roaming and ladder_rope == null:
		_update_roaming(elapsed_ms)
		return
	roam_state = RoamState.PICK
	_roam_far_ms = 0
	if _follow_ladder(elapsed_ms):
		_record_path(elapsed_ms)
		return
	var dx: float = followed.x - x
	var dy: float = followed.y - y
	if (absf(dx) > WARP_X or absf(dy) > WARP_Y) and _is_owner_near_ground():
		_warp()
		_record_path(elapsed_ms)
		return
	_air_ms = 0 if foothold != null else _air_ms + elapsed_ms
	if _air_ms >= AIR_WARP_MS:
		_warp()
		_record_path(elapsed_ms)
		return
	# The pet moves on its owner's shoe (pets.md "Movement" 3).
	attributes.walk_jump = followed.attributes.walk_jump
	var walk_off: bool = _steer()
	if not walk_off:
		_brake_at_ledge(elapsed_ms)
	super.update(elapsed_ms)
	# The base only picks the action on landing; a pet picks it every update, like an NPC.
	move_action = _resolve_move_action(input_x, 0, move_action)


## A roaming update: called back by a far owner, warped after [constant AIR_WARP_MS] in the air, else [method _roam]
## steers on the owner's shoe at the owner's walk speed.
func _update_roaming(elapsed_ms: int) -> void:
	var far: bool = Vector2(followed.x - x, followed.y - y).length() > ROAM_FOLLOW_MAX_DIST
	_roam_far_ms = _roam_far_ms + elapsed_ms if far else 0
	_air_ms = 0 if foothold != null else _air_ms + elapsed_ms
	if _roam_far_ms >= ROAM_FOLLOW_GRACE_MS or _air_ms >= AIR_WARP_MS:
		_roam_far_ms = 0
		roam_state = RoamState.PICK
		_warp()
		_record_path(elapsed_ms)
		return
	attributes.walk_jump = followed.attributes.walk_jump
	attributes.walk_speed = followed.attributes.walk_speed
	var walk_off: bool = _roam(elapsed_ms)
	if not walk_off:
		_brake_at_ledge(elapsed_ms)
	super.update(elapsed_ms)
	move_action = _resolve_move_action(input_x, 0, move_action)


## Roam Freely's steering for this tick (see [constant ROAM_EDGE_MARGIN]); true when the pet walks off a ledge.
func _roam(elapsed_ms: int) -> bool:
	input_y = 0
	if foothold == null:
		input_x = _direction
		return true
	var walk_off: bool = false
	match roam_state:
		RoamState.PICK:
			_pick_roam_target()
		RoamState.IDLE:
			_direction = 0
			_roam_wait_ms -= elapsed_ms
			if _roam_wait_ms <= 0:
				roam_state = RoamState.PICK
		RoamState.HOP:
			# The interval runs on the ground only, so each jump waits for the landing.
			_direction = 0
			_roam_wait_ms -= elapsed_ms
			if _roam_wait_ms <= 0:
				if _roam_hops <= 0:
					roam_state = RoamState.PICK
				else:
					request_jump()
					_roam_hops -= 1
					_roam_wait_ms = ROAM_HOP_INTERVAL_MS
		RoamState.WALK:
			walk_off = _walk_to_roam_target(elapsed_ms)
	input_x = _direction
	return walk_off


## Picks the next target: the owner now and then, else a spot on the pet's platform; a rest when none is far enough.
func _pick_roam_target() -> void:
	_roam_walk_ms = 0
	var owner_chance: int = ROAM_HUNGRY_OWNER_TARGET_CHANCE if hungry else ROAM_OWNER_TARGET_CHANCE
	if random.randi_range(1, 100) <= owner_chance:
		_roam_to_owner = true
		_roam_owner_offset = random.randf_range(-ROAM_OWNER_TARGET_RANGE, ROAM_OWNER_TARGET_RANGE)
		roam_state = RoamState.WALK
		return
	_roam_to_owner = false
	var run: Vector2 = _get_run_range(foothold)
	var low: float = run.x + ROAM_EDGE_MARGIN
	var high: float = run.y - ROAM_EDGE_MARGIN
	if hungry:
		low = maxf(low, x - ROAM_HUNGRY_MAX_TARGET_DIST)
		high = minf(high, x + ROAM_HUNGRY_MAX_TARGET_DIST)
	var left_room: float = maxf(0.0, x - ROAM_MIN_TARGET_DIST - low)
	var right_room: float = maxf(0.0, high - x - ROAM_MIN_TARGET_DIST)
	if left_room + right_room <= 0.0:
		_start_roam_rest()
		return
	var pick: float = random.randf() * (left_room + right_room)
	_roam_target_x = low + pick if pick < left_room else x + ROAM_MIN_TARGET_DIST + pick - left_room
	roam_state = RoamState.WALK


## Walks toward the target; arrived, it rests; past [constant ROAM_MOVE_TIMEOUT_MS] it picks another. The owner as
## the target is reached across platforms the way following does (jumps up, down-jumps, jumps or walks off ledges).
func _walk_to_roam_target(elapsed_ms: int) -> bool:
	_roam_walk_ms += elapsed_ms
	var target: float = _roam_target_x
	var other_platform: bool = false
	if _roam_to_owner:
		target = followed.x + _roam_owner_offset
		if followed.foothold != null:
			var platform: Vector2 = _get_run_range(followed.foothold)
			target = clampf(target, platform.x + ROAM_EDGE_MARGIN, platform.y - ROAM_EDGE_MARGIN)
			other_platform = _get_run_start(followed.foothold) != _get_run_start(foothold)
	var dx: float = target - x
	if absf(dx) <= ROAM_ARRIVE_DIST and not other_platform:
		_direction = 0
		_start_roam_rest()
		return false
	if _roam_walk_ms >= ROAM_MOVE_TIMEOUT_MS:
		_direction = 0
		roam_state = RoamState.PICK
		return false
	_direction = 1 if dx > 0.0 else -1
	if other_platform:
		var owner_platform: Vector2 = _get_run_range(followed.foothold)
		if x >= owner_platform.x and x <= owner_platform.y:
			if followed.y < y:
				request_jump()
			else:
				request_down_jump(foothold)
		if absf(dx) <= ROAM_ARRIVE_DIST:
			_direction = 0
	if _direction != 0 and _is_wall_ahead(_direction):
		request_jump()
	if _direction != 0 and _at_ledge(_direction):
		if _roam_to_owner:
			return _jump_at_ledge(followed.y <= y)
		# A platform target never lies past the ledge: the pet stops there.
		_direction = 0
		_start_roam_rest()
	return false


## Arrived: idles or jumps in place, by their weights (the jumps rarer when hungry).
func _start_roam_rest() -> void:
	@warning_ignore("integer_division")
	var hop_weight: int = ROAM_HOP_WEIGHT * ROAM_HOP_HUNGRY_RATE / 100 if hungry else ROAM_HOP_WEIGHT
	if random.randi_range(1, ROAM_IDLE_WEIGHT + hop_weight) <= ROAM_IDLE_WEIGHT:
		roam_state = RoamState.IDLE
		_roam_wait_ms = random.randi_range(ROAM_IDLE_MIN_MS, ROAM_IDLE_MAX_MS)
	else:
		roam_state = RoamState.HOP
		_roam_hops = random.randi_range(ROAM_HOP_MIN_COUNT, ROAM_HOP_MAX_COUNT)
		_roam_wait_ms = 0


## Climbs with the owner while they're on a ladder or rope; true while the pet is on one (pets.md "Movement",
## Ladders; RE 2026-10-28). The first tick the owner is on one and the pet isn't, the pet's warp plays where it was
## and it takes the owner's spot; then it copies the owner, facing their way. Once the owner is off, it shows the jump
## action but stays on the ladder for [constant LADDER_WAIT_MS], then jumps off the way the owner did.
func _follow_ladder(elapsed_ms: int) -> bool:
	if followed.ladder_rope != null:
		var grabbed: bool = ladder_rope == null
		if grabbed:
			warped.emit()
		_left_ladder_ms = -1
		ladder_rope = followed.ladder_rope
		foothold = null
		# On the owner's back it's drawn in the owner's layers: the ladder's layer, as the owner's own (a pet left in
		# a lower layer was hidden under the owner and that layer's tiles; the user, 2026-10-29).
		if ladder_rope.layer != layer:
			layer = ladder_rope.layer
			layer_changed.emit(layer)
		x = followed.x
		y = followed.y
		vx = 0.0
		vy = 0.0
		move_action = MoveAction.make(
			MoveAction.LADDER if ladder_rope.is_ladder else MoveAction.ROPE,
			MoveAction.is_facing_left(followed.move_action),
		)
		if grabbed:
			_air_ms = 0
			_direction = 0
			_record_path_event(MovePath.KIND_SNAP)
		return true
	if ladder_rope == null:
		return false
	var facing_left: bool = MoveAction.is_facing_left(followed.move_action)
	if _left_ladder_ms < 0:
		_left_ladder_ms = 0
		_ladder_exit = 0 if is_zero_approx(followed.vx) else (1 if followed.vx > 0.0 else -1)
	_left_ladder_ms += elapsed_ms
	move_action = MoveAction.make(MoveAction.JUMP, facing_left)
	if _left_ladder_ms < LADDER_WAIT_MS:
		return true
	ladder_rope = null
	_left_ladder_ms = -1
	vx = _ladder_exit * LADDER_HOP_VX
	vy = LADDER_HOP_VY
	_direction = _ladder_exit
	move_action = MoveAction.make(MoveAction.JUMP, _ladder_exit < 0 if _ladder_exit != 0 else facing_left)
	return false


func _warp() -> void:
	place(
		int(followed.x),
		int(followed.y),
		0.0,
		0.0,
		MoveAction.make(MoveAction.STAND, MoveAction.is_facing_left(followed.move_action)),
		followed.foothold,
	)
	_air_ms = 0
	_direction = 0
	_record_path_event(MovePath.KIND_SNAP)
	warped.emit()


## Whether the owner is on the ground or within [constant WARP_GROUND] px above it (a warp waits while the owner is
## high in the air).
func _is_owner_near_ground() -> bool:
	if followed.foothold != null:
		return true
	return space.find_foothold_below(int(followed.x), int(followed.y), int(followed.y) + WARP_GROUND)[0] != null


## Picks the walking direction, speed and jumps for this tick; true when the pet walks off a ledge this tick (no
## braking at the edge).
func _steer() -> bool:
	input_y = 0
	if foothold == null:
		# In the air it keeps its direction until it lands.
		input_x = _direction
		_last_x = x
		return true
	var owner_above: bool = followed.y < y
	var level_or_above: bool = followed.y <= y
	var other_platform: bool = (
		followed.foothold != null and _get_run_start(followed.foothold) != _get_run_start(foothold)
		and followed.y != y and is_nan(drop_x)
	)
	if other_platform:
		# (a) Toward the owner's x; inside the owner's platform, up (a jump) or down (a down-jump) to it.
		var dx: float = followed.x - x
		var platform: Vector2 = _get_run_range(followed.foothold)
		if x >= platform.x and x <= platform.y:
			if owner_above:
				request_jump()
			else:
				request_down_jump(foothold)
		_direction = 0 if absf(dx) < 1.0 else (1 if dx > 0.0 else -1)
		_set_speed(absf(dx), STOP_DISTANCE)
		return _jump_at_ledge(level_or_above)
	var follow_target: float = _get_follow_target()
	var distance: float = absf(follow_target - x)
	var settled: bool = _target_still_ms > SETTLE_MS
	var follow_stop: int = SETTLED_STOP_DISTANCE if settled and x > follow_target else STOP_DISTANCE
	var reach: int = LONG_REACH if pet_id in LONG_RANGE_PETS else REACH
	var toward: int = 1 if follow_target > x else -1
	var moved: bool = not is_nan(_last_x) and int(x) != int(_last_x)
	var step: float = absf(x - _last_x) if not is_nan(_last_x) else 0.0
	# CW's follow decision (pets.md "Movement" 1, Walking; 0x142C16553–0x142C17A41): at or beyond the stop distance a
	# still pet (its integer x unchanged) or a far one (past reach + 20) heads for the target, else it keeps last tick's
	# input; inside the stop distance it stands, except the 3 s creep (still target, over 10 px, moved under 5 px).
	if distance >= follow_stop:
		if (not moved and distance > follow_stop) or distance > reach + REACH_SLACK:
			_direction = toward
	else:
		_direction = 0
		if settled and distance > CREEP_DISTANCE and step < CREEP_RESTART_MOVED:
			_direction = toward
	# Auto Move steers to the drop instead (it stops on it).
	if not is_nan(drop_x):
		var to_drop: float = drop_x - x
		_direction = 0 if absf(to_drop) <= CREEP_DISTANCE else (1 if to_drop > 0.0 else -1)
	_last_x = x
	# The speed's ratio comes from the follow target even while walking to a drop.
	_set_speed(absf(follow_target - x), follow_stop)
	if _direction != 0 and _is_wall_ahead(_direction):
		# (b) A rising wall within reach: hop up.
		request_jump()
	if _is_in_water() and y - followed.y > WATER_BELOW:
		# (d) A swim stroke up toward the owner.
		request_jump()
	return _jump_at_ledge(level_or_above)


## The follow target: [constant AHEAD] px to the side the owner faces, kept on the owner's platform when the ground
## under it is more than [constant TARGET_DROP_LIMIT] px below the owner. Also times how long it has stood still.
func _get_follow_target() -> float:
	var target: float = followed.x + (-AHEAD if MoveAction.is_facing_left(followed.move_action) else AHEAD)
	var ground: Array = space.find_foothold_below(int(target), int(followed.y))
	if followed.foothold != null and (ground[0] == null or int(ground[1]) - followed.y > TARGET_DROP_LIMIT):
		var platform: Vector2 = _get_run_range(followed.foothold)
		target = clampf(target, platform.x, platform.y)
	_target_still_ms = _target_still_ms + _tick_ms if target == _target_x else 0
	_target_x = target
	return target


## The walking speed: the owner's walk speed × (1 + r) / 2, r = max(1, [param distance] / [param stop]). CW scales
## only the old half of each position step by r (pets.md "Movement" 1, Speed), so a steady pet moves at that speed;
## the clone scales the walk speed itself (the same steady speed; the speed-up differs a little).
func _set_speed(distance: float, stop: int) -> void:
	var ratio: float = maxf(1.0, distance / stop) if _direction != 0 else 1.0
	attributes.walk_speed = followed.attributes.walk_speed * (1.0 + ratio) / 2.0
	input_x = _direction


## (c) At a ledge or dead end while walking: a jump when [param jump] (the owner level or above), else half the time
## a jump and half the time walking off. True when it walks off.
func _jump_at_ledge(jump: bool) -> bool:
	if _direction == 0 or not _at_ledge(_direction):
		return false
	if jump or random.randf() < 0.5:
		request_jump()
		return false
	return true


## The first foothold of [param on]'s connected run of floors (a platform).
static func _get_run_start(on: Foothold) -> Foothold:
	var start: Foothold = on
	var steps: int = 0
	while start.prev != null and start.prev.is_floor() and start.prev != on and steps < 1000:
		start = start.prev
		steps += 1
	return start


## The x-range (min, max) of [param on]'s connected run of floors.
static func _get_run_range(on: Foothold) -> Vector2:
	var low: float = INF
	var high: float = -INF
	var current: Foothold = _get_run_start(on)
	var steps: int = 0
	while current != null and current.is_floor() and steps < 1000:
		low = minf(low, mini(current.x1, current.x2))
		high = maxf(high, maxi(current.x1, current.x2))
		current = current.next
		steps += 1
		if current == on and steps > 1 and current == _get_run_start(on):
			break
	return Vector2(low, high)


## Whether a wall rising above the pet ends its floor within [constant WALL_AHEAD] px [param toward].
func _is_wall_ahead(toward: int) -> bool:
	var forward: bool = (toward > 0) == (foothold.x2 >= foothold.x1)
	var ahead: Foothold = foothold.next if forward else foothold.prev
	if ahead == null or not ahead.is_wall() or mini(ahead.y1, ahead.y2) >= y:
		return false
	return (foothold.length - foothold_distance if forward else foothold_distance) <= WALL_AHEAD


## Whether walking [param toward] would take the pet off the end of its foothold chain.
func _at_ledge(toward: int) -> bool:
	var forward: bool = (toward > 0) == (foothold.x2 >= foothold.x1)
	return _edge_ahead(forward) <= LEDGE_MARGIN


## How far the end of the foothold chain is along the foothold ([param forward]: toward x2), INF when a floor goes on.
func _edge_ahead(forward: bool) -> float:
	var ahead: Foothold = foothold.next if forward else foothold.prev
	if ahead != null and ahead.is_floor():
		return INF
	return foothold.length - foothold_distance if forward else foothold_distance


## The pet never walks off a ledge (pets.md "Movement" 1), its braking slide included: when this update's slide
## would pass the end of its foothold chain, it stops there.
func _brake_at_ledge(elapsed_ms: int) -> void:
	if foothold == null or foothold_speed == 0.0:
		return
	var edge: float = _edge_ahead(foothold_speed > 0.0)
	if edge <= LEDGE_MARGIN + absf(foothold_speed) * elapsed_ms / 1000.0:
		foothold_speed = 0.0
		vx = 0.0
		vy = 0.0


func _resolve_move_action(horizontal: int, _vertical: int, current: int) -> int:
	var facing_left: bool = MoveAction.is_facing_left(current) if horizontal == 0 else horizontal < 0
	if ladder_rope != null:
		return MoveAction.make(MoveAction.LADDER if ladder_rope.is_ladder else MoveAction.ROPE, facing_left)
	if foothold == null:
		return MoveAction.make(MoveAction.JUMP, facing_left)
	return MoveAction.make(MoveAction.WALK if horizontal != 0 else MoveAction.STAND, facing_left)
