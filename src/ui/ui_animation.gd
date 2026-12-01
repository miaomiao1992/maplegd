@tool
## A UI animation (numbered canvases with delays, e.g. the status bar's "alertHP"): each frame drawn at −(its
## origin) from this node, looping or played once.
class_name UiAnimation
extends Control

## Emitted when an animation played once has shown its last frame to the end.
signal finished

@export var animation: SpriteAnimationData:
	set(value):
		animation = value
		restart()
@export var looping: bool = true
@export var playing: bool = true
## Played once, it stays on its last frame instead of hiding (an opening roll that rests open).
@export var keep_last: bool = false

var _elapsed_ms: float = 0.0
## The frame [method _draw] last drew: a redraw is queued only when the frame to show changes.
var _drawn_frame: SpriteData


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Plays from the first frame.
func restart() -> void:
	_elapsed_ms = 0.0
	queue_redraw()


## Plays once from the first frame and shows the node.
func play_once() -> void:
	looping = false
	playing = true
	visible = true
	restart()


func _process(delta: float) -> void:
	if not playing or animation == null or animation.frames.is_empty():
		return
	_elapsed_ms += delta * 1000.0
	if not looping and _elapsed_ms >= animation.get_duration():
		playing = false
		visible = keep_last
		finished.emit()
	# Hidden, only the time runs on (Godot redraws the node when it shows again).
	if is_visible_in_tree() and _current_frame() != _drawn_frame:
		queue_redraw()


func _draw() -> void:
	var frame: SpriteData = _current_frame()
	_drawn_frame = frame
	if frame != null and frame.texture != null:
		draw_texture(frame.texture, -Vector2(frame.origin))
		# The node has no size and draws at −origin, so the renderer is told where the frame really is; otherwise a
		# camera culls it whenever the node's own position is off screen (e.g. a login window's corner).
		RenderingServer.canvas_item_set_custom_rect(
			get_canvas_item(),
			true,
			Rect2(-Vector2(frame.origin), frame.texture.get_size()),
		)


func _current_frame() -> SpriteData:
	if animation == null or animation.frames.is_empty():
		return null
	var time: float = fmod(_elapsed_ms, maxf(animation.get_duration(), 1.0)) if looping else _elapsed_ms
	for frame: SpriteData in animation.frames:
		time -= frame.delay
		if time < 0.0:
			return frame
	return animation.frames[-1]
