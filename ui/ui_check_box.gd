## A check box or radio from UI/Basic.img's "CheckBox/0" (12 × 12; frame 0 off, 1 checked, 2 / 3 disabled off /
## checked; decomp/spec/ui-drawing.md "Key bindings"). It has no hover or pressed look; a click emits
## [signal clicked] and its owner decides what changes (a radio group, a toggle).
class_name UiCheckBox
extends Control

signal clicked

const BASIC_UI: String = "Basic"
const FRAMES: String = "CheckBox/0"
const SIZE := Vector2(12, 12)

var checked: bool = false:
	set(value):
		checked = value
		queue_redraw()
var disabled: bool = false:
	set(value):
		disabled = value
		queue_redraw()


func _init() -> void:
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP


func _draw() -> void:
	var basic: UiLayoutData = Assets.ui_layout(BASIC_UI)
	if basic == null:
		return
	var frame: SpriteData = basic.get_named_frame(FRAMES, str(int(checked) + (2 if disabled else 0)))
	if frame != null and frame.texture != null:
		draw_texture(frame.texture, -Vector2(frame.origin))


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT and not disabled:
		clicked.emit()
		accept_event()
