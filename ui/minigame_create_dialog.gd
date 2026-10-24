## The mini-game create popup (social.md "Mini games" 2; UI/Minigame.img/Popup, the labels baked in): Omok 266 × 181,
## Match Cards 266 × 208. The title edit at (24, 50) (219 / 218 × 15, 30 characters), the private check box at
## (60, 93) / (60, 120) enabling the password edit at (118, 113) / (118, 140) (128 × 15, 12 characters) over its
## "textinput" / "password" art, Match Cards' board combo ("4 X 3", "5 X 4", "6 X 5") at (170, 83), OK / Cancel at
## (160, 151) / (160, 178) and (210, …). The prompt "Enter the name of the room for the / minigame." (SP 1981; Arial
## 12 white, lines 15 px apart from (50, 19)), the private / public icon box at (16, check box y − 1) and OK disabled
## while the title is empty come from live screenshots. Trailing spaces are trimmed.
class_name MinigameCreateDialog
extends Control

signal confirmed(title: String, is_private: bool, password: String, board: int)

const UI_NAME: String = "Minigame"
const FONT_SIZE: int = 12
const TITLE_AT := Vector2(24, 50)
const TITLE_LIMIT: int = 30
const PASSWORD_LIMIT: int = 12
const BOARDS: Array[String] = ["4 X 3", "5 X 4", "6 X 5"]
## Per kind: [background, title width, check box, password edit, OK y].
const LAYOUTS: Dictionary[int, Array] = {
	Packet.MINI_ROOM_OMOK: ["Popup/backgrnd_omok", 219.0, Vector2(60, 93), Vector2(118, 113), 151.0],
	Packet.MINI_ROOM_MATCH_CARDS: ["Popup/backgrnd_match_cards", 218.0, Vector2(60, 120), Vector2(118, 140), 178.0],
}
const PASSWORD_SIZE := Vector2(128, 15)
const COMBO_AT := Vector2(170, 83)
const COMBO_SIZE := Vector2(75, 17)
const OK_X: float = 160.0
const CANCEL_X: float = 210.0
const PRIVACY_ICON_LEFT: float = 16.0
const PROMPT: Array[String] = ["Enter the name of the room for the", "minigame."]
const PROMPT_AT := Vector2(50, 19)
const PROMPT_PITCH: float = 15.0

var kind: int = Packet.MINI_ROOM_OMOK
var _title: LineEdit
var _password: LineEdit
var _check: UiCheckBox
var _combo: UiComboBox
var _privacy_icon: TextureRect
var _password_art: Array[TextureRect] = []
var _ok: TextureButton


static func ask(room_kind: int) -> MinigameCreateDialog:
	var dialog := MinigameCreateDialog.new()
	dialog.kind = room_kind
	return dialog


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	if layout == null or basic == null:
		return
	var spec: Array = LAYOUTS[kind]
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, spec[0])
	add_child(background)
	size = background.size
	for line: int in PROMPT.size():
		var label := UiText.new()
		label.font = Assets.ui_font(FONT_SIZE)
		label.font_size = FONT_SIZE
		label.color = Color.WHITE
		label.text = PROMPT[line]
		label.position = PROMPT_AT + Vector2(0, PROMPT_PITCH * line)
		add_child(label)
	_title = _make_edit(TITLE_AT, Vector2(float(spec[1]), 15), TITLE_LIMIT)
	_title.text_changed.connect(func(_text: String) -> void: _refresh_ok())
	var check_at: Vector2 = spec[2]
	var password_at: Vector2 = spec[3]
	_privacy_icon = TextureRect.new()
	_privacy_icon.position = Vector2(PRIVACY_ICON_LEFT, check_at.y - 1)
	_privacy_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_privacy_icon)
	for entry: Array in [["Popup/textinput", password_at - Vector2(1, 1)], ["Popup/password", Vector2(check_at.x,
			password_at.y + 4)]]:
		var art := TextureRect.new()
		art.name = str(entry[0]).get_file()
		art.position = entry[1]
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(art)
		_password_art.append(art)
	_password = _make_edit(password_at, PASSWORD_SIZE, PASSWORD_LIMIT)
	_password.secret = true
	_check = UiCheckBox.new()
	_check.position = check_at
	_check.clicked.connect(func() -> void:
		_check.checked = not _check.checked
		_refresh_privacy())
	add_child(_check)
	if kind == Packet.MINI_ROOM_MATCH_CARDS:
		_combo = UiComboBox.new(BOARDS, COMBO_SIZE)
		_combo.centered = true
		_combo.position = COMBO_AT
		add_child(_combo)
	var button_y: float = spec[4]
	for entry: Array in [["BtOK2", OK_X, true], ["BtCancel2", CANCEL_X, false]]:
		var button: TextureButton = UiSceneBuilder.make_state_button(basic, entry[0])
		button.position = Vector2(entry[1], button_y)
		Hud.add_button_sounds(button)
		add_child(button)
		button.pressed.connect(_confirm if entry[2] else queue_free)
		if entry[2]:
			_ok = button
	_title.text_submitted.connect(func(_text: String) -> void: _confirm())
	_title.grab_focus.call_deferred()
	_refresh_privacy()
	_refresh_ok()


func _refresh_ok() -> void:
	if _ok != null:
		_ok.disabled = _title.text.strip_edges().is_empty()


func _make_edit(at: Vector2, edit_size: Vector2, limit: int) -> LineEdit:
	var edit: LineEdit = RoomChatLog.make_input(limit)
	edit.position = at
	edit.custom_minimum_size = Vector2.ZERO
	add_child(edit)
	edit.size = edit_size
	return edit


## The password edit and its art follow the check box, and the icon shows private or public.
func _refresh_privacy() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var on: bool = _check.checked
	_password.editable = on
	if not on:
		_password.clear()
	var suffix: String = "_enabled" if on else "_disabled"
	for art: TextureRect in _password_art:
		var canvas: SpriteData = layout.get_canvas("Popup/%s%s" % [art.name, suffix])
		art.texture = canvas.texture if canvas != null else null
	var icon: SpriteData = layout.get_canvas("Popup/icon_private" if on else "Popup/icon_public")
	_privacy_icon.texture = icon.texture if icon != null else null


func _confirm() -> void:
	var entered: String = _title.text.strip_edges(false, true)
	if not entered.strip_edges().is_empty():
		confirmed.emit(entered, _check.checked, _password.text, _combo.selected if _combo != null else 0)
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()
