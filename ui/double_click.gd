## CW's double-click (decomp/spec/items.md "The inventory double-click"): a second press on the same target
## within the system double-click time (500 ms by default) counts. The windows keep this clock of their own
## instead of [member InputEventMouseButton.double_click], whose interval is the OS's.
class_name DoubleClick
extends RefCounted

## The system double-click time's default.
const INTERVAL_MS: int = 500
## A press this close to the last one (±px on each axis, the system double-click size) is on the same spot
## ([method press_at]).
const BOX: float = 4.0

var _last_ms: int = -INTERVAL_MS
## The last press's target (null: none).
var _last_target: Variant = null


## Whether a press on [param target] at [param now_ms] is the second of a double-click (nothing is recorded).
func is_double(target: Variant, now_ms: int) -> bool:
	return (
		_last_target != null and typeof(target) == typeof(_last_target)
		and target == _last_target and now_ms - _last_ms <= INTERVAL_MS
	)


## Remembers a press on [param target] at [param now_ms] as the first of a possible double-click.
func record(target: Variant, now_ms: int) -> void:
	_last_target = target
	_last_ms = now_ms


## Forgets the last press: the next one is a first click.
func reset() -> void:
	_last_target = null
	_last_ms = -INTERVAL_MS


## A press on [param target] at [param now_ms]: true when it completes a double-click (which then starts over:
## a third press is a first click again); the press is remembered otherwise.
func press(target: Variant, now_ms: int) -> bool:
	if is_double(target, now_ms):
		reset()
		return true
	record(target, now_ms)
	return false


## [method press] for a press at [param at] (window coordinates): the same spot is within [constant BOX] px of the
## last press on each axis.
func press_at(at: Vector2, now_ms: int) -> bool:
	var last: Variant = _last_target
	if last is Vector2 and now_ms - _last_ms <= INTERVAL_MS:
		var from: Vector2 = last
		if at.x >= from.x - BOX and at.x < from.x + BOX and at.y >= from.y - BOX and at.y < from.y + BOX:
			reset()
			return true
	record(at, now_ms)
	return false
