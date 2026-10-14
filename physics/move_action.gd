## Movement action codes as encoded by the client: [code](action << 1) | facing_left[/code].
##
## The packed value is what movement paths carry; use the helpers to read and build it.
class_name MoveAction
extends RefCounted

const WALK: int = 1
const STAND: int = 2
const JUMP: int = 3
const ALERT: int = 4
const PRONE: int = 5
const FLY: int = 6
const LADDER: int = 7
const ROPE: int = 8
const DEAD: int = 9


## Packs [param action] and a facing direction into a move-action code.
static func make(action: int, facing_left: bool) -> int:
	return (action << 1) | int(facing_left)


## Returns the action part of a packed move-action code.
static func get_action(code: int) -> int:
	return code >> 1


## Returns true when a packed move-action code faces left.
static func is_facing_left(code: int) -> bool:
	return code & 1 == 1


## Returns [param code] with its facing taken from [param input_x] when it is non-zero.
static func face(code: int, input_x: int) -> int:
	if input_x == 0:
		return code
	return make(get_action(code), input_x < 0)
