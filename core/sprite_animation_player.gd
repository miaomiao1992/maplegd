@tool
## Shows a [SpriteAnimationData] anchored at the node position, advancing frames by their delays. It is a
## [Sprite2D] showing the current frame (its texture, origin and a0 / a1 opacity), so the editor can select
## it by clicking on it; the frame comes from the animation, so the scene doesn't store the sprite's texture.
class_name SpriteAnimationPlayer
extends Sprite2D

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
## The frame a looping, non-zigzag animation goes back to after its last (an object's "repeat", map-rendering.md 5a).
@export var loop_from: int = 0
## When false, frames only advance through [method advance] (e.g. from logic ticks).
@export var autoplay: bool = true

var frame_index: int = 0
## How far into the current frame playback is (0 to 1), for frames driven by game logic; drives the a0 → a1
## alpha fade.
var frame_progress: float = 0.0

var _elapsed_ms: float = 0.0
var _step: int = 1


func _init() -> void:
	centered = false


func _process(delta: float) -> void:
	if autoplay:
		advance(delta * 1000.0)


func _validate_property(property: Dictionary) -> void:
	# Set from the current frame.
	if property.name in [&"texture", &"offset", &"centered", &"self_modulate"]:
		property.usage = PROPERTY_USAGE_NONE


## Returns the opacity of [param sprite] at [param progress] (0 to 1) through it: its WZ "a0" (start) fading
## to "a1" (end), both 0-255, each first lowered by [param lowered] (floored at 0); a1 defaults to a0, a0 to fully
## opaque. A frame without a0 / a1 stays opaque (assumed: the lowering only touches the fade values it has).
static func get_frame_alpha(sprite: SpriteData, progress: float, lowered: int = 0) -> float:
	if not sprite.properties.has("a0") and not sprite.properties.has("a1"):
		return 1.0
	var start: float = maxf(float(sprite.get_property("a0", 255)) - lowered, 0.0)
	var end: float = maxf(float(sprite.get_property("a1", sprite.get_property("a0", 255))) - lowered, 0.0)
	return clampf(lerpf(start, end, clampf(progress, 0.0, 1.0)) / 255.0, 0.0, 1.0)


## The current frame's opacity now ([method get_frame_alpha]; 1 without a frame).
func get_current_alpha(lowered: int = 0) -> float:
	var shown: SpriteData = get_current_frame()
	if shown == null:
		return 1.0
	return get_frame_alpha(shown, frame_progress if not autoplay else _elapsed_ms / maxf(shown.delay, 1.0), lowered)


## Returns the frame being shown, or null.
func get_current_frame() -> SpriteData:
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
	_update_view()


## Advances the animation by [param milliseconds].
func advance(milliseconds: float) -> void:
	if animation == null or animation.frames.is_empty():
		return
	if animation.frames.size() < 2 and looping:
		return
	_elapsed_ms += milliseconds
	if (animation.frames[frame_index] as SpriteData).properties.has("a1"):
		_update_view()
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
		_update_view()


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
			next_index = clampi(loop_from, 0, count - 1)
	frame_index = next_index
	return true


## Shows frame [param index] of [param shown] without restarting playback timing (for animations driven
## frame by frame by game logic).
func show_frame(shown: SpriteAnimationData, index: int) -> void:
	if animation != shown:
		animation = shown
	if frame_index != index:
		frame_index = index
		frame_progress = 0.0
		_update_view()


## Sets how far into the current frame logic-driven playback is (0 to 1), redrawing when it fades.
func set_frame_progress(progress: float) -> void:
	frame_progress = progress
	var shown: SpriteData = get_current_frame()
	if shown != null and shown.properties.has("a1"):
		_update_view()


## Shows the current frame: its texture with its origin on the node's position, at its opacity.
func _update_view() -> void:
	var shown: SpriteData = get_current_frame()
	texture = _get_frame_texture(shown) if shown != null else null
	if shown == null:
		return
	offset = -Vector2(shown.origin)
	self_modulate.a = get_frame_alpha(shown, frame_progress if not autoplay else _elapsed_ms / maxf(shown.delay, 1.0))


## The texture [param shown] is drawn with: its own (a subclass may draw it from a copy).
func _get_frame_texture(shown: SpriteData) -> Texture2D:
	return shown.texture
