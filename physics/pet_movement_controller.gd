## Moves the local character's pet after its owner (decomp/spec/pets.md "Movement" 1, rewritten 2026-10-28). The pet
## aims [constant AHEAD] px to the side its owner faces. A standing pet starts walking when it is farther than the
## stop distance ([constant STOP_DISTANCE], [constant SETTLED_STOP_DISTANCE] once the target has been still for
## [constant SETTLE_MS] and the pet is right of it) or than [constant START_DISTANCE]; a walking one keeps on until
## it is within the stop distance; after the target has been still for [constant SETTLE_MS] a standing pet creeps to
## within [constant CREEP_DISTANCE]. It walks on its owner's shoe, faster by the distance. It jumps (the owner's jump)
## toward an owner above on another platform, up a rising wall ahead, and at a ledge when the owner is level or above
## (else half the time it walks off); it down-jumps to an owner level or below on another platform. It warps to the
## owner when the owner is outside x ± [constant WARP_X] / y ± [constant WARP_Y] of it and near the ground, or after
## [constant AIR_WARP_MS] without a foothold. It snaps onto the owner's ladder or rope and climbs with them; when the
## owner leaves it, the pet waits [constant LADDER_WAIT_MS] and jumps off toward them. With the auto-move skill it
## walks to [member drop_x] instead while one is set (pets.md "Pickup" 3). Like the player's, it records its path for
## the others.
class_name PetMovementController
extends MovementController

## Emitted when the pet warps to its owner (the warp effect plays).
signal warped

const AHEAD: int = 60
const STOP_DISTANCE: int = 100
const SETTLED_STOP_DISTANCE: int = 40
const START_DISTANCE: int = 80
## The start distance of the long-range pets.
const LONG_START_DISTANCE: int = 170
const LONG_RANGE_PETS: Array[int] = [5000023, 5000032]
const SETTLE_MS: int = 3000
const CREEP_DISTANCE: int = 10
## The target is clamped to the owner's platform when the ground under it is this far below the owner.
const TARGET_DROP_LIMIT: int = 30
const WALL_AHEAD: int = 40
const WATER_BELOW: int = 50
const WARP_X: int = 800
const WARP_Y: int = 200
## The owner must be this close above the ground for a warp.
const WARP_GROUND: int = 50
const AIR_WARP_MS: int = 5000
const LADDER_WAIT_MS: int = 200
## Stops this close to a ledge.
const LEDGE_MARGIN: float = 4.0
## The hop off a ladder toward the owner (px/s; assumed).
const LADDER_HOP_VX: float = 120.0
const LADDER_HOP_VY: float = -200.0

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
var _direction: int = 0
## The target x and how long it has stayed there.
var _target_x: float = NAN
var _target_still_ms: int = 0
var _tick_ms: int = 0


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


## Climbs with the owner while they're on a ladder or rope; true while the pet is on one.
func _follow_ladder(elapsed_ms: int) -> bool:
	if followed.ladder_rope != null:
		_left_ladder_ms = -1
		ladder_rope = followed.ladder_rope
		foothold = null
		x = ladder_rope.x
		y = clampf(followed.y, ladder_rope.y1, ladder_rope.y2)
		vx = 0.0
		vy = 0.0
		move_action = MoveAction.make(
			MoveAction.LADDER if ladder_rope.is_ladder else MoveAction.ROPE,
			MoveAction.is_facing_left(move_action),
		)
		return true
	if ladder_rope == null:
		return false
	if _left_ladder_ms < 0:
		_left_ladder_ms = 0
	_left_ladder_ms += elapsed_ms
	if _left_ladder_ms < LADDER_WAIT_MS:
		return true
	# Off the ladder toward the owner.
	var toward: float = signf(followed.x - x)
	ladder_rope = null
	_left_ladder_ms = -1
	vx = toward * LADDER_HOP_VX
	vy = LADDER_HOP_VY
	var facing_left: bool = toward < 0.0 if toward != 0.0 else MoveAction.is_facing_left(move_action)
	move_action = MoveAction.make(MoveAction.JUMP, facing_left)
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
	var target: float = _get_target()
	var offset: float = target - x
	var distance: float = absf(offset)
	var settled: bool = _target_still_ms > SETTLE_MS
	var stop: int = SETTLED_STOP_DISTANCE if settled and x > target else STOP_DISTANCE
	var start: int = LONG_START_DISTANCE if pet_id in LONG_RANGE_PETS else START_DISTANCE
	if not is_nan(drop_x):
		stop = CREEP_DISTANCE
	if _direction == 0:
		if distance > stop or distance > start or (settled and distance > CREEP_DISTANCE):
			_direction = 1 if offset > 0.0 else -1
	elif signf(offset) != float(_direction):
		_direction = 0
	elif distance < (CREEP_DISTANCE if settled else stop):
		_direction = 0
	_set_speed(distance, stop)
	if _direction != 0 and _is_wall_ahead(_direction):
		# (b) A rising wall within reach: hop up.
		request_jump()
	if _is_in_water() and y - followed.y > WATER_BELOW:
		# (d) A swim stroke up toward the owner.
		request_jump()
	return _jump_at_ledge(level_or_above)


## Where the pet walks to: the auto-move drop, else [constant AHEAD] px to the side the owner faces, kept on the
## owner's platform when the ground under it is more than [constant TARGET_DROP_LIMIT] px below the owner. Also times
## how long the target has stood still.
func _get_target() -> float:
	var target: float
	if not is_nan(drop_x):
		target = drop_x
	else:
		target = followed.x + (-AHEAD if MoveAction.is_facing_left(followed.move_action) else AHEAD)
		var ground: Array = space.find_foothold_below(int(target), int(followed.y))
		if followed.foothold != null and (ground[0] == null or int(ground[1]) - followed.y > TARGET_DROP_LIMIT):
			var platform: Vector2 = _get_run_range(followed.foothold)
			target = clampf(target, platform.x, platform.y)
	_target_still_ms = _target_still_ms + _tick_ms if target == _target_x else 0
	_target_x = target
	return target


## The walking speed: the owner's walk speed × max(1, [param distance] / [param stop]).
func _set_speed(distance: float, stop: int) -> void:
	var ratio: float = maxf(1.0, distance / stop) if _direction != 0 else 1.0
	attributes.walk_speed = followed.attributes.walk_speed * ratio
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
