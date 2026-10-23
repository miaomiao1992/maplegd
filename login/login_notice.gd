## A login-stage notice (decomp/spec/login-screens.md "Notices"): Notice/backgrnd/1 at (558, 293) on screen with
## the baked text Notice/text/<key> at (17, 13), and an OK (BtYes) or Yes / No row centered 13 px above the bottom.
## It slides in from (+20, −20) over 100 ms and fades out over 300 ms; everything behind it is blocked. Enter
## answers yes, Esc no.
class_name LoginNotice
extends Control

## The player answered (OK counts as yes).
signal answered(yes: bool)

const AT := Vector2(558, 293)
const TEXT_AT := Vector2(17, 13)
const BUTTON_BOTTOM: int = 13
const BUTTON_GAP: int = 4
const SLIDE_FROM := Vector2(20, -20)
const SLIDE_MS: float = 100.0
const FADE_MS: float = 300.0

var _box := Control.new()
var _elapsed_ms: float = 0.0
var _closing_ms: float = -1.0


## A notice showing text [param key]; Yes / No when [param question], else OK.
static func create(key: String, question: bool = false) -> LoginNotice:
	var notice := LoginNotice.new()
	notice._build(LoginArt.layout(), key, question)
	return notice


func _build(art: UiLayoutData, key: String, question: bool) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	var background: TextureRect = LoginArt.canvas(art, "Notice/backgrnd/1", Vector2.ZERO)
	if background == null:
		push_warning("Login notice art is missing.")
		return
	background.position = Vector2.ZERO
	_box.add_child(background)
	var height: float = background.size.y
	var label: TextureRect = LoginArt.canvas(art, "Notice/text/" + key, Vector2.ZERO)
	if label != null:
		label.position = TEXT_AT
		_box.add_child(label)
	else:
		push_warning("No login notice text %s." % key)
	var buttons: Array[TextureButton] = [LoginArt.state_button(art, "Notice/BtYes", Vector2.ZERO)]
	if question:
		buttons.append(LoginArt.state_button(art, "Notice/BtNo", Vector2.ZERO))
	var row_width: float = -BUTTON_GAP
	for button: TextureButton in buttons:
		row_width += button.texture_normal.get_size().x + BUTTON_GAP
	var x: float = floorf((background.size.x - row_width) / 2.0)
	for index: int in buttons.size():
		var button: TextureButton = buttons[index]
		var size_of: Vector2 = button.texture_normal.get_size()
		button.position = Vector2(x, height - BUTTON_BOTTOM - size_of.y)
		x += size_of.x + BUTTON_GAP
		var yes: bool = index == 0
		button.pressed.connect(func() -> void: _close(yes))
		_box.add_child(button)
	_box.position = AT + SLIDE_FROM


func _process(delta: float) -> void:
	_elapsed_ms += delta * 1000.0
	if _closing_ms >= 0.0:
		_closing_ms += delta * 1000.0
		_box.modulate.a = 1.0 - minf(_closing_ms / FADE_MS, 1.0)
		if _closing_ms >= FADE_MS:
			queue_free()
		return
	_box.position = AT + SLIDE_FROM * (1.0 - minf(_elapsed_ms / SLIDE_MS, 1.0))


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or _closing_ms >= 0.0:
		return
	if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		_close(true)
	elif key.keycode == KEY_ESCAPE:
		_close(false)
	get_viewport().set_input_as_handled()


func _close(yes: bool) -> void:
	if _closing_ms >= 0.0:
		return
	_closing_ms = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	answered.emit(yes)
