## The house password keypad (decomp/spec/housing.md 10; UI/Housing.img/Password, 130 × 232, modal): keys 1-9 in a
## 3 × 3 grid, * / 0 / backspace under them, the field (27, 36)–(73, 48) with 4 places 11 px apart (a gray * empty, a
## black * or the digit when filled), the hide / unhide toggle at (104, 38), OK (save when setting the password,
## confirm when visiting) enabled at exactly 4 characters, and cancel. Characters are 0-9 and *. Its scenes
## (res://ui/<client>/HousePasswordDialog.tscn for visiting and HousePasswordSetDialog.tscn for setting, made by
## [method build_extras]) hold the art, the four places, the keys and the buttons.
class_name HousePasswordDialog
extends Control

signal confirmed(password: String)

const UI_NAME: String = "Housing"
const VISIT_SCENE: String = "HousePasswordDialog"
const SET_SCENE: String = "HousePasswordSetDialog"
const ROOT: String = "Password/"
const LENGTH: int = 4
const PLACE_STEP: float = 11.0
const PLACE_RISE: float = 1.0
const FONT_SIZE: int = 12
const EMPTY_COLOR := Color8(0xA0, 0xA0, 0xA0)
const MASK: String = "*"
const KEYS: Dictionary[String, String] = {
	"1": "1",
	"2": "2",
	"3": "3",
	"4": "4",
	"5": "5",
	"6": "6",
	"7": "7",
	"8": "8",
	"9": "9",
	"0": "0",
	"asterisk": "*",
}
const BACKSPACE: String = "backspace"
const HIDE: String = "passwordhide"
const UNHIDE: String = "passwordunhide"
const CANCEL: String = "cancel"
## The OK button's art: "save" when setting the password, "confirm" when visiting.
const OK_SAVE: String = "save"
const OK_CONFIRM: String = "confirm"
const FIELD: NodePath = ^"Field"

## True when setting a password (Home Management), false when visiting.
var setting: bool = false
var password: String = ""
var masked: bool = true
var _ok: TextureButton
var _hide_button: TextureButton
var _unhide_button: TextureButton


static func create(is_setting: bool) -> HousePasswordDialog:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SET_SCENE if is_setting else VISIT_SCENE)
	var dialog: HousePasswordDialog
	if ResourceLoader.exists(path):
		dialog = load(path).instantiate() as HousePasswordDialog
	else:
		dialog = HousePasswordDialog.new()
		dialog.setting = is_setting
		dialog.build_extras()
	dialog.setting = is_setting
	return dialog


## Adds the dialog's nodes (saved with its scene; the setting one's when the node is named [constant SET_SCENE], as
## the importer names it): the background, the four places, the keys, backspace, the hide / unhide toggle, OK and
## cancel.
func build_extras() -> void:
	if String(name) == SET_SCENE:
		setting = true
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	var field := Control.new()
	field.name = String(FIELD)
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.position = Vector2(layout.get_vector(ROOT + "password/lt"))
	add_child(field)
	for index: int in LENGTH:
		var place := UiText.new()
		place.name = "Place%d" % index
		place.font = Assets.ui_font(FONT_SIZE)
		place.font_size = FONT_SIZE
		place.position = Vector2(PLACE_STEP * index, -PLACE_RISE)
		field.add_child(place)
	for button_name: String in KEYS.keys() + [BACKSPACE, HIDE, UNHIDE, OK_SAVE if setting else OK_CONFIRM, CANCEL]:
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:" + button_name)
		button.name = button_name
		add_child(button)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not has_node(CANCEL):
		return
	for key: String in KEYS:
		_connect(
			key,
			func() -> void:
				_type(KEYS[key]),
		)
	_connect(
		BACKSPACE,
		func() -> void:
			password = password.left(-1)
			_refresh(),
	)
	_hide_button = _connect(
		HIDE,
		func() -> void:
			masked = false
			_refresh(),
	)
	_unhide_button = _connect(
		UNHIDE,
		func() -> void:
			masked = true
			_refresh(),
	)
	_ok = _connect(
		OK_SAVE if setting else OK_CONFIRM,
		func() -> void:
			if password.length() == LENGTH:
				confirmed.emit(password)
				queue_free(),
	)
	_connect(
		CANCEL,
		func() -> void:
			queue_free(),
	)
	_refresh()


func _connect(button_name: String, on_press: Callable) -> TextureButton:
	var button: TextureButton = get_node(button_name)
	Hud.add_button_sounds(button)
	button.pressed.connect(on_press)
	return button


func _type(character: String) -> void:
	if password.length() < LENGTH:
		password += character
	_refresh()


func _refresh() -> void:
	_ok.disabled = password.length() != LENGTH
	_hide_button.visible = masked
	_unhide_button.visible = not masked
	var field: Control = get_node(FIELD)
	for index: int in LENGTH:
		var place: UiText = field.get_child(index)
		var filled: bool = index < password.length()
		place.text = MASK if not filled or masked else password[index]
		place.color = Color.BLACK if filled else EMPTY_COLOR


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
