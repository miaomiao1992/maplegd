## A check box or radio from UI/Basic.img's "CheckBox/0" (12 × 12; frame 0 off, 1 checked, 2 / 3 disabled off /
## checked; decomp/spec/ui-drawing.md "Key bindings"). It has no hover or pressed look; a left press captures it and
## the release over it emits [signal clicked] (ui-windows.md 73d: release toggles; moving off first doesn't), and its
## owner decides what changes (a radio group, a toggle). The frame shown is a [TextureRect]
## child.
class_name UiCheckBox
extends Control

signal clicked

const BASIC_UI: String = "Basic"
const FRAMES: String = "CheckBox/0"
const SIZE := Vector2(12, 12)

var checked: bool = false:
	set(value):
		checked = value
		_show_frame()
var disabled: bool = false:
	set(value):
		disabled = value
		_show_frame()

var _frame: TextureRect
## A left press began on the box and its release is awaited.
var _pressing: bool = false


func _init() -> void:
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_frame = TextureRect.new()
	_frame.name = "Frame"
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame, false, Node.INTERNAL_MODE_FRONT)
	_show_frame()


func _ready() -> void:
	# Again once in the tree: a scene may be made before the asset root is set.
	_show_frame()


## The frame for the state: 0 off, 1 checked, + 2 disabled (at −its origin).
func _show_frame() -> void:
	if _frame == null:
		return
	var basic: UiLayoutData = Assets.ui_layout(BASIC_UI)
	var frame: SpriteData = (
		basic.get_named_frame(FRAMES, str(int(checked) + (2 if disabled else 0))) if basic != null else null
	)
	_frame.texture = frame.texture if frame != null else null
	if frame != null and frame.texture != null:
		_frame.position = -Vector2(frame.origin)
		_frame.size = frame.texture.get_size()


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT or disabled:
		return
	if button.pressed:
		_pressing = true
	elif _pressing:
		_pressing = false
		if Rect2(Vector2.ZERO, size).has_point(button.position):
			clicked.emit()
	accept_event()
