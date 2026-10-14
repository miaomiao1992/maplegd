## Moves a mob with its wandering and chasing behaviour (the client's CVecCtrlMob).
##
## The decision logic follows the decompiled alpha client: mobs pick a random direction (or walk towards
## their target) for a random number of ticks, walkers turn around before walking off a walkway, jumpers
## jump onto ledges and towards targets on other platforms.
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
## Margin kept inside a jumper's allowed horizontal range.
const RANGE_MARGIN: int = 20
## Distance ahead in which jumpers look for a wall to jump onto.
const WALL_LOOKAHEAD: float = 40.0
## Within this horizontal distance a chasing mob keeps its current direction.
const CHASE_HOLD_DISTANCE: int = 100
## Base and random chase duration after being provoked, in milliseconds.
const CHASE_TIME_MS: int = 180000
const CHASE_TIME_RANDOM_MS: int = 60000
## Chase time is cut to 3-6 seconds when the mob gets stuck.
const STUCK_CHASE_TIME_MS: int = 3000
## The client converts decision durations from milliseconds to ticks by dividing by this.
const DECISION_DIVISOR: int = 90
## Largest value of the C runtime's rand().
const RAND_MAX: int = 32767

var move_ability: MoveAbility = MoveAbility.STOP
## Foothold group the mob spawned in; jumpers stay within it and their current group.
var home_group: int = 0
## Controller of the character being chased, or null while wandering.
var target: MovementController
## True while the mob cannot move (stunned, frozen...).
var stunned: bool = false

var _chase_ms: int = 0
var _direction: int = 0
var _decision_ticks: int = 0
var _random := RandomNumberGenerator.new()


## Configures the mob's movement for its template.
func setup(ability: MoveAbility, spawn_group: int, movement: MovementAttributes) -> void:
	move_ability = ability
	home_group = spawn_group
	attributes = movement


## Starts chasing [param chased] (or stops when null) for a random 180-240 seconds.
func set_target(chased: MovementController) -> void:
	if chased == null:
		target = null
		return
	_chase_ms = _rand() % CHASE_TIME_RANDOM_MS + CHASE_TIME_MS
	if target == null:
		target = chased
		_direction = 0
		_decision_ticks = 0


func update(elapsed_ms: int) -> void:
	if stunned:
		input_x = 0
		input_y = 0
		move_action = _resolve_move_action(0, 0, move_action)
	else:
		match move_ability:
			MoveAbility.WALK, MoveAbility.FLY:
				_think_wander()
			MoveAbility.JUMP:
				_think_jumper()
	if target != null:
		_chase_ms -= elapsed_ms
		if _chase_ms < 0:
			set_target(null)
	super.update(elapsed_ms)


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
	return 0


func _walk_or_stand(horizontal: int, facing_left: bool) -> int:
	if horizontal != 0:
		return MoveAction.make(MoveAction.WALK, horizontal < 0)
	return MoveAction.make(MoveAction.STAND, facing_left)


func _think_wander() -> void:
	if _decision_ticks <= 0:
		_set_direction(_pick_direction())
	_decision_ticks -= 1


func _think_jumper() -> void:
	if foothold != null and _should_jump_at_wall():
		jump_requested = true
		_decision_ticks -= 1
		return
	if foothold != null and target != null:
		var target_group: int = target.group
		if foothold.group != target_group and int(target.y) < y:
			var reach: Vector2i = space.get_group_range(target_group)
			if reach.x < x and reach.y > x and _rand() % 3 == 0:
				_direction = 0
				_decision_ticks = 0
				jump_requested = true
				_decision_ticks -= 1
				return
	if foothold != null and _decision_ticks <= 0:
		if target == null and _rand() % 5 == 0:
			_jump()
			_decision_ticks -= 1
			return
		_set_direction(_pick_direction())
	_decision_ticks -= 1


## Returns the next direction and resets the decision countdown, chasing the target when there is one.
func _pick_direction() -> int:
	if target != null:
		@warning_ignore("integer_division")
		_decision_ticks = (_rand() % 400 + 800) / DECISION_DIVISOR
		if _direction != 0 and absi(int(target.get_position().x - x)) < CHASE_HOLD_DISTANCE:
			return _direction
		return 1 if target.get_position().x >= x else -1
	@warning_ignore("integer_division")
	_decision_ticks = (_rand() % 2000 + 1000) / DECISION_DIVISOR
	return _rand() % 3 - 1


## Sets the wandering direction and steers towards it.
func _set_direction(direction: int) -> void:
	_direction = direction
	_steer(direction)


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
	if move_ability == MoveAbility.JUMP:
		var reach: Vector2i = _jumper_range(last_foothold.group if last_foothold != null else home_group)
		if x < reach.x:
			x = reach.x
			if _direction != 0:
				_steer(1)
		elif x > reach.y:
			x = reach.y
			if _direction != 0:
				_steer(-1)
	return super._collision_detect_float(start_x, start_y, start_vx, start_vy, first_pass)


## Stops a walker short of the end of its walkway and turns it around. Returns true when it stopped.
func _stop_at_edge(moved: float) -> bool:
	var on: Foothold = foothold
	var beyond: Foothold = on.prev if moved <= 0.0 else on.next
	if beyond != null and beyond.is_floor():
		return false
	if moved > 0.0 and on.length - foothold_distance >= EDGE_MARGIN:
		return false
	if moved < 0.0 and foothold_distance >= EDGE_MARGIN:
		return false
	foothold_distance = clampf(EDGE_MARGIN if moved <= 0.0 else on.length - EDGE_MARGIN, 0.0, on.length)
	foothold_speed = 0.0
	if _direction != 0:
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
		if _direction != 0:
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
	if target != null and target.get_position().y > y and _rand() % 2 != 0:
		return null
	foothold_distance = start_distance
	foothold_speed = start_speed
	jump_requested = true
	return false


## Returns the horizontal range a jumper may roam: its home group joined with [param current_group],
## shrunk by the margin when wide enough.
func _jumper_range(current_group: int) -> Vector2i:
	var current: Vector2i = space.get_group_range(current_group)
	var home: Vector2i = space.get_group_range(home_group)
	var low: int = mini(current.x, home.x)
	var high: int = maxi(current.y, home.y)
	if high - low > 2 * RANGE_MARGIN:
		low += RANGE_MARGIN
		high -= RANGE_MARGIN
	return Vector2i(low, high)


func _shorten_chase() -> void:
	if target != null:
		_chase_ms = mini(_chase_ms, _rand() % STUCK_CHASE_TIME_MS + STUCK_CHASE_TIME_MS)


func _rand() -> int:
	return _random.randi_range(0, RAND_MAX)
