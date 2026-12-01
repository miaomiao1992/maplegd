## Makes a point trail a moving target, like Shape2D's "loose" vector modifier (IWzVector2D::looseLevel).
##
## Per axis, while the point is more than [constant DEAD_ZONE] px from the target, the gap shrinks with the
## time since the last update following [code]1 / gap' = 1 / gap + elapsed_ms / (1000 * level)[/code]:
## large gaps close quickly, small ones slowly, and inside the dead zone the point does not move at all.
class_name LooseEasing
extends RefCounted

## Gap in pixels below which the point stays where it is.
const DEAD_ZONE: float = 28.0

## Higher levels close the gap more slowly.
var level: int

var _started: bool = false
var _x: float = 0.0
var _y: float = 0.0
var _time_ms: int = 0


func _init(loose_level: int) -> void:
	level = loose_level


## Moves the point toward [param target] for the time [param time_ms] and returns it in whole pixels. The
## first update after creation or [method reset] snaps the point onto the target.
func update(target: Vector2i, time_ms: int) -> Vector2i:
	if not _started:
		_started = true
		_x = target.x
		_y = target.y
		_time_ms = time_ms
		return target
	var elapsed_ms: int = time_ms - _time_ms
	_x = _ease_axis(target.x, _x, elapsed_ms)
	_y = _ease_axis(target.y, _y, elapsed_ms)
	_time_ms = time_ms
	# Rounded half away from zero (map-rendering.md 18).
	return Vector2i(roundi(_x), roundi(_y))


## Continues from an exact earlier state: the unrounded position ([param x], [param y]; separate floats
## because [Vector2] is single precision) and the time it was computed at.
func set_state(x: float, y: float, time_ms: int) -> void:
	_started = true
	_x = x
	_y = y
	_time_ms = time_ms


## Makes the next [method update] snap onto its target.
func reset() -> void:
	_started = false


func _ease_axis(target: float, current: float, elapsed_ms: int) -> float:
	var gap: float = absf(target - current)
	if gap > DEAD_ZONE:
		var scale: float = 1000.0 * level
		gap = maxf(scale * gap / (elapsed_ms * gap + scale), 0.0)
	return target - gap if target >= current else target + gap
