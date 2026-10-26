## The client's slider control (decomp/spec/ui-windows.md 73c / 73d; UI/Slider.img/0): only the 22 × 14 thumb is drawn
## (the track is in the window's art), its center at pos × (width − 27) / (positions − 1) + 13. A press anywhere
## jumps to the nearest position and drags (following the mouse x outside too); the wheel moves a virtual x by 1 px a
## notch, then snaps; the Options window moves it with Left / Right / Home / End when focused. The click sound plays on
## the press and the release (73d). Hover art only over the thumb; disabled (or one position) shows thumbDisabled.
## The thumb is clipped 5 px before the right end (live).
class_name UiSlider
extends Control

signal value_changed(value: int)

const UI_NAME: String = "Slider"
const THUMB_WIDTH: float = 22.0
const THUMB_HALF: float = 11.0
const TRAVEL_MARGIN: float = 27.0
const CENTER_OFFSET: float = 13.0
const CLIP_RIGHT: float = 5.0
const SLIDER_HEIGHT: float = 14.0

@export var positions: int = 2
@export var value: int = 0
@export var disabled: bool = false

var _dragging: bool = false
var _hovered: bool = false
var _virtual_x: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE


func _ready() -> void:
	if not has_node(^"Clip"):
		# The thumb is cut 5 px before the control's right end (live: its shadow columns at the last position).
		var clip := Control.new()
		clip.name = "Clip"
		clip.clip_contents = true
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.size = Vector2(size.x - CLIP_RIGHT, SLIDER_HEIGHT)
		add_child(clip)
		var thumb := TextureRect.new()
		thumb.name = "Thumb"
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.add_child(thumb)
	mouse_exited.connect(
		func() -> void:
			_hovered = false
			_show_thumb(),
	)
	_show_thumb()


func set_value(new_value: int, notify: bool = false) -> void:
	var clamped: int = clampi(new_value, 0, maxi(positions - 1, 0))
	var moved: bool = clamped != value
	value = clamped
	_show_thumb()
	if moved and notify:
		value_changed.emit(value)


func get_thumb_center() -> float:
	if positions <= 1:
		return size.x / 2.0
	return value * (size.x - TRAVEL_MARGIN) / (positions - 1) + CENTER_OFFSET


func _show_thumb() -> void:
	var thumb: TextureRect = get_node_or_null(^"Clip/Thumb")
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if thumb == null or layout == null:
		return
	var state: String = "thumbNormal"
	if disabled or positions <= 1:
		state = "thumbDisabled"
	elif _dragging:
		state = "thumbPressed"
	elif _hovered:
		state = "thumbMouseOver"
	var art: SpriteData = layout.get_canvas("0/" + state)
	thumb.texture = art.texture if art != null else null
	thumb.size = art.texture.get_size() if art != null else Vector2(THUMB_WIDTH, SLIDER_HEIGHT)
	thumb.position = Vector2(floorf(get_thumb_center() - THUMB_HALF), 0)


func _value_at(x: float) -> int:
	if positions <= 1:
		return 0
	return roundi((x - CENTER_OFFSET) * (positions - 1) / (size.x - TRAVEL_MARGIN))


## The cursor over a slider with a range (state 8; M: over the whole control, and its art).
func get_cursor_state(_at: Vector2) -> int:
	return GameCursor.SLIDER if not disabled and positions > 1 else GameCursor.NORMAL


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _dragging:
			set_value(_value_at(motion.position.x), true)
		else:
			var over: bool = absf(motion.position.x - get_thumb_center()) <= THUMB_HALF
			if over != _hovered:
				_hovered = over
				if over:
					Sfx.play(self, "UI/BtMouseOver")
				_show_thumb()
		return
	var button := event as InputEventMouseButton
	if button == null:
		return
	if button.button_index == MOUSE_BUTTON_LEFT:
		var was_dragging: bool = _dragging
		_dragging = button.pressed
		if button.pressed or was_dragging:
			Sfx.play(self, "UI/BtMouseClick")
		if button.pressed:
			set_value(_value_at(button.position.x), true)
		_show_thumb()
		accept_event()
	elif button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		# The wheel moves a virtual x a pixel a notch, then snaps (73d).
		if absf(_virtual_x - get_thumb_center()) > (size.x - TRAVEL_MARGIN) / maxf(positions - 1, 1):
			_virtual_x = get_thumb_center()
		_virtual_x += 1.0 if button.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1.0
		set_value(_value_at(_virtual_x), true)
		accept_event()
