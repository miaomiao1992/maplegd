## The mini-game create popup (social.md "Mini games" 2; UI/Minigame.img/Popup, the labels baked in): Omok 266 × 181,
## Match Cards 266 × 208. The title edit at (24, 50) (219 / 218 × 15, 30 characters), the private check box at
## (60, 93) / (60, 120) enabling the password edit at (118, 113) / (118, 140) (128 × 15, 12 characters) over its
## "textinput" / "password" art, Match Cards' board combo ("4 X 3", "5 X 4", "6 X 5") at (170, 83), OK / Cancel at
## (160, 151) / (160, 178) and (210, …). The prompt "Enter the name of the room for the / minigame." (SP 1981; Arial
## 12 white, lines 15 px apart from (50, 19)), the private / public icon box at (16, check box y − 1) and OK disabled
## while the title is empty come from live screenshots. Trailing spaces are trimmed. Its scene
## (res://ui/<client>/MinigameCreateDialog.tscn, made by [method build_extras]) holds one container per game (the
## art, prompt, edits, check box, icon, password art, board combo and buttons); [member kind] picks the one shown.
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
const SCENE_NAME: String = "MinigameCreateDialog"
const KIND_NODES: Dictionary[int, String] = {
	Packet.MINI_ROOM_OMOK: "Omok",
	Packet.MINI_ROOM_MATCH_CARDS: "MatchCards",
}

var kind: int = Packet.MINI_ROOM_OMOK
var _title: LineEdit
var _password: LineEdit
var _check: UiCheckBox
var _combo: UiComboBox
var _privacy_icon: TextureRect
var _password_art: Array[TextureRect] = []
var _ok: TextureButton


static func ask(room_kind: int) -> MinigameCreateDialog:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	var dialog: MinigameCreateDialog
	if ResourceLoader.exists(path):
		dialog = load(path).instantiate() as MinigameCreateDialog
	else:
		dialog = MinigameCreateDialog.new()
		dialog.build_extras()
	dialog.kind = room_kind
	return dialog


## Adds the dialog's nodes (saved with its scene): a container per game.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	if layout == null or basic == null:
		return
	for each_kind: int in LAYOUTS:
		add_child(_build_kind(layout, basic, each_kind))


static func _build_kind(layout: UiLayoutData, basic: UiLayoutData, each_kind: int) -> Control:
	var spec: Array = LAYOUTS[each_kind]
	var holder := Control.new()
	holder.name = KIND_NODES[each_kind]
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, spec[0])
	background.name = "Background"
	holder.add_child(background)
	holder.size = background.size
	for line: int in PROMPT.size():
		var label := UiText.new()
		label.name = "Prompt%d" % line
		label.font = Assets.ui_font(FONT_SIZE)
		label.font_size = FONT_SIZE
		label.color = Color.WHITE
		label.text = PROMPT[line]
		label.position = PROMPT_AT + Vector2(0, PROMPT_PITCH * line)
		holder.add_child(label)
	holder.add_child(_make_edit("Title", TITLE_AT, Vector2(float(spec[1]), 15), TITLE_LIMIT))
	var check_at: Vector2 = spec[2]
	var password_at: Vector2 = spec[3]
	var icon := TextureRect.new()
	icon.name = "PrivacyIcon"
	icon.position = Vector2(PRIVACY_ICON_LEFT, check_at.y - 1)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(icon)
	for entry: Array in [
		["Popup/textinput", password_at - Vector2(1, 1)],
		["Popup/password", Vector2(check_at.x, password_at.y + 4)],
	]:
		var art := TextureRect.new()
		art.name = str(entry[0]).get_file()
		art.position = entry[1]
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(art)
	var password: LineEdit = _make_edit("Password", password_at, PASSWORD_SIZE, PASSWORD_LIMIT)
	password.secret = true
	holder.add_child(password)
	var check := UiCheckBox.new()
	check.name = "Check"
	check.position = check_at
	holder.add_child(check)
	if each_kind == Packet.MINI_ROOM_MATCH_CARDS:
		var combo := UiComboBox.new(BOARDS, COMBO_SIZE)
		combo.name = "Combo"
		combo.centered = true
		combo.position = COMBO_AT
		holder.add_child(combo)
	var button_y: float = spec[4]
	for entry: Array in [["BtOK2", OK_X], ["BtCancel2", CANCEL_X]]:
		var button: TextureButton = UiSceneBuilder.make_state_button(basic, entry[0])
		button.name = entry[0]
		button.position = Vector2(entry[1], button_y)
		holder.add_child(button)
	return holder


static func _make_edit(edit_name: String, at: Vector2, edit_size: Vector2, limit: int) -> LineEdit:
	var edit: LineEdit = RoomChatLog.make_plain_input(limit)
	edit.name = edit_name
	edit.position = at
	edit.custom_minimum_size = Vector2.ZERO
	edit.size = edit_size
	return edit


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not has_node(KIND_NODES[kind]):
		return
	for each_kind: int in KIND_NODES:
		(get_node(KIND_NODES[each_kind]) as CanvasItem).visible = each_kind == kind
	var holder: Control = get_node(KIND_NODES[kind])
	size = holder.size
	# The other game's container goes so its edits can't take focus.
	for each_kind: int in KIND_NODES:
		if each_kind != kind:
			get_node(KIND_NODES[each_kind]).queue_free()
	_title = holder.get_node(^"Title")
	_password = holder.get_node(^"Password")
	LoginArt.ascii_only(_title)
	LoginArt.ascii_only(_password)
	_title.text_changed.connect(
		func(_text: String) -> void:
			_refresh_ok(),
	)
	_privacy_icon = holder.get_node(^"PrivacyIcon")
	_password_art.assign([holder.get_node(^"textinput"), holder.get_node(^"password")])
	_check = holder.get_node(^"Check")
	_check.clicked.connect(
		func() -> void:
			_check.checked = not _check.checked
			_refresh_privacy(),
	)
	_combo = holder.get_node_or_null(^"Combo")
	# Not saved with the scene: the board names.
	if _combo != null:
		_combo.options = BOARDS
	for entry: Array in [["BtOK2", true], ["BtCancel2", false]]:
		var button: TextureButton = holder.get_node(str(entry[0]))
		Hud.add_button_sounds(button)
		button.pressed.connect(_confirm if entry[1] else queue_free)
		if entry[1]:
			_ok = button
	_title.text_submitted.connect(
		func(_text: String) -> void:
			_confirm(),
	)
	_title.grab_focus.call_deferred()
	_refresh_privacy()
	_refresh_ok()


func _refresh_ok() -> void:
	if _ok != null:
		_ok.disabled = _title.text.strip_edges().is_empty()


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
