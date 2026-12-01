## Moves one object (character, mob or NPC) through a [PhysicalSpace] exactly like the client's CVecCtrl.
##
## The behavior follows the decompiled v83 client (first worked out on the 2003 alpha): Physics.img constants,
## foothold friction/conveyors, down-jumping, swimming tuning and momentum-keeping jumps.
##
## Positions and velocities are kept as separate 64-bit floats (never [Vector2], which is 32-bit) and every
## formula keeps the client's operand order. Logic runs in fixed ticks through [method work]; draw the object
## at [method get_snapshot], which blends the last two ticks like the client renderer.
class_name MovementController
extends RefCounted

## Emitted with the new drawing [param layer] when the layer or foothold group of the object changes.
signal layer_changed(layer: int)
## Emitted when the object jumps off a foothold (the client plays the "Jump" sound for the local user).
signal jumped

## Layer used before the object has ever stood on a foothold.
const TOP_LAYER: int = 7
## A push with a goal x stops this close to it (combat.md 18).
const PUSH_STOP_MARGIN: float = 10.0
## A push with a goal x slows down inside the stop distance + this far of the goal (combat.md 18, "Rush slide
## slow-down"): the speed is capped at the distance left per step, with a floor of the speed / this divisor. The
## stop distance is assumed to be [constant PUSH_STOP_MARGIN] (10 px, a 110 px zone) and the step
## [constant PUSH_SLOW_STEP_MS] (30 ms, the push's simulation step); CW passes both as arguments.
const PUSH_SLOW_ZONE: float = 100.0
const PUSH_SLOW_DIVISOR: float = 3.0
const PUSH_SLOW_STEP_MS: float = 30.0
## Fraction of the jump speed used for the small hop of a down-jump (v83).
const DOWN_JUMP_FACTOR: float = 0.35355339
## Horizontal ladder-jump speed relative to the walking speed (v83; 162.5 px/s at 100% speed).
const LADDER_JUMP_SPEED_FACTOR: float = 1.3
const LADDER_JUMP_FACTOR: float = 0.5
const LADDER_JUMP_FACTOR_FLUID: float = 0.3
const JUMP_FACTOR_FLUID: float = 0.7
## Share of the walking speed a jump adds to slower horizontal momentum.
const JUMP_BOOST_FACTOR: float = 0.8
## Swim speed multiplier of an upward paddle (v83).
const SWIM_JUMP_FACTOR: float = 5.0
## Velocity projections smaller than this are treated as zero when choosing between two hit footholds.
const PROJECTION_EPSILON: float = 0.001
## Horizontal velocity loss on landing when not moving against the input.
const LANDING_SPEED_FACTOR: float = 0.5
## How far above an object with nothing below it Classic World looks for a floor to rescue it onto
## (CollisionDetectFloat 0x1409DDBF0 searches from 10 px up in 5 px steps, the last at 95 px).
const RESCUE_SEARCH_HEIGHT: int = 95

## Forced motion (an action's hold) is simulated in steps of this length.
const PATH_STEP_MS: int = 30

var space: PhysicalSpace
## Movement stats of the object; owners update it when their speed/jump change.
var attributes: MovementAttributes = MovementAttributes.new()
## Field attributes at the object's position, refreshed every tick.
var field_attributes: FieldAttributes

var x: float = 0.0
var y: float = 0.0
var vx: float = 0.0
var vy: float = 0.0
## State at the start of the current tick, used to blend rendering between ticks.
var previous_x: float = 0.0
var previous_y: float = 0.0
var previous_vx: float = 0.0
var previous_vy: float = 0.0

## Foothold the object stands on, or null while airborne or climbing.
var foothold: Foothold
## Last foothold the object stood on.
var last_foothold: Foothold
## Ladder or rope the object is climbing, or null.
var ladder_rope: LadderRopeData
## Distance along [member foothold] from its start point.
var foothold_distance: float = 0.0
## Speed along [member foothold] (positive toward its end point).
var foothold_speed: float = 0.0
## Foothold a down-jump started from; landing on it is ignored until another foothold is reached.
var fall_start_foothold: Foothold
## Classic World (+2112): when nothing is below the object and its path hits no foothold, it lands on the
## nearest floor up to [constant RESCUE_SEARCH_HEIGHT] above. Landing clears it. Classic World sets it for
## mobs moved by some skills (CMob::SimulateAndSendMove case 19), which the clone doesn't have yet.
var rescue_from_below: bool = false

## Drawing layer (page) and foothold group (z-mass).
var layer: int = TOP_LAYER
var group: int = 0
## Movement bounds, copied from the space; NPCs narrow left/right to their roaming range.
var left: int = 0
var top: int = 0
var right: int = 0
var bottom: int = 0

## Packed move action, see [MoveAction].
var move_action: int = 0
## Directional input: -1 left/up, 0 none, 1 right/down.
var input_x: int = 0
var input_y: int = 0

var jump_requested: bool = false
var drop_requested: bool = false
var down_jump_requested: bool = false
var impact_requested: bool = false
var impact_vx: float = 0.0
var impact_vy: float = 0.0

## Foothold to drop from when the pending down-jump starts.
var _down_jump_foothold: Foothold
## Foothold to fall through when the pending drop starts.
var _drop_foothold: Foothold
## Milliseconds of the current tick that are not yet simulated (the client's "tElapse" in/out argument).
var _remaining_ms: int = 0
## When set, every slice of simulated time is recorded into it (v83 CMovePath; see [MovePath]).
var path: MovePath


func _init(physical_space: PhysicalSpace) -> void:
	space = physical_space
	field_attributes = space.default_field_attributes
	left = space.left
	top = space.top
	right = space.right
	bottom = space.bottom


## Starts recording a new [member path] from ([param start_x], [param start_y]) at rest (a spawn, or taking over a
## copy that plays a path back).
func begin_path(start_x: int, start_y: int) -> void:
	path = MovePath.new()
	path.begin(start_x, start_y, 0, 0)


## Moves to ([param new_x], [param new_y]) and stops there, letting go of any foothold, ladder or rope (the
## user's IWzVector2D::Move, 0x9B5E7F: portals and teleports). The object then falls onto what lies below; its
## layer and move action stay until it lands.
func move_to(new_x: int, new_y: int) -> void:
	x = new_x
	y = new_y
	vx = 0.0
	vy = 0.0
	foothold = null
	ladder_rope = null
	_store_previous()


## Places the object (CVecCtrl::Init). When [param on_foothold] is given the object snaps onto it and the
## velocity is projected along it. A [param action] of 0 or 1 asks the owner logic for a fitting action.
func place(
	new_x: int,
	new_y: int,
	new_vx: float = 0.0,
	new_vy: float = 0.0,
	action: int = 0,
	on_foothold: Foothold = null,
) -> void:
	x = clampi(new_x, left, right)
	y = clampi(new_y, top, bottom)
	vx = new_vx
	vy = new_vy
	foothold = on_foothold
	last_foothold = on_foothold
	ladder_rope = null
	fall_start_foothold = null
	if foothold != null:
		layer = foothold.layer
		group = foothold.group
		foothold_distance = foothold.distance_of(x, y)
		foothold_speed = foothold.project(vx, vy)
		foothold_distance = clampf(foothold_distance, 0.0, foothold.length)
		_snap_to_foothold(foothold)
	else:
		layer = TOP_LAYER
		group = 0
	_store_previous()
	input_x = 0
	input_y = 0
	move_action = action
	if action & ~1 == 0:
		move_action = _resolve_move_action(0, 0, action & 1)
	jump_requested = false
	drop_requested = false
	down_jump_requested = false
	impact_requested = false


## Runs one logic tick of [param elapsed_ms] milliseconds (CVecCtrl::WorkUpdateActive).
func work(elapsed_ms: int) -> void:
	var tick_ms: int = prepare_update(elapsed_ms)
	if tick_ms > 0:
		update(tick_ms)
	post_update()


## Saves the state for render blending and refreshes field attributes; returns how many milliseconds
## to simulate this tick (0 skips the update).
func prepare_update(elapsed_ms: int) -> int:
	_store_previous()
	field_attributes = space.get_field_attributes(int(x), int(y))
	return elapsed_ms


## Simulates [param elapsed_ms] milliseconds (CVecCtrl::Update).
func update(elapsed_ms: int) -> void:
	_remaining_ms = elapsed_ms
	if jump_requested and _jump():
		_record_path_event(MovePath.KIND_JUMP)
	if impact_requested:
		_apply_impact()
	if drop_requested:
		_drop()
	if down_jump_requested:
		_down_jump()
	if foothold != null:
		var start_distance: float = foothold_distance
		var start_speed: float = foothold_speed
		_calc_walk(elapsed_ms)
		if _collision_detect_walk(start_distance, start_speed) and _remaining_ms > 0:
			var seconds: float = to_seconds(_remaining_ms)
			if foothold != null:
				start_distance = foothold_distance
				start_speed = foothold_speed
				foothold_distance = foothold_speed * seconds + foothold_distance
				_collision_detect_walk(start_distance, start_speed)
			else:
				var start_x: float = x
				var start_y: float = y
				var start_vx: float = vx
				var start_vy: float = vy
				x = vx * seconds + x
				y = vy * seconds + y
				_collision_detect_float(start_x, start_y, start_vx, start_vy, false)
	else:
		var start_x: float = x
		var start_y: float = y
		var start_vx: float = vx
		var start_vy: float = vy
		_calc_float(elapsed_ms)
		if _collision_detect_float(start_x, start_y, start_vx, start_vy, true) and _remaining_ms > 0:
			if foothold != null:
				var start_distance: float = foothold_distance
				var start_speed: float = foothold_speed
				foothold_distance = to_seconds(_remaining_ms) * foothold_speed + foothold_distance
				_collision_detect_walk(start_distance, start_speed)
			else:
				_collision_detect_float(start_x, start_y, start_vx, start_vy, false)
	_record_path(_remaining_ms)


## Hook run after each update; subclasses override it.
func post_update() -> void:
	pass


## Returns the pixel position to draw the object at. [param blend] is 1.0 right after a tick (draws the
## previous state) down to 0.0 just before the next one (draws the current state); see
## [method GameClock.get_render_blend].
func get_snapshot(blend: float) -> Vector2i:
	return Vector2i(round_half_up((previous_x - x) * blend + x), round_half_up((previous_y - y) * blend + y))


## Returns the integer position the client uses for this object (e.g. in movement paths).
func get_position() -> Vector2i:
	return Vector2i(int(x), int(y))


## Returns true while standing on a foothold.
func is_on_foothold() -> bool:
	return foothold != null


## Returns true while climbing a ladder or rope.
func is_climbing() -> bool:
	return ladder_rope != null


## Requests a jump at the start of the next update.
func request_jump() -> void:
	jump_requested = true


## Requests a drop through [param from] at the start of the next update: Classic World's mobs leave their
## foothold that way, with the down-jump's hop (CVecCtrl::DropFromFoothold 0x140A1D590 → 0x140A14880).
func request_drop(from: Foothold) -> void:
	drop_requested = true
	_drop_foothold = from


## Requests a down-jump through [param from] at the start of the next update.
func request_down_jump(from: Foothold) -> void:
	down_jump_requested = true
	_down_jump_foothold = from


## Adds a knockback impulse applied at the start of the next update (merged like the client).
func add_impact(impulse_x: float, impulse_y: float) -> void:
	if not impact_requested:
		impact_vx = 0.0
		impact_vy = 0.0
	impact_requested = true
	impact_vx = _merge_impulse(impact_vx, impulse_x)
	impact_vy = _merge_impulse(impact_vy, impulse_y)


## Rounds like the client: halves round toward positive infinity.
static func round_half_up(value: float) -> int:
	if value < 0.0:
		return int(value - 0.499999999)
	return int(value + 0.5)


## [param milliseconds] in seconds like the client: Classic World divides by 1000.0 (e.g. 0x1409B15B6); v83's
## multiplication by 0.001 differs in the last bit for some lengths (9, 13, 18, 26 ms …).
static func to_seconds(milliseconds: float) -> float:
	return milliseconds / 1000.0


## Returns the packed move action for the given input (the owner's GetMoveAction); subclasses override it.
func _resolve_move_action(_input_x: int, _input_y: int, current: int) -> int:
	return current


## Returns true while the object is in water (v83 swim areas or swimming maps).
func _is_in_water() -> bool:
	return field_attributes.is_water()


## Returns true while the object flies through a flight ability (none of the classic objects do).
func _is_flying() -> bool:
	return false


## Returns true when the object falls normally: not standing, swimming or flying.
func _is_falling_normally() -> bool:
	return foothold == null and not _is_in_water() and not _is_flying() and not attributes.can_fly()


func _store_previous() -> void:
	previous_x = x
	previous_y = y
	previous_vx = vx
	previous_vy = vy


func _snap_to_foothold(on: Foothold) -> void:
	x = on.direction_x * foothold_distance + on.x1
	y = on.direction_y * foothold_distance + on.y1
	vx = on.direction_x * foothold_speed
	vy = on.direction_y * foothold_speed


func _merge_impulse(current: float, impulse: float) -> float:
	if impulse < 0.0 and current > impulse:
		return maxf(current + impulse, impulse)
	if impulse > 0.0 and current < impulse:
		return minf(current + impulse, impulse)
	return current


## Attaches to [param new_foothold] or [param new_ladder] (both null to go airborne) and re-evaluates the
## move action (CVecCtrl::SetFoothold).
func _set_foothold(new_foothold: Foothold, new_ladder: LadderRopeData, elapsed_ms: int) -> void:
	_record_path(elapsed_ms)
	var new_layer: int = layer
	var new_group: int = group
	if new_foothold != null:
		new_layer = new_foothold.layer
		new_group = new_foothold.group
		last_foothold = new_foothold
		fall_start_foothold = null
		rescue_from_below = false
	elif new_ladder != null:
		new_layer = new_ladder.layer
		new_group = 0
		fall_start_foothold = null
	if new_layer != layer or new_group != group:
		group = new_group
		layer = new_layer
		layer_changed.emit(layer)
	foothold = new_foothold
	ladder_rope = new_ladder
	move_action = _resolve_move_action(input_x, input_y, move_action)
	if path != null:
		path.add(_path_kind(), get_path_foothold(), _path_fall_start(), int(x), int(y), int(vx), int(vy), move_action)


## Steps off the current foothold to 1 px above it, keeping the projected velocity.
func _leave_foothold() -> void:
	if foothold == null:
		return
	foothold_distance = clampf(foothold_distance, 0.0, foothold.length)
	_snap_to_foothold(foothold)
	x = clampf(x, foothold.x1, foothold.x2)
	y = floorf(y - 1.0)
	_set_foothold(null, null, 0)


## Jumps (CVecCtrl::Jump); returns true when it did.
func _jump() -> bool:
	jump_requested = false
	var constants: PhysicsConstants = space.constants
	var in_fluid: bool = _is_flying() or _is_in_water() or attributes.can_fly()
	if ladder_rope != null:
		if input_x != 0:
			_set_foothold(null, null, 0)
			var factor: float = LADDER_JUMP_FACTOR_FLUID if in_fluid else LADDER_JUMP_FACTOR
			vy = -(attributes.walk_jump * constants.jump_speed / field_attributes.gravity * factor)
			vx = attributes.walk_speed * constants.walk_speed * input_x * LADDER_JUMP_SPEED_FACTOR
		return true
	if foothold != null:
		var from: Foothold = foothold
		_leave_foothold()
		vy = -(attributes.walk_jump * constants.jump_speed / field_attributes.gravity)
		if in_fluid:
			vy = vy * JUMP_FACTOR_FLUID
		if input_x != 0:
			var slope_direction: int = 1 if input_x * from.direction_y >= 0.0 else -1
			var limit: float = _walk_speed_limit(from, slope_direction)
			if limit * JUMP_BOOST_FACTOR > input_x * vx:
				vx = input_x * limit * JUMP_BOOST_FACTOR + vx
			if input_x * vx > limit:
				vx = input_x * limit
		jumped.emit()
		return true
	if not in_fluid:
		return false
	var fly_scale: float = absf(field_attributes.fly)
	var paddle_speed: float
	if _is_in_water():
		paddle_speed = attributes.swim_jump * constants.swim_speed * fly_scale * SWIM_JUMP_FACTOR
	elif _is_flying():
		paddle_speed = constants.fly_jump_dec * constants.fly_speed * fly_scale * SWIM_JUMP_FACTOR
		if input_x != 0:
			vx = paddle_speed + paddle_speed
	else:
		paddle_speed = attributes.fly_speed * constants.fly_speed * fly_scale
	vy = -paddle_speed
	return true


## Falls through the requested foothold: a down-jump (CVecCtrl 0x140A14880, v83's DownJump 0x9B1C51), with its
## hop but without the character's [signal jumped].
func _drop() -> void:
	drop_requested = false
	fall_start_foothold = _drop_foothold
	if ladder_rope != null:
		_set_foothold(null, null, 0)
	else:
		if foothold == null:
			return
		_leave_foothold()
	vy = space.constants.jump_speed * -DOWN_JUMP_FACTOR / field_attributes.gravity
	vx = 0.0


func _down_jump() -> void:
	down_jump_requested = false
	fall_start_foothold = _down_jump_foothold
	if ladder_rope != null:
		_set_foothold(null, null, 0)
	else:
		if foothold == null:
			return
		_leave_foothold()
		jumped.emit()
	vy = space.constants.jump_speed * -DOWN_JUMP_FACTOR / field_attributes.gravity
	vx = 0.0


func _apply_impact() -> void:
	impact_requested = false
	if foothold != null:
		_leave_foothold()
	elif ladder_rope != null:
		_set_foothold(null, null, 0)
	vx = _merge_impulse(vx, impact_vx)
	vy = _merge_impulse(vy, impact_vy)
	vx = float(int(vx))
	vy = float(int(vy))
	_record_path_event(MovePath.KIND_IMPACT)


## Maximum walking speed on [param on] for this object; [param slope_direction] (+1/-1, 0 for none)
## applies the slope bonus/penalty.
func _walk_speed_limit(on: Foothold, slope_direction: int) -> float:
	var limit: float = on.walk * space.constants.walk_speed * attributes.walk_speed
	if slope_direction != 0:
		return (on.direction_y * on.direction_y * slope_direction + 1.0) * limit
	return limit


## Integer conveyor multiplier of the walking force/speed while walking on a conveyor foothold.
func _conveyor_factor(force: float) -> float:
	if input_x * force > 0.0:
		return float(2 * absi(int(force)))
	return 0.2 / absi(int(force))


func _calc_walk(elapsed_ms: int) -> void:
	var constants: PhysicsConstants = space.constants
	var on: Foothold = foothold
	var mass: float = attributes.mass
	var slope: float = absf(on.direction_y)
	var slope_squared: float = slope * slope
	var uphill: int = 1 if on.direction_y < 0.0 else -1
	var speed: float = foothold_speed
	var plain: bool = on.drag == 1.0 and on.force == 0.0
	var walk_acceleration: float = attributes.walk_acceleration if plain else 1.0
	var base_force: float = on.walk * constants.walk_force * walk_acceleration * field_attributes.walk
	var input_force: float = input_x * base_force
	var in_water: bool = _is_in_water()
	if in_water:
		input_force = input_force * constants.swim_speed_dec
	var walk_force: float
	if on.force == 0.0:
		walk_force = input_force if input_x * input_force > 0.0 else 0.0
	elif input_x != 0:
		walk_force = _conveyor_factor(on.force) * input_force
	else:
		walk_force = on.force * base_force
	walk_force = ((1.0 - slope_squared) if uphill > 0 else (slope_squared + 1.0)) * walk_force
	var max_speed: float = _walk_speed_limit(on, 0)
	if in_water:
		max_speed = max_speed * constants.swim_speed_dec
	if on.force != 0.0:
		max_speed = (_conveyor_factor(on.force) if input_x != 0 else float(absi(int(on.force)))) * max_speed
	var walk_drag: float = attributes.walk_drag if plain else 1.0
	var drag: float = on.drag * walk_drag * field_attributes.drag
	if drag > constants.max_friction:
		drag = constants.max_friction
	if drag < constants.min_friction:
		drag = constants.min_friction
	if drag < 1.0:
		drag = drag * 0.5
	var friction: float = drag * constants.walk_drag
	var brake: float = constants.walk_drag * 0.2 if drag == 0.0 else friction
	var seconds: float = to_seconds(elapsed_ms)
	if slope == 0.0:
		if max_speed >= 0.0:
			speed = _limit(speed, max_speed, brake, mass, seconds)
		if input_x != 0 or on.force != 0.0:
			speed = _accelerate(speed, walk_force, mass, max_speed, seconds)
		else:
			speed = _brake(speed, friction, mass, seconds)
	else:
		var uphill_limit: float = maxf(max_speed, 0.0)
		var downhill_limit: float = (slope_squared + 1.0) * max_speed
		if downhill_limit < 0.0:
			downhill_limit = 0.0
		var limit: float = uphill_limit if uphill * speed > 0.0 else downhill_limit
		if limit >= 0.0:
			speed = _limit(speed, limit, brake, mass, seconds)
		if attributes.walk_slant < slope:
			var slip_force: float = slope * constants.slip_force * -uphill
			var slip_speed: float = slope * constants.slip_speed
			if input_x * uphill > 0:
				slip_force = slip_force * 0.5
				slip_speed = slip_speed * 0.5
			elif input_x != 0 or on.force != 0.0:
				slip_force = slip_force + walk_force
				slip_speed = slip_speed + downhill_limit
			if uphill * speed > 0.0:
				speed = _brake(speed, brake, mass, seconds)
			speed = _accelerate(speed, slip_force, mass, slip_speed, seconds)
		else:
			if drag == 0.0:
				walk_force = walk_force - slope * constants.slip_force * uphill
			if input_x != 0 or drag == 0.0 or on.force != 0.0:
				var accelerate_limit: float = uphill_limit if uphill * walk_force > 0.0 else downhill_limit
				speed = _accelerate(speed, walk_force, mass, accelerate_limit, seconds)
			else:
				speed = _brake(speed, friction, mass, seconds)
	foothold_distance = (foothold_speed + speed) * seconds * 0.5 + foothold_distance
	foothold_speed = speed


func _calc_float(elapsed_ms: int) -> void:
	var constants: PhysicsConstants = space.constants
	var mass: float = attributes.mass
	var new_vx: float = vx
	var new_vy: float = vy
	var drag1: float = field_attributes.drag * constants.float_drag1
	var drag2: float = field_attributes.drag * constants.float_drag2
	var seconds: float = to_seconds(elapsed_ms)
	if _is_falling_normally():
		var fall_speed: float = field_attributes.gravity * constants.fall_speed
		var air_control_limit: float = constants.walk_speed / constants.walk_force * drag2
		if new_vy > 0.0 and fall_speed >= 0.0 and new_vy > fall_speed:
			new_vy = new_vy - drag2 / mass * seconds
			if new_vy < fall_speed:
				new_vy = fall_speed
		new_vy = _accelerate(new_vy, field_attributes.gravity * constants.gravity_acc * mass, mass, fall_speed, seconds)
		if input_x != 0:
			var air_force: float = input_x * drag2
			new_vx = _accelerate(new_vx, air_force + air_force, mass, air_control_limit, seconds)
		elif new_vy < fall_speed:
			new_vx = _brake(new_vx, drag2 * constants.float_coefficient, mass, seconds)
		else:
			new_vx = _brake(new_vx, drag2, mass, seconds)
	else:
		var fly_scale: float = absf(field_attributes.fly)
		var in_water: bool = _is_in_water()
		var acceleration: float = attributes.swim_acceleration if in_water else attributes.fly_acceleration
		var max_speed: float
		var force: float
		if in_water:
			max_speed = attributes.swim_speed * constants.swim_speed * fly_scale
			force = constants.swim_force
		else:
			max_speed = attributes.fly_speed * constants.fly_speed * fly_scale
			force = constants.fly_force
		if max_speed >= 0.0:
			new_vx = _limit(new_vx, max_speed, drag1, mass, seconds)
		if input_x != 0:
			new_vx = _accelerate(new_vx, input_x * force * acceleration * fly_scale, mass, max_speed, seconds)
		else:
			new_vx = _brake(new_vx, drag1, mass, seconds)
		if max_speed >= 0.0:
			new_vy = _limit(new_vy, max_speed, drag1, mass, seconds)
		var vertical_acceleration: float = force / mass / fly_scale * acceleration
		if input_y < 0:
			var rise_target: float = max_speed * 0.3
			if new_vy > rise_target:
				new_vy = new_vy - vertical_acceleration * seconds
				if new_vy < rise_target:
					new_vy = rise_target
			elif new_vy < rise_target:
				new_vy = vertical_acceleration * seconds * 0.5 + new_vy
				if new_vy > rise_target:
					new_vy = rise_target
		elif input_y > 0:
			# The client snaps the sinking speed to its target from both sides.
			var sink_target: float = max_speed * 1.5
			if new_vy > sink_target:
				new_vy = vertical_acceleration * seconds * 0.5 + new_vy
				if new_vy > sink_target:
					new_vy = sink_target
			elif new_vy < sink_target:
				new_vy = new_vy - vertical_acceleration * seconds
				if new_vy < sink_target:
					new_vy = sink_target
		else:
			new_vy = _accelerate(new_vy, vertical_acceleration * mass, mass, max_speed, seconds)
	x = (vx + new_vx) * seconds * 0.5 + x
	y = (vy + new_vy) * seconds * 0.5 + y
	vx = new_vx
	vy = new_vy


## Keeps the walk inside the left/right bounds; returns the milliseconds simulated before hitting one.
func _clamp_walk_to_bounds(start_distance: float) -> int:
	var on: Foothold = foothold
	var moved: float = foothold_distance - start_distance
	var walk_x: float = on.direction_x * foothold_distance + on.x1
	var bound: int
	if walk_x < left:
		bound = left
	elif walk_x > right:
		bound = right
	else:
		return _remaining_ms
	foothold_distance = (bound - on.x1) / on.direction_x
	foothold_speed = 0.0
	var used: int = _remaining_ms
	if moved != 0.0:
		used = int((foothold_distance - start_distance) / moved * _remaining_ms)
	if used < 0:
		return 0
	return mini(used, _remaining_ms)


## Keeps a fall inside the left/right/top bounds; returns the milliseconds simulated before hitting one.
func _clamp_float_to_bounds(start_x: float, start_y: float) -> int:
	var moved_x: float = x - start_x
	var moved_y: float = y - start_y
	var used: int = _remaining_ms
	var bound: int = left if x < left else right
	if x < left or x > right:
		x = bound
		vx = 0.0
		if moved_x != 0.0:
			used = int((bound - start_x) / moved_x * _remaining_ms)
		if used < 0:
			used = 0
		elif used > _remaining_ms:
			used = _remaining_ms
	if top <= y:
		return used
	y = top
	vy = 0.0
	if moved_y == 0.0:
		return used
	var until_top: int = maxi(int((top - start_y) / moved_y * _remaining_ms), 0)
	return mini(until_top, used)


## Resolves walking off the ends of the current foothold. Returns true when the tick was cut short
## (moved onto another foothold, stopped at a wall or fell off) so the rest of it must be simulated.
func _collision_detect_walk(start_distance: float, start_speed: float) -> bool:
	var used: int = _clamp_walk_to_bounds(start_distance)
	var on: Foothold = foothold
	if start_distance > 0.0 or foothold_distance <= 0.0:
		if on.length <= start_distance and on.length > foothold_distance:
			var junction: Foothold = on.next.prev if on.next != null else null
			if junction != null and junction != on:
				if junction.direction_x <= 0.0:
					foothold_distance = on.length
					foothold_speed = 0.0
				else:
					used = 0
					foothold_distance = junction.length
					_snap_to_foothold(junction)
					_set_foothold(junction, null, 0)
	else:
		var junction: Foothold = on.prev.next if on.prev != null else null
		if junction != null and junction != on:
			if junction.direction_x <= 0.0:
				foothold_distance = 0.0
				foothold_speed = 0.0
			else:
				foothold_distance = 0.0
				used = 0
				_snap_to_foothold(junction)
				_set_foothold(junction, null, 0)
	on = foothold
	if foothold_distance >= 0.0 and on.length >= foothold_distance:
		_snap_to_foothold(on)
		_remaining_ms -= used
		_record_path(used)
		return false
	var end_distance: float = foothold_distance
	var end_speed: float = foothold_speed
	var neighbor: Foothold
	var backwards: bool
	var fraction: float
	if end_distance >= 0.0:
		neighbor = on.next
		backwards = false
		fraction = (on.length - start_distance) / (end_distance - start_distance)
	else:
		neighbor = on.prev
		backwards = true
		fraction = start_distance / (start_distance - end_distance)
	var consumed: int = int(used * fraction)
	_remaining_ms -= consumed
	if (
		neighbor == null
		or (
			not neighbor.is_floor()
			and ((backwards and neighbor.direction_y < 0.0) or (not backwards and neighbor.direction_y > 0.0))
		)
	):
		# End of the walkway (or a wall going down from it): step off into the air.
		foothold_distance = 0.0 if backwards else on.length
		foothold_speed = (end_speed - start_speed) * fraction + start_speed
		_snap_to_foothold(on)
		_set_foothold(null, null, consumed)
		return true
	if not neighbor.is_floor():
		# A wall rising from the end blocks the walk.
		foothold_distance = 0.0 if backwards else on.length
		foothold_speed = 0.0
		_snap_to_foothold(on)
		_record_path(consumed)
		return true
	foothold_distance = neighbor.length if backwards else 0.0
	var speed: float = fraction * (end_speed - start_speed) + start_speed
	if (backwards and speed > 0.0) or (not backwards and speed < 0.0):
		speed = 0.0
	foothold_speed = speed
	x = neighbor.direction_x * foothold_distance + neighbor.x1
	y = neighbor.direction_y * foothold_distance + neighbor.y1
	vx = neighbor.direction_x * foothold_speed
	vy = neighbor.direction_y * foothold_speed
	_set_foothold(neighbor, null, consumed)
	return true


## Detects landing on floors and hitting walls/ceilings along this tick's path. Returns true when a
## foothold was hit; on the first pass ([param first_pass]) a wall hit slides the object along the wall.
##
## Classic World also lets footholds of any group stop an object with no floor below it, and can rescue
## such an object onto a floor above ([member rescue_from_below]).
func _collision_detect_float(
	start_x: float,
	start_y: float,
	start_vx: float,
	start_vy: float,
	first_pass: bool,
) -> bool:
	var used: int = _clamp_float_to_bounds(start_x, start_y)
	var x0: int = round_half_up(start_x)
	var y0: int = round_half_up(start_y)
	var x1: int = round_half_up(x)
	var y1: int = round_half_up(y)
	if x1 == x0 and y1 == y0:
		_remaining_ms -= used
		_record_path(used)
		return false
	var dx: int = x1 - x0
	var dy: int = y1 - y0
	var best_numerator: int = 2
	var best_denominator: int = 1
	var hit_after: Foothold = null
	var hit_before: Foothold = null
	var hit_x: float = 0.0
	var hit_y: float = 0.0
	var nothing_below: bool = ClientRules.classic_world and space.floor_below(x1, y1) == null
	for candidate: Foothold in space.find_footholds(x0, y0, x1, y1):
		if not (
			candidate.is_floor() or candidate.group == space.base_group or candidate.group == group or nothing_below
		):
			continue
		if _is_fall_start_excluded(candidate):
			continue
		var side_start: int = candidate.side_of(x0, y0)
		var side_end: int = candidate.side_of(x1, y1)
		if side_start > 0 or side_end < 0 or (side_start == 0 and side_end == 0):
			continue
		var cross_start: int = dx * (candidate.y1 - y0) - dy * (candidate.x1 - x0)
		var cross_end: int = dx * (candidate.y2 - y0) - dy * (candidate.x2 - x0)
		if cross_start * cross_end > 0:
			continue
		var before: Foothold = candidate
		var after: Foothold = candidate
		if cross_start != 0 and cross_end == 0:
			if candidate.next == null or not Foothold.passes_corner(candidate, candidate.next, x1, y1):
				continue
			after = candidate.next
		elif cross_start == 0:
			if candidate.prev == null or not Foothold.passes_corner(candidate.prev, candidate, x1, y1):
				continue
			before = candidate.prev
		var segment_x: int = candidate.x2 - candidate.x1
		var segment_y: int = candidate.y2 - candidate.y1
		var denominator: int = absi(dx * segment_y - dy * segment_x)
		var numerator: int = absi(
			candidate.x1 * candidate.y2 + y0 * segment_x - x0 * segment_y - candidate.y1 * candidate.x2
		)
		var difference: int = best_numerator * denominator - best_denominator * numerator
		if difference > 0:
			best_denominator = denominator
			best_numerator = numerator
			hit_after = after
			hit_before = before
			@warning_ignore("integer_division")
			var crossing_x: int = (
				dx * (candidate.y1 * candidate.x2 - candidate.x1 * candidate.y2) + segment_x * (x0 * y1 - y0 * x1)
			) / (dy * segment_x - dx * segment_y)
			hit_x = crossing_x
			if dx != 0:
				hit_y = (hit_x - x0) * dy / dx + y0
			else:
				hit_y = (hit_x - candidate.x1) * segment_y / segment_x + candidate.y1
		elif difference == 0:
			if (after.y1 - hit_after.y1) * (hit_after.x2 - hit_after.x1) - (after.x1 - hit_after.x1) * (
				hit_after.y2 - hit_after.y1
			) < 0:
				hit_after = after
			if (before.y2 - hit_before.y1) * (hit_before.x2 - hit_before.x1) - (hit_before.y2 - hit_before.y1) * (
				before.x2 - hit_before.x1
			) < 0:
				hit_before = before
	if hit_after == null or hit_before == null:
		if nothing_below and rescue_from_below:
			var above: Foothold = space.floor_at_or_above(x1, y1, y1 - RESCUE_SEARCH_HEIGHT)
			if above != null:
				_land_rescued(above, used)
				return true
		_remaining_ms -= used
		_record_path(used)
		return false
	var ratio: float = float(best_numerator) / float(best_denominator)
	var consumed: int = int(used * ratio)
	var hit_vx: float = (vx - start_vx) * ratio + start_vx
	var hit_vy: float = (vy - start_vy) * ratio + start_vy
	var target: Foothold
	var speed: float
	if hit_after == hit_before:
		target = hit_after
		speed = target.project(hit_vx, hit_vy)
	else:
		var speed_after: float = hit_after.project(hit_vx, hit_vy)
		var speed_before: float = hit_before.project(hit_vx, hit_vy)
		if speed_after > PROJECTION_EPSILON and speed_before > PROJECTION_EPSILON:
			target = hit_after
			speed = speed_after
		elif speed_after < -PROJECTION_EPSILON and speed_before < -PROJECTION_EPSILON:
			target = hit_before
			speed = speed_before
		else:
			target = hit_after if hit_after.x1 < hit_after.x2 else hit_before
			speed = 0.0
	_remaining_ms -= consumed
	foothold_speed = speed
	foothold_distance = clampf(target.distance_of(hit_x, hit_y), 0.0, target.length)
	if target.is_floor():
		if input_x * foothold_speed >= 0.0:
			foothold_speed = foothold_speed * LANDING_SPEED_FACTOR
		else:
			foothold_speed = 0.0
		_snap_to_foothold(target)
		_set_foothold(target, null, consumed)
	elif first_pass:
		var along: float = target.direction_x * vx + target.direction_y * vy
		var seconds: float = to_seconds(_remaining_ms)
		vx = target.direction_x * along
		vy = target.direction_y * along
		x = (
			(target.direction_x * foothold_speed + vx) * seconds * 0.5
			+ target.direction_x * foothold_distance + target.x1
		)
		y = (
			(target.direction_y * foothold_speed + vy) * seconds * 0.5
			+ target.direction_y * foothold_distance + target.y1
		)
		_record_path(consumed)
	else:
		_snap_to_foothold(target)
		_record_path(consumed)
	return true


## Lands the object on [param on] above it with no speed, using [param used] ms ([member rescue_from_below]).
func _land_rescued(on: Foothold, used: int) -> void:
	foothold_distance = clampf((x - on.x1) / on.direction_x, 0.0, on.length)
	foothold_speed = 0.0
	_snap_to_foothold(on)
	_set_foothold(on, null, used)
	_remaining_ms -= used


## True when [param candidate] can't be landed on after a down-jump (Classic World CollisionDetectFloat
## 0x1409E1719-0x1409E17C4): the foothold the jump started from, and, with server feature flag 635 off (its
## default), that foothold's neighbors unless they are vertical walls, which still block. (v83 instead dropped the
## whole tick's hit when it landed on the starting foothold.)
func _is_fall_start_excluded(candidate: Foothold) -> bool:
	var start: Foothold = fall_start_foothold
	if start == null:
		return false
	if candidate == start:
		return true
	if candidate != start.prev and candidate != start.next:
		return false
	return absf(absf(candidate.direction_y) - 1.0) >= PROJECTION_EPSILON


## Holds the object still for [param duration_ms] while it performs an action (a mob's attack or an NPC's
## gesture; v83 0x9BBDFD / CVecCtrlNpc 0x9C1DAF with no push): it stops, the stop is recorded, and the time
## passes in 30 ms steps.
func hold_still(duration_ms: int) -> void:
	knock_back(duration_ms, 0.0, 0.0)


## Pushes the object along its foothold for [param duration_ms] after a hit (v83 0x9BBDFD on the ground): it
## starts at [param speed] (px/s along the foothold, positive rightwards) slowing by [param deceleration] /
## mass px/s² to a stop, and slides on to the next or previous foothold unless that is a wall, where it stops
## with a third of its speed. In the air it only takes the speed and waits. Recorded in 30 ms steps. With a
## [param stop_x] (Rush's type 5; combat.md 18) it stops within [constant PUSH_STOP_MARGIN] px of that x or once
## past it, and doesn't start when already beyond.
func knock_back(duration_ms: int, speed: float, deceleration: float, stop_x: float = NAN) -> void:
	var goal: bool = not is_nan(stop_x)
	if goal and (stop_x - x) * signf(speed) <= 0.0:
		speed = 0.0
	if foothold != null:
		foothold_speed = speed
		_snap_to_foothold(foothold)
	else:
		vx = speed
		vy = 0.0
	_record_path_event(MovePath.KIND_IMPACT)
	var left_ms: int = duration_ms
	while left_ms > 0:
		var step: int = mini(PATH_STEP_MS, left_ms)
		left_ms -= step
		if foothold == null:
			_record_path(step)
			continue
		if goal:
			foothold_speed = get_push_speed_near_goal(foothold_speed, absf(x - stop_x))
		var before: float = foothold_speed
		var slowed: float = deceleration / attributes.mass * step * 0.001
		if before > 0.0:
			foothold_speed = maxf(before - slowed, 0.0)
		elif before < 0.0:
			foothold_speed = minf(before + slowed, 0.0)
		foothold_distance += (foothold_speed + before) * step * 0.0005
		if foothold_distance > foothold.length:
			var next: Foothold = foothold.next
			if next == null or next.direction_x <= 0.0:
				foothold_speed *= 1.0 / 3.0
				foothold_distance = foothold.length
			else:
				foothold_distance = minf(foothold_distance - foothold.length, next.length)
				_snap_to_foothold(next)
				_set_foothold(next, null, step)
				continue
		elif foothold_distance < 0.0:
			var previous: Foothold = foothold.prev
			if previous == null or previous.direction_x <= 0.0:
				foothold_speed *= 1.0 / 3.0
				foothold_distance = 0.0
			else:
				foothold_distance = maxf(previous.length + foothold_distance, 0.0)
				_snap_to_foothold(previous)
				_set_foothold(previous, null, step)
				continue
		_snap_to_foothold(foothold)
		if goal and foothold_speed != 0.0 and (stop_x - x) * signf(foothold_speed) <= PUSH_STOP_MARGIN:
			foothold_speed = 0.0
		_record_path(step)


## A goal push's speed for its next step, [param distance] px from the goal (combat.md 18, "Rush slide slow-down"):
## inside [constant PUSH_STOP_MARGIN] + [constant PUSH_SLOW_ZONE] a moving object's speed becomes
## min(max(|speed| / 3, distance × 1000 / step ms), |speed|), keeping its sign, so it eases into the goal.
static func get_push_speed_near_goal(speed: float, distance: float) -> float:
	if speed == 0.0 or distance >= PUSH_STOP_MARGIN + PUSH_SLOW_ZONE:
		return speed
	var eased: float = maxf(absf(speed) / PUSH_SLOW_DIVISOR, distance * 1000.0 / PUSH_SLOW_STEP_MS)
	return signf(speed) * minf(eased, absf(speed))


## Moves a playback copy one tick along [member path] (CVecCtrl vtable +48 / +52, 0x9B1703 / 0x9B1719): the
## previous state is kept for drawing, then the path decides the position, speed, foothold and action.
## Returns false when the path had nothing left to play.
func play_path() -> bool:
	_store_previous()
	var state: Dictionary = {
		"x": x,
		"y": y,
		"vx": vx,
		"vy": vy,
		"foothold": get_path_foothold(),
		"action": move_action,
	}
	if not path.advance(state):
		return false
	x = state["x"]
	y = state["y"]
	vx = state["vx"]
	vy = state["vy"]
	if int(state.get("kinds", 0)) & (1 << MovePath.KIND_SNAP):
		_store_previous()
	var on: int = state["foothold"]
	var new_foothold: Foothold = space.get_foothold(on) if on > 0 else null
	if new_foothold != null:
		if new_foothold != foothold:
			fall_start_foothold = null
			last_foothold = new_foothold
			foothold = new_foothold
			if new_foothold.layer != layer or new_foothold.group != group:
				layer = new_foothold.layer
				group = new_foothold.group
				layer_changed.emit(layer)
	else:
		foothold = null
	var new_ladder: LadderRopeData = space.get_ladder_rope(-on) if on < 0 else null
	if new_ladder != null:
		if new_ladder != ladder_rope:
			fall_start_foothold = null
			ladder_rope = new_ladder
			if new_ladder.layer != layer or group != 0:
				layer = new_ladder.layer
				group = 0
				layer_changed.emit(layer)
	else:
		ladder_rope = null
	move_action = state["action"]
	return true


## Records [param elapsed_ms] of movement ending in the current state into [member path] (CVecCtrl vtable +24,
## 0x9B108A): positions and speeds truncated to whole numbers.
func _record_path(elapsed_ms: int) -> void:
	if path != null:
		path.record(
			_path_kind(),
			get_path_foothold(),
			_path_fall_start(),
			int(x),
			int(y),
			int(vx),
			int(vy),
			move_action,
			elapsed_ms,
		)


## Records an event of [param kind] (a jump, a knockback, ...) taking no time (0x52EF17).
func _record_path_event(kind: int) -> void:
	if path != null:
		path.record(kind, get_path_foothold(), _path_fall_start(), int(x), int(y), int(vx), int(vy), move_action, 0)


func _path_kind() -> int:
	return MovePath.KIND_FALL_START if fall_start_foothold != null else MovePath.KIND_NORMAL


## Foothold id for path elements: minus the ladder/rope id while climbing, 0 in the air.
func get_path_foothold() -> int:
	if foothold != null:
		return foothold.id
	if ladder_rope != null:
		return -ladder_rope.id
	return 0


func _path_fall_start() -> int:
	return fall_start_foothold.id if fall_start_foothold != null else 0


## Moves [param speed] toward ±[param limit] by [param force]; never past the limit (client helper).
static func _accelerate(speed: float, force: float, mass: float, limit: float, seconds: float) -> float:
	if limit < 0.0:
		return speed
	if force > 0.0:
		if speed < limit:
			speed = force / mass * seconds + speed
			if speed > limit:
				speed = limit
	elif -limit < speed:
		speed = force / mass * seconds + speed
		if speed < -limit:
			speed = -limit
	return speed


## Slows [param speed] down to ±[param limit] by [param drag] when it is faster than the limit.
static func _limit(speed: float, limit: float, drag: float, mass: float, seconds: float) -> float:
	if speed > limit:
		speed = speed - drag / mass * seconds
		if speed < limit:
			speed = limit
	elif speed < -limit:
		speed = drag / mass * seconds + speed
		if speed > -limit:
			speed = -limit
	return speed


## Slows [param speed] to zero by [param drag].
static func _brake(speed: float, drag: float, mass: float, seconds: float) -> float:
	if speed > 0.0:
		speed = speed - drag / mass * seconds
		if speed < 0.0:
			speed = 0.0
	elif speed < 0.0:
		speed = drag / mass * seconds + speed
		if speed > 0.0:
			speed = 0.0
	return speed
