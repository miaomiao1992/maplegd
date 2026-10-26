## The title step (decomp/spec/login-screens.md "Title"; UI/Login.img/ClassicIntro), on its scene
## (res://ui/<client>/LoginTitle.tscn, made by [method build_extras]): the login signboard's ID and password boxes
## (the board itself is part of the stage map), Login, the "Save login ID" check and its label button, Quit and the
## ambient light rays over them. Find ID / Find PW / Register / Homepage are shown but do nothing. Enter logs in, Tab
## moves between the boxes; both boxes take printable ASCII only and the password shows asterisks.
class_name TitleWindow
extends Control

## Log in with [param account_name] and [param password] (already checked locally).
signal login_requested(account_name: String, password: String)
## Quit (the host asks first).
signal quit_pressed
## A notice to show (a Notice/text key).
signal notice_requested(key: String)

const UI_NAME: String = "LoginTitle"
const ART: String = "ClassicIntro/"
const WINDOW_SIZE := Vector2(800, 600)
const EFFECT_COUNT: int = 6
const IDLE_BUTTONS: Array[String] = ["find_id", "find_pw", "register", "homepage"]
const LOGIN: NodePath = ^"Login"
const QUIT: NodePath = ^"Quit"
const ACCOUNT: NodePath = ^"Account"
const PASSWORD: NodePath = ^"Password"
const CHECK: NodePath = ^"Check"
const SAVE_LABEL: NodePath = ^"SaveLabel"
const EDIT_SIZE := Vector2(186, 28)
const EDIT_INSET: int = 6
const EDIT_FONT_SIZE: int = 12
const ACCOUNT_MAX: int = 64
const PASSWORD_MAX: int = 16
## The password mask ([S] in the spec; asterisks as v83 and the launcher's masked ID show).
const PASSWORD_MASK: String = "*"
## The validation limits (login-screens.md "Title").
const ACCOUNT_LIMIT: int = 50
const PASSWORD_MIN: int = 5
const PASSWORD_LIMIT: int = 16
## Where the saved login ID is kept.
const SETTINGS_PATH: String = "user://login.cfg"
const SETTINGS_SECTION: String = "login"

var _art: UiLayoutData
var _account: LineEdit
var _password: LineEdit
var _check: TextureRect
var _save_id: bool = false
## Input is ignored while the step's camera moves.
var locked: bool = false


static func create() -> TitleWindow:
	var window := UiSceneBuilder.instantiate(UI_NAME) as TitleWindow
	if window == null:
		window = TitleWindow.new()
		window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): the buttons, the two boxes, the check and the light rays.
func build_extras() -> void:
	_art = LoginArt.layout()
	size = WINDOW_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(LoginArt.widget_button(_art, ART + "button:login"), String(LOGIN))
	_add(LoginArt.widget_button(_art, ART + "button:quit"), String(QUIT))
	for button_name: String in IDLE_BUTTONS:
		_add(LoginArt.widget_button(_art, ART + "button:" + button_name), button_name)
	_add(_make_edit(Vector2(_art.get_vector(ART + "vector:textAccount")), ACCOUNT_MAX), String(ACCOUNT))
	var password: LineEdit = _make_edit(Vector2(_art.get_vector(ART + "vector:textPassword")), PASSWORD_MAX)
	password.secret = true
	password.secret_character = PASSWORD_MASK
	_add(password, String(PASSWORD))
	var check := TextureRect.new()
	check.position = Vector2(_art.get_vector(ART + "check:check_saved/lt"))
	check.mouse_filter = Control.MOUSE_FILTER_STOP
	_add(check, String(CHECK))
	_add(LoginArt.widget_button(_art, ART + "button:login_saved"), String(SAVE_LABEL))
	# The ambient light rays draw over the board's controls (live screenshots).
	for index: int in EFFECT_COUNT:
		_add(LoginArt.animation(_art, ART + "animation:effect%d" % index, Vector2.ZERO), "Effect%d" % index)


func _add(node: Control, node_name: String) -> void:
	node.name = node_name
	add_child(node)


func _make_edit(at: Vector2, max_length: int) -> LineEdit:
	var edit := LineEdit.new()
	edit.position = at - Vector2(EDIT_INSET, EDIT_INSET)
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
	return edit


func _ready() -> void:
	_art = LoginArt.layout()
	_account = get_node(ACCOUNT)
	_password = get_node(PASSWORD)
	_check = get_node(CHECK)
	# Sized here, in the tree with their overrides, or the default theme's minimum height sticks.
	for edit: LineEdit in [_account, _password]:
		edit.size = EDIT_SIZE
		LoginArt.ascii_only(edit)
		edit.text_submitted.connect(
			func(_text: String) -> void:
				_on_login(),
		)
	(get_node(LOGIN) as TextureButton).pressed.connect(_on_login)
	(get_node(QUIT) as TextureButton).pressed.connect(
		func() -> void:
			if not locked:
				quit_pressed.emit(),
	)
	(get_node(SAVE_LABEL) as TextureButton).pressed.connect(_toggle_save_id)
	_check.gui_input.connect(_on_check_input)
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH) == OK:
		_account.text = str(settings.get_value(SETTINGS_SECTION, "account", ""))
		_save_id = not _account.text.is_empty()
	_refresh_check()


## Focuses the ID box, or the password box when an ID is saved.
func focus_first() -> void:
	(_password if not _account.text.is_empty() else _account).grab_focus()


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
