## Moves an NPC back and forth inside its roaming range (the client's CVecCtrlNpc).
##
## NPCs only update every 90 ms (every third tick) and either idle or stroll in a random direction.
class_name NpcMovementController
extends MovementController

## Milliseconds between two NPC updates.
const UPDATE_INTERVAL_MS: int = 90
## The client converts decision durations from milliseconds to updates by dividing by this.
const DECISION_DIVISOR: int = 90
const RAND_MAX: int = 32767

## True when the NPC template has a walking animation.
var can_move: bool = false

var _direction: int = 0
var _decision_updates: int = 0
var _accumulated_ms: int = 0
var _random := RandomNumberGenerator.new()


## Configures the NPC: whether it walks and the horizontal range ([param range_left]..[param range_right])
## it stays in.
func setup(walks: bool, range_left: int, range_right: int) -> void:
	can_move = walks
	left = range_left
	right = range_right


func prepare_update(elapsed_ms: int) -> int:
	super.prepare_update(elapsed_ms)
	if not can_move:
		return 0
	_accumulated_ms += elapsed_ms
	if _accumulated_ms < UPDATE_INTERVAL_MS:
		return 0
	_accumulated_ms -= UPDATE_INTERVAL_MS
	return UPDATE_INTERVAL_MS


func update(elapsed_ms: int) -> void:
	if _decision_updates <= 0:
		if _rand() % 5 != 0:
			_direction = 0
			@warning_ignore("integer_division")
			_decision_updates = (_rand() % 2000 + 1000) / DECISION_DIVISOR
		else:
			@warning_ignore("integer_division")
			_decision_updates = (_rand() % 1000 + 500) / DECISION_DIVISOR
			_direction = -1 if _rand() % 2 != 0 else 1
		_steer(_direction)
	_decision_updates -= 1
	super.update(elapsed_ms)
	if _direction != 0 and x == previous_x:
		_direction = -_direction
		_steer(_direction)


func _resolve_move_action(horizontal: int, _vertical: int, current: int) -> int:
	if horizontal == 0:
		return MoveAction.make(MoveAction.STAND, MoveAction.is_facing_left(current))
	return MoveAction.make(MoveAction.WALK if can_move else MoveAction.STAND, horizontal < 0)


func _steer(horizontal: int) -> void:
	input_x = horizontal
	input_y = 0
	move_action = _resolve_move_action(horizontal, 0, move_action)


func _rand() -> int:
	return _random.randi_range(0, RAND_MAX)
