## The title step (decomp/spec/login-screens.md "Title"; UI/Login.img/ClassicIntro): the login signboard's ID and
## password boxes (the board itself is part of the stage map), Login, the "Save login ID" check, Quit and the
## ambient effects. Find ID / Find PW / Register / Homepage are shown but do nothing. Enter logs in, Tab moves
## between the boxes.
class_name TitleWindow
extends Control

## Log in with [param account_name] and [param password] (already checked locally).
signal login_requested(account_name: String, password: String)
## Quit (the host asks first).
signal quit_pressed
## A notice to show (a Notice/text key).
signal notice_requested(key: String)

const ART: String = "ClassicIntro/"
const WINDOW_SIZE := Vector2(800, 600)
const EFFECT_COUNT: int = 6
const IDLE_BUTTONS: Array[String] = ["find_id", "find_pw", "register", "homepage"]
const EDIT_SIZE := Vector2(186, 28)
const EDIT_INSET: int = 6
const EDIT_FONT_SIZE: int = 12
const ACCOUNT_MAX: int = 64
const PASSWORD_MAX: int = 16
## The validation limits (login-screens.md "Title").
const ACCOUNT_LIMIT: int = 50
const PASSWORD_MIN: int = 5
const PASSWORD_LIMIT: int = 16
## Where the saved login ID is kept.
const SETTINGS_PATH: String = "user://login.cfg"
const SETTINGS_SECTION: String = "login"

var _art: UiLayoutData
var _account := LineEdit.new()
var _password := LineEdit.new()
var _save_id: bool = false
var _check: TextureRect
## Input is ignored while the step's camera moves.
var locked: bool = false


static func create() -> TitleWindow:
	var window := TitleWindow.new()
	window._art = LoginArt.layout()
	window._build()
	return window


func _build() -> void:
	size = WINDOW_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var login: TextureButton = LoginArt.widget_button(_art, ART + "button:login")
	login.pressed.connect(_on_login)
	add_child(login)
	var quit: TextureButton = LoginArt.widget_button(_art, ART + "button:quit")
	quit.pressed.connect(func() -> void: if not locked: quit_pressed.emit())
	add_child(quit)
	for button_name: String in IDLE_BUTTONS:
		add_child(LoginArt.widget_button(_art, ART + "button:" + button_name))
	_set_up_edit(_account, Vector2(_art.get_vector(ART + "vector:textAccount")), ACCOUNT_MAX)
	_set_up_edit(_password, Vector2(_art.get_vector(ART + "vector:textPassword")), PASSWORD_MAX)
	_password.secret = true
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH) == OK:
		_account.text = str(settings.get_value(SETTINGS_SECTION, "account", ""))
		_save_id = not _account.text.is_empty()
	_check = TextureRect.new()
	_check.position = Vector2(_art.get_vector(ART + "check:check_saved/lt"))
	_check.mouse_filter = Control.MOUSE_FILTER_STOP
	_check.gui_input.connect(_on_check_input)
	add_child(_check)
	# The "Save login ID" label is a button of its own; it toggles the check too.
	var label: TextureButton = LoginArt.widget_button(_art, ART + "button:login_saved")
	label.pressed.connect(_toggle_save_id)
	add_child(label)
	_refresh_check()
	# The ambient light rays draw over the board's controls (live screenshots).
	for index: int in EFFECT_COUNT:
		add_child(LoginArt.animation(_art, ART + "animation:effect%d" % index, Vector2.ZERO))


## Focuses the ID box, or the password box when an ID is saved.
func focus_first() -> void:
	(_password if not _account.text.is_empty() else _account).grab_focus()


func _set_up_edit(edit: LineEdit, at: Vector2, max_length: int) -> void:
	edit.max_length = max_length
	edit.flat = true
	edit.add_theme_font_override(&"font", Assets.ui_font(EDIT_FONT_SIZE))
	edit.add_theme_font_size_override(&"font_size", EDIT_FONT_SIZE)
	edit.add_theme_color_override(&"font_color", Color.WHITE)
	edit.add_theme_constant_override(&"minimum_character_width", 0)
	var style := StyleBoxEmpty.new()
	style.content_margin_left = EDIT_INSET
	for box: StringName in [&"normal", &"focus", &"read_only"]:
		edit.add_theme_stylebox_override(box, style)
	edit.text_submitted.connect(func(_text: String) -> void: _on_login())
	add_child(edit)
	edit.position = at - Vector2(EDIT_INSET, EDIT_INSET)


# Sized once in the tree with their overrides, or the default theme's minimum height sticks.
func _ready() -> void:
	_account.size = EDIT_SIZE
	_password.size = EDIT_SIZE


func _on_check_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_toggle_save_id()


func _toggle_save_id() -> void:
	if not locked:
		_save_id = not _save_id
		_refresh_check()


func _refresh_check() -> void:
	var sprite: SpriteData = _art.get_canvas(ART + "check:check_saved/%s" % ("checked" if _save_id else "unchecked"))
	if sprite != null:
		_check.texture = sprite.texture
		_check.size = sprite.texture.get_size()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_TAB and not locked:
		(_password if _account.has_focus() else _account).grab_focus()
		get_viewport().set_input_as_handled()


## The client's checks (empty ID; an ID over 50; a password not 5–16 long), then the login request. The ID is kept
## when "Save login ID" is on.
func _on_login() -> void:
	if locked:
		return
	if _account.text.is_empty():
		notice_requested.emit("pleaseEnterAccountInformation")
		return
	if _account.text.length() > ACCOUNT_LIMIT:
		notice_requested.emit("notRegisteredID")
		return
	if _password.text.length() < PASSWORD_MIN or _password.text.length() > PASSWORD_LIMIT:
		notice_requested.emit("incorrectPassword")
		return
	var settings := ConfigFile.new()
	settings.set_value(SETTINGS_SECTION, "account", _account.text if _save_id else "")
	settings.save(SETTINGS_PATH)
	login_requested.emit(_account.text, _password.text)
