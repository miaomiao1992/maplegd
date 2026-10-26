## Moves the local character's pet after its owner (decomp/spec/pets.md "Movement" 1; numbers H, meaning M). The
## pet aims [constant BEHIND] px behind the owner (by its facing) and walks when it is at least its stop distance
## away, or more than [constant NEAR] px while the owner isn't moving vertically, faster the farther it is. It warps
## to the owner when the owner is outside x ± [constant WARP_X] / y ± [constant WARP_Y] of it (and stands on a
## foothold), or after [constant AIR_WARP_MS] without a foothold. It snaps onto the owner's ladder or rope and climbs
## with them; when the owner leaves it, the pet waits [constant LADDER_WAIT_MS] and jumps off toward them. On another
## platform group it walks toward the owner and down-jumps when the owner is below; it never walks off a ledge.
## With the auto-move skill it walks to [member drop_x] instead while one is set (pets.md "Pickup" 3). Like the
## player's, it records its path for the others.
class_name PetMovementController
extends MovementController

## Emitted when the pet warps to its owner (the warp effect plays).
signal warped

const BEHIND: int = 60
const STOP_DISTANCE: int = 40
const NEAR: int = 10
## The speed-up from the distance is capped at this ratio (assumed; pets.md gives the ratio only).
const MAX_SPEED_RATIO: float = 2.0
const WARP_X: int = 800
const WARP_Y: int = 200
const AIR_WARP_MS: int = 5000
const LADDER_WAIT_MS: int = 200
## The owner is "below" on another group when this far lower (assumed).
const BELOW_MARGIN: int = 20
## Stops this close to a ledge.
const LEDGE_MARGIN: float = 4.0
## The hop off a ladder toward the owner (px/s; assumed).
const LADDER_HOP_VX: float = 120.0
const LADDER_HOP_VY: float = -200.0

## The owner's movement.
var followed: MovementController
## The x of the drop the pet walks to (auto-move), or NAN to follow the owner.
var drop_x: float = NAN
var _air_ms: int = 0
var _left_ladder_ms: int = -1
var _direction: int = 0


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
	if _follow_ladder(elapsed_ms):
		_record_path(elapsed_ms)
		return
	var dx: float = followed.x - x
	var dy: float = followed.y - y
	if followed.foothold != null and (absf(dx) > WARP_X or absf(dy) > WARP_Y):
		_warp()
		_record_path(elapsed_ms)
		return
	_air_ms = 0 if foothold != null else _air_ms + elapsed_ms
	if _air_ms >= AIR_WARP_MS and followed.foothold != null:
		_warp()
		_record_path(elapsed_ms)
		return
	_steer_toward(dx)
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


## Picks the walking direction and speed for this tick from the owner's offset [param dx].
func _steer_toward(dx: float) -> void:
	var same_group: bool = foothold == null or followed.foothold == null or followed.group == group
	var target: float = dx
	if not is_nan(drop_x):
		target = drop_x - x
	elif same_group:
		target = dx + (BEHIND if MoveAction.is_facing_left(followed.move_action) else -BEHIND)
	var distance: float = absf(target)
	var owner_vertical: bool = (absf(followed.vy) > 0.0 or followed.foothold == null) and is_nan(drop_x)
	if _direction == 0:
		if distance >= STOP_DISTANCE or (distance > NEAR and not owner_vertical):
			_direction = 1 if target > 0.0 else -1
	elif distance <= NEAR or signf(target) != float(_direction):
		_direction = 0
	# Another group below: down-jump to it.
	if not same_group and foothold != null and followed.y > y + BELOW_MARGIN and absf(dx) < STOP_DISTANCE:
		request_down_jump(foothold)
	if _direction != 0 and foothold != null and _at_ledge(_direction):
		_direction = 0
	# The pet walks on its owner's shoe (pets.md "Movement": 125 × the owner's walk speed), faster by the distance to
	# the owner (|dx| / stop distance).
	var ratio: float = clampf(absf(dx) / STOP_DISTANCE, 1.0, MAX_SPEED_RATIO) if _direction != 0 else 1.0
	attributes.walk_speed = followed.attributes.walk_speed * ratio
	input_x = _direction
	input_y = 0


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
