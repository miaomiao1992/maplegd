## The buddy group panel (ui-windows.md 52 "Group panel"; UI/UserList.img/Buddy/Group), beside the user list
## (its "wndOffset" from the window's right edge: (−3, 42)): "backgrnd" 255 × 348 with its "layer:title" and
## "layer:textbox"; the group name edit (8, 45)–(228, 61), hint "Please enter a group name." (SP 4686); the buddies
## (8, 64)–(229, 272) under "list_head", rows of 18 with a check box at (4, y + 3), the name at (23, y + 2) and its
## group at (122, y + 2); "Selected buddies will be moved to the group." (SP 3543) at (6, 274); OK (78, 310), enabled
## with a name, and Cancel (130, 310). Creating starts empty; editing starts with the group's name and its members
## checked. OK with no box checked shows "No buddy selected." (SP 3545).
class_name BuddyGroupPanel
extends Control

## OK: the group's name and the checked buddies' ids; [param old_name] is the edited group's ("" when creating).
signal confirmed(old_name: String, group: String, character_ids: Array)
signal notice_wanted(text: String)
signal closed

const ROOT: String = "Buddy/Group/"
const HINT: String = "Please enter a group name."
const INFO: String = "Selected buddies will be moved to the group."
const NOTHING_CHECKED: String = "No buddy selected."
const EDIT_RECT := Rect2(8, 45, 220, 16)
const LIST_AT := Vector2(8, 64)
const HEAD_HEIGHT: float = 21.0
const ROW_HEIGHT: float = 18.0
const CHECK_AT := Vector2(4, 3)
const NAME_AT := Vector2(23, 2)
const GROUP_AT := Vector2(122, 2)
const INFO_AT := Vector2(6, 274)
const FONT_SIZE: int = 12
const NAME_WIDTH: float = 94.0
const OFFLINE_COLOR := Color8(0xA5, 0xA5, 0xA5)

## The buddies ([member BuddyClient.entries]) and the edited group ("" when creating).
var entries: Array = []
var old_name: String = ""
var _checked: Dictionary[int, bool] = {}
var _edit: LineEdit
var _ok: TextureButton


static func open(buddy_entries: Array, group: String) -> BuddyGroupPanel:
	var panel := BuddyGroupPanel.new()
	panel.entries = buddy_entries
	panel.old_name = group
	return panel


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var layout: UiLayoutData = Assets.ui_layout("UserList")
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	add_child(background)
	size = background.size
	for piece: String in ["layer:title", "layer:textbox"]:
		var rect: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + piece)
		rect.position = -Vector2(layout.get_canvas(ROOT + piece).origin)
		add_child(rect)
	var head: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "list_head")
	head.position = LIST_AT
	add_child(head)
	_edit = LineEdit.new()
	_edit.placeholder_text = HINT
	_edit.max_length = ServerBuddies.GROUP_NAME_MAX
	_edit.add_theme_font_override(&"font", Assets.ui_font(FONT_SIZE))
	_edit.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_edit.add_theme_color_override(&"font_color", Color.BLACK)
	_edit.add_theme_color_override(&"font_placeholder_color", OFFLINE_COLOR)
	_edit.add_theme_color_override(&"caret_color", Color.BLACK)
	for style_name: StringName in [&"normal", &"focus"]:
		var style := StyleBoxEmpty.new()
		style.content_margin_left = 3.0
		_edit.add_theme_stylebox_override(style_name, style)
	add_child(_edit)
	_edit.position = EDIT_RECT.position
	_edit.custom_minimum_size = Vector2.ZERO
	_edit.size = EDIT_RECT.size
	_edit.text = old_name
	LoginArt.ascii_only(_edit)
	_edit.text_changed.connect(func(_text: String) -> void: _ok.disabled = _edit.text.strip_edges().is_empty())
	for index: int in entries.size():
		var entry: Dictionary = entries[index]
		var top: float = LIST_AT.y + HEAD_HEIGHT + index * ROW_HEIGHT
		var check := UiCheckBox.new()
		check.position = Vector2(LIST_AT.x, top) + CHECK_AT
		var character_id: int = int(entry["id"])
		_checked[character_id] = not old_name.is_empty() and str(entry["group"]) == old_name
		check.checked = _checked[character_id]
		check.clicked.connect(func() -> void:
			_checked[character_id] = not _checked[character_id]
			check.checked = _checked[character_id])
		add_child(check)
	var info := UiText.new()
	info.font = Assets.ui_font(FONT_SIZE)
	info.font_size = FONT_SIZE
	info.color = Color.BLACK
	info.text = INFO
	info.position = INFO_AT
	add_child(info)
	_ok = UiSceneBuilder.make_button(layout, ROOT + "button:ok")
	_ok.disabled = old_name.is_empty()
	var cancel: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:cancel")
	for button: TextureButton in [_ok, cancel]:
		Hud.add_button_sounds(button)
		add_child(button)
	_ok.pressed.connect(_confirm)
	cancel.pressed.connect(_close)


func _draw() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	for index: int in entries.size():
		var entry: Dictionary = entries[index]
		var top: float = LIST_AT.y + HEAD_HEIGHT + index * ROW_HEIGHT + font.get_ascent(FONT_SIZE)
		var color: Color = Color.BLACK if int(entry.get("channel", -1)) >= 0 else OFFLINE_COLOR
		draw_string(font, Vector2(LIST_AT.x + NAME_AT.x, top + NAME_AT.y), str(entry["name"]),
				HORIZONTAL_ALIGNMENT_LEFT, NAME_WIDTH, FONT_SIZE, color)
		draw_string(font, Vector2(LIST_AT.x + GROUP_AT.x, top + GROUP_AT.y), str(entry["group"]),
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)


func _confirm() -> void:
	var group: String = _edit.text.strip_edges()
	if group.is_empty():
		return
	var ids: Array = []
	for character_id: int in _checked:
		if _checked[character_id]:
			ids.append(character_id)
	if ids.is_empty():
		notice_wanted.emit(NOTHING_CHECKED)
		return
	confirmed.emit(old_name, group, ids)
	_close()


func _close() -> void:
	closed.emit()
	queue_free()
