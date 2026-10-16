## Draws a [SpriteAnimationData] anchored at the node position, advancing frames by their delays.
class_name SpriteAnimationPlayer
extends Node2D

## Emitted when a non-looping animation shows its last frame to the end.
signal finished

## The animation to play; assigning restarts it.
@export var animation: SpriteAnimationData:
	set(value):
		animation = value
		restart()
## Plays the frames forwards then backwards (WZ "zigzag").
@export var zigzag: bool = false
@export var looping: bool = true
## When false, frames only advance through [method advance] (e.g. from logic ticks).
@export var autoplay: bool = true

var frame_index: int = 0

var _elapsed_ms: float = 0.0
var _step: int = 1


func _process(delta: float) -> void:
	if autoplay:
		advance(delta * 1000.0)


func _draw() -> void:
	var frame: SpriteData = get_frame()
	if frame != null and frame.texture != null:
		draw_texture(frame.texture, -Vector2(frame.origin))


## Returns the frame being shown, or null.
func get_frame() -> SpriteData:
	if animation == null or animation.frames.is_empty():
		return null
	return animation.frames[frame_index]


## Restarts from the first frame.
func restart() -> void:
	frame_index = 0
	_elapsed_ms = 0.0
	_step = 1
	if animation != null:
		zigzag = int(animation.get_property("zigzag", 0)) != 0
	queue_redraw()


## Advances the animation by [param milliseconds].
func advance(milliseconds: float) -> void:
	if animation == null or animation.frames.size() < 2:
		return
	_elapsed_ms += milliseconds
	var changed: bool = false
	while true:
		var delay: int = maxi(animation.frames[frame_index].delay, 1)
		if _elapsed_ms < delay:
			break
		_elapsed_ms -= delay
		changed = true
		if not _step_frame():
			_elapsed_ms = 0.0
			finished.emit()
			break
	if changed:
		queue_redraw()


func _step_frame() -> bool:
	var count: int = animation.frames.size()
	var next_index: int = frame_index + _step
	if next_index >= count or next_index < 0:
		if not looping:
			return false
		if zigzag:
			_step = -_step
			next_index = frame_index + _step
		else:
			next_index = 0
	frame_index = next_index
	return true


## Shows frame [param index] of [param shown] without restarting playback timing (for animations driven
## frame by frame by game logic).
func show_frame(shown: SpriteAnimationData, index: int) -> void:
	if animation != shown:
		animation = shown
	if frame_index != index:
		frame_index = index
		queue_redraw()
