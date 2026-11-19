## The buddy group panel (ui-windows.md 52 "Group panel"; v2.0.0 layout in ui-drawing.md "User List";
## UI/UserList.img/Buddy/Group), beside the user list (its "wndOffset" from the window's right edge: (−3, 41)):
## "backgrnd" 253 × 325 with the title "CREATE NEW GROUP" and the name box baked in; the group name edit
## (14, 53)–(239, 66), hint "Please enter a group name." (SP 4686); "Selected buddies will be moved to the group."
## (SP 3548) at (8, 81), above the list; the buddies (8, 100)–(229, 286) under "list_head", rows of 18 with a check
## box at (4, y + 3), the name at (23, y + 2) and its group at (122, y + 2), scrolled by the VScr4 bar at (231, 100),
## 184 long; OK (114, 299), enabled with a name, and Cancel (182, 299), 65 × 19. Creating starts empty; editing
## starts with the group's name and its members checked. OK with no box checked shows "No buddy selected."
## (SP 3545). Assumed: the head stays while the rows scroll, a row a step. Its scene
## (res://ui/<client>/BuddyGroupPanel.tscn, made by [method build_extras]) holds the art, the edit, the info line,
## the scroll bar and the buttons; a row (check box, name, group) is made per buddy on open.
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
const HEAD_HEIGHT: float = 21.0
const ROW_HEIGHT: float = 18.0
const CHECK_AT := Vector2(4, 3)
const NAME_AT := Vector2(23, 2)
const GROUP_AT := Vector2(122, 2)
const FONT_SIZE: int = 12
## A LineEdit's height in the name edit's font.
const EDIT_HEIGHT: float = 23.0
const NAME_WIDTH: float = 94.0
const SCENE_NAME: String = "BuddyGroupPanel"
const ROWS: NodePath = ^"List/Rows"
const SCROLL: NodePath = ^"ScrollBar"
const SCROLL_PIECES: String = "VScr4"
const SCROLL_WIDTH: float = 15.0

## The buddies ([member BuddyClient.entries]) and the edited group ("" when creating).
var entries: Array = []
var old_name: String = ""
var _checked: Dictionary[int, bool] = { }
var _edit: LineEdit
var _ok: TextureButton


static func open(buddy_entries: Array, group: String) -> BuddyGroupPanel:
	var panel := UiSceneBuilder.instantiate(SCENE_NAME) as BuddyGroupPanel
	if panel == null:
		panel = BuddyGroupPanel.new()
		panel.build_extras()
	panel.entries = buddy_entries
	panel.old_name = group
	return panel


## Adds the panel's nodes (saved with its scene): the art, the edit, the rows' holder, the info line and the buttons.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout("UserList")
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	background.name = "Background"
	add_child(background)
	size = background.size
	var list_at := Vector2(layout.get_vector(ROOT + "vector:list_lt"))
	var list_size: Vector2 = Vector2(layout.get_vector(ROOT + "vector:list_rb")) - list_at
	var edit_at := Vector2(layout.get_vector(ROOT + "vector:edit_lt"))
	var head: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "list_head")
	head.name = "Head"
	head.position = list_at
	add_child(head)
	var edit := LineEdit.new()
	edit.name = "Edit"
	UiTheme.apply(edit, UiTheme.HINT_EDIT_NARROW)
	edit.placeholder_text = HINT
	edit.max_length = Buddies.GROUP_NAME_MAX
	# The data's edit rect is one text line (13 px); the taller LineEdit is centered on it so its text sits there.
	var edit_size: Vector2 = Vector2(layout.get_vector(ROOT + "vector:edit_rb")) - edit_at
	edit.position = edit_at - Vector2(0, floorf((EDIT_HEIGHT - edit_size.y) / 2.0))
	edit.size = Vector2(edit_size.x, EDIT_HEIGHT)
	add_child(edit)
	# The rows show in the list's rect under its head; the rest is clipped away and reached with the bar.
	var list := Control.new()
	list.name = String(ROWS.get_name(0))
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.clip_contents = true
	list.position = list_at + Vector2(0, HEAD_HEIGHT)
	list.size = list_size - Vector2(0, HEAD_HEIGHT)
	add_child(list)
	var rows := Control.new()
	rows.name = String(ROWS.get_name(1))
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_child(rows)
	var scroll := UiScrollBar.new()
	scroll.name = String(SCROLL)
	scroll.pieces = SCROLL_PIECES
	scroll.position = Vector2(layout.get_vector(ROOT + "scroll:list_scroll/lt"))
	scroll.size = Vector2(SCROLL_WIDTH, int(layout.get_value(ROOT + "scroll:list_scroll/length", list_size.y)))
	add_child(scroll)
	var info := UiText.new()
	info.name = "Info"
	info.font = Assets.ui_font(FONT_SIZE)
	info.font_size = FONT_SIZE
	info.color = Color.BLACK
	info.text = INFO
	info.position = Vector2(layout.get_vector(ROOT + "infoOffset"))
	add_child(info)
	for button_name: String in ["ok", "cancel"]:
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:" + button_name)
		button.name = button_name
		add_child(button)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not has_node(ROWS):
		return
	_edit = get_node(^"Edit")
	_edit.text = old_name
	TextFilter.guard(_edit)
	_edit.text_changed.connect(
		func(_text: String) -> void:
			_ok.disabled = _edit.text.strip_edges().is_empty(),
	)
	var rows: Control = get_node(ROWS)
	for index: int in entries.size():
		rows.add_child(_make_row(index, entries[index]))
	var scroll: UiScrollBar = get_node(SCROLL)
	scroll.set_range(entries.size(), floori((rows.get_parent() as Control).size.y / ROW_HEIGHT), 0)
	scroll.scrolled.connect(
		func(first: int) -> void:
			rows.position.y = -first * ROW_HEIGHT,
	)
	_ok = get_node(^"ok")
	_ok.disabled = old_name.is_empty()
	var cancel: TextureButton = get_node(^"cancel")
	_ok.pressed.connect(_confirm)
	cancel.pressed.connect(_close)


## Buddy row [param index]: its check box (checked for the edited group's members), name (cut to 94 px) and group,
## gray while offline.
func _make_row(index: int, entry: Dictionary) -> Control:
	var row := Control.new()
	row.name = "Row%d" % index
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.position.y = index * ROW_HEIGHT
	var check := UiCheckBox.new()
	check.position = CHECK_AT
	var character_id: int = int(entry["id"])
	_checked[character_id] = not old_name.is_empty() and str(entry["group"]) == old_name
	check.checked = _checked[character_id]
	check.clicked.connect(
		func() -> void:
			_checked[character_id] = not _checked[character_id]
			check.checked = _checked[character_id],
	)
	row.add_child(check)
	var color: Color = Color.BLACK if int(entry.get("channel", -1)) >= 0 else UiColors.TEXT_DISABLED
	for column: Array in [
		["Name", NAME_AT, str(entry["name"]), int(NAME_WIDTH)],
		["Group", GROUP_AT, str(entry["group"]), 0],
	]:
		var text := UiText.new()
		text.name = column[0]
		text.font = Assets.ui_font(FONT_SIZE)
		text.font_size = FONT_SIZE
		text.color = color
		text.text = column[2]
		text.max_width = column[3]
		text.position = column[1]
		row.add_child(text)
	return row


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
