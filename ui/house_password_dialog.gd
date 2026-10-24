## The house password keypad (decomp/spec/housing.md 10; UI/Housing.img/Password, 130 × 232, modal): keys 1-9 in a
## 3 × 3 grid, * / 0 / backspace under them, the field (27, 36)–(73, 48) with 4 places 11 px apart (a gray * empty, a
## black * or the digit when filled), the hide / unhide toggle at (104, 38), OK (save when setting the password,
## confirm when visiting) enabled at exactly 4 characters, and cancel. Characters are 0-9 and *.
class_name HousePasswordDialog
extends Control

signal confirmed(password: String)

const UI_NAME: String = "Housing"
const ROOT: String = "Password/"
const LENGTH: int = 4
const PLACE_STEP: float = 11.0
const EMPTY_COLOR := Color8(0xA0, 0xA0, 0xA0)
const KEYS: Dictionary[String, String] = {"1": "1", "2": "2", "3": "3", "4": "4", "5": "5", "6": "6", "7": "7", "8": "8",
	"9": "9", "0": "0", "asterisk": "*"}

## True when setting a password (Home Management), false when visiting.
var setting: bool = false
var password: String = ""
var masked: bool = true
var _layout: UiLayoutData
var _layer: Control
var _ok: TextureButton
var _hide_button: TextureButton
var _unhide_button: TextureButton


static func create(is_setting: bool) -> HousePasswordDialog:
	var dialog := HousePasswordDialog.new()
	dialog.setting = is_setting
	return dialog


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout, ROOT + "backgrnd")
	add_child(background)
	size = background.size
	_layer = Control.new()
	_layer.size = size
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.draw.connect(_draw_field)
	add_child(_layer)
	for key: String in KEYS:
		_add_button("button:" + key, func() -> void: _type(KEYS[key]))
	_add_button("button:backspace", func() -> void:
		password = password.left(-1)
		_refresh())
	_hide_button = _add_button("button:passwordhide", func() -> void:
		masked = false
		_refresh())
	_unhide_button = _add_button("button:passwordunhide", func() -> void:
		masked = true
		_refresh())
	_ok = _add_button("button:save" if setting else "button:confirm", func() -> void:
		if password.length() == LENGTH:
			confirmed.emit(password)
			queue_free())
	_add_button("button:cancel", func() -> void: queue_free())
	_refresh()


func _add_button(path: String, on_press: Callable) -> TextureButton:
	var button: TextureButton = UiSceneBuilder.make_button(_layout, ROOT + path)
	Hud.add_button_sounds(button)
	button.pressed.connect(on_press)
	add_child(button)
	return button


func _type(character: String) -> void:
	if password.length() < LENGTH:
		password += character
	_refresh()


func _refresh() -> void:
	_ok.disabled = password.length() != LENGTH
	_hide_button.visible = masked
	_unhide_button.visible = not masked
	_layer.queue_redraw()


func _draw_field() -> void:
	var font: Font = Assets.ui_font(12)
	if font == null:
		return
	var lt := Vector2(_layout.get_vector(ROOT + "password/lt"))
	for index: int in LENGTH:
		var filled: bool = index < password.length()
		var shown: String = "*" if not filled or masked else password[index]
		_layer.draw_string(font, lt + Vector2(PLACE_STEP * index, font.get_ascent(12) - 1), shown,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.BLACK if filled else EMPTY_COLOR)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if key.keycode == KEY_ESCAPE:
		queue_free()
	elif key.keycode == KEY_BACKSPACE:
		password = password.left(-1)
		_refresh()
	elif key.unicode != 0 and char(key.unicode) in "0123456789*":
		_type(char(key.unicode))
	elif key.keycode == KEY_ENTER and password.length() == LENGTH:
		confirmed.emit(password)
		queue_free()
	get_viewport().set_input_as_handled()
