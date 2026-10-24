## The user list's small dialogs (ui-windows.md 52), modal, on UI/PopupWindow.img frames ("t", "c" tiled, "s"):
## - ADD (Notice4, 266 × 181): "Enter the name of the character you want\r\nto add." (SP 4680) in white from (22, 22);
##   the group combo at (18, 57), 229 × 20 (Basic "ComboBox2" with "BtComboBox"; "Default Group" first); UserList's
##   "textBox" and the name edit at (17, 78), 230 × 19, hint "Please enter a character name." (SP 4685); the
##   "Account Friend" box at (17, 118) with its label (SP 4681, #CC3366) at (36, 118): unchecked and disabled, as
##   the clone has character buddies only (the user's choice); OK (160, 151), Cancel (210, 151).
## - MEMO (Notice5, 266 × 141): "Enter a nickname and memo." (SP 4682) at (22, 19); the nickname at (17, 44), disabled
##   and showing the name; the memo at (17, 66), hint "Please enter a memo." (SP 4684), at most 200; OK (160, 110),
##   Cancel (210, 110).
## - BLACKLIST (Notice5, 266 × 161, assumed: the add prompt over the name at (17, 64), hint SP 4685, and the nickname
##   at (17, 86), hint "Please enter a nickname." (SP 4683); OK / Cancel 20 px lower than MEMO's).
## Edits take ASCII only; Esc or Cancel closes.
class_name BuddyDialog
extends Control

## OK: the edits' texts (ADD: the name; MEMO: the memo; BLACKLIST: the name and the nickname as its memo) and the
## combo's group.
signal confirmed(first: String, second: String)

enum Kind { ADD, MEMO, BLACKLIST }

const ADD_PROMPT: String = "Enter the name of the character you want\r\nto add."
const MEMO_PROMPT: String = "Enter a nickname and memo."
const NAME_HINT: String = "Please enter a character name."
const MEMO_HINT: String = "Please enter a memo."
const NICKNAME_HINT: String = "Please enter a nickname."
const ACCOUNT_FRIEND: String = "Account Friend"
const ACCOUNT_FRIEND_COLOR := Color8(0xCC, 0x33, 0x66)
const HINT_COLOR := Color8(0xA5, 0xA5, 0xA5)
const WIDTH: float = 266.0
const FONT_SIZE: int = 12
const LINE_PITCH: float = 15.0
const EDIT_SIZE := Vector2(230, 19)
const COMBO_SIZE := Vector2(229, 20)
const MEMO_MAX: int = 200
const NAME_MAX: int = 12

var kind: Kind = Kind.ADD
## The groups the ADD combo offers ("Default Group" first) and the name MEMO shows.
var groups: Array = []
var shown_name: String = ""
var _group: String = ServerBuddies.DEFAULT_GROUP
var _combo_list: Control


static func open(dialog_kind: Kind, group_names: Array = [], name_text: String = "") -> BuddyDialog:
	var dialog := BuddyDialog.new()
	dialog.kind = dialog_kind
	dialog.groups = group_names
	dialog.shown_name = name_text
	return dialog


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var popup: UiLayoutData = Assets.ui_layout("PopupWindow")
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	var frame: String = "Notice4" if kind == Kind.ADD else "Notice5"
	var height: float = {Kind.ADD: 181.0, Kind.MEMO: 141.0, Kind.BLACKLIST: 161.0}[kind]
	size = Vector2(WIDTH, height)
	_add_frame(popup, frame, height)
	var prompt: String = MEMO_PROMPT if kind == Kind.MEMO else ADD_PROMPT
	var prompt_at := Vector2(22, 19 if kind == Kind.MEMO else 22)
	var lines: PackedStringArray = prompt.split("\r\n")
	for index: int in lines.size():
		_add_label(lines[index], prompt_at + Vector2(0, index * LINE_PITCH), Color.WHITE)
	var first: LineEdit
	var second: LineEdit
	var button_y: float = 151.0
	match kind:
		Kind.ADD:
			_add_combo(basic)
			first = _add_edit(Vector2(17, 78), NAME_HINT, NAME_MAX)
			var check := UiCheckBox.new()
			check.position = Vector2(17, 118)
			check.checked = false
			check.disabled = true
			add_child(check)
			_add_label(ACCOUNT_FRIEND, Vector2(36, 118), ACCOUNT_FRIEND_COLOR)
		Kind.MEMO:
			var nickname: LineEdit = _add_edit(Vector2(17, 44), "", NAME_MAX)
			nickname.text = shown_name
			nickname.editable = false
			first = _add_edit(Vector2(17, 66), MEMO_HINT, MEMO_MAX)
			button_y = 110.0
		Kind.BLACKLIST:
			first = _add_edit(Vector2(17, 64), NAME_HINT, NAME_MAX)
			second = _add_edit(Vector2(17, 86), NICKNAME_HINT, NAME_MAX)
			button_y = 130.0
	if kind != Kind.MEMO and not shown_name.is_empty():
		first.text = shown_name
		first.caret_column = shown_name.length()
	first.grab_focus.call_deferred()
	for entry: Array in [["BtOK2", 160.0, true], ["BtCancel2", 210.0, false]]:
		var button: TextureButton = UiSceneBuilder.make_state_button(basic, entry[0])
		button.position = Vector2(entry[1], button_y)
		Hud.add_button_sounds(button)
		add_child(button)
		if entry[2]:
			button.pressed.connect(func() -> void: _confirm(first, second))
		else:
			button.pressed.connect(queue_free)
	first.text_submitted.connect(func(_text: String) -> void: _confirm(first, second))


func _confirm(first: LineEdit, second: LineEdit) -> void:
	var text: String = first.text.strip_edges()
	if text.is_empty() and kind != Kind.MEMO:
		return
	match kind:
		Kind.ADD:
			confirmed.emit(text, _group)
		Kind.MEMO:
			confirmed.emit(text, "")
		Kind.BLACKLIST:
			confirmed.emit(text, second.text.strip_edges())
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()


## The frame: "t", then "c" tiled down to "s" at the bottom.
func _add_frame(popup: UiLayoutData, frame: String, height: float) -> void:
	if popup == null:
		return
	var top: TextureRect = UiSceneBuilder.make_canvas(popup, frame + "/t")
	add_child(top)
	var bottom: TextureRect = UiSceneBuilder.make_canvas(popup, frame + "/s")
	var center: TextureRect = UiSceneBuilder.make_canvas(popup, frame + "/c")
	center.position = Vector2(0, top.size.y)
	center.size = Vector2(WIDTH, height - top.size.y - bottom.size.y)
	add_child(center)
	bottom.position = Vector2(0, height - bottom.size.y)
	add_child(bottom)


func _add_label(text: String, at: Vector2, color: Color) -> void:
	var label := UiText.new()
	label.font = Assets.ui_font(FONT_SIZE)
	label.font_size = FONT_SIZE
	label.color = color
	label.text = text
	label.position = at
	add_child(label)


## An edit over UserList's "textBox" at [param at] with a gray [param hint] while empty.
func _add_edit(at: Vector2, hint: String, max_length: int) -> LineEdit:
	var layout: UiLayoutData = Assets.ui_layout("UserList")
	var box: TextureRect = UiSceneBuilder.make_canvas(layout, "textBox") if layout != null else TextureRect.new()
	box.position = at
	add_child(box)
	var edit := LineEdit.new()
	edit.max_length = max_length
	edit.placeholder_text = hint
	edit.add_theme_font_override(&"font", Assets.ui_font(FONT_SIZE))
	edit.add_theme_font_size_override(&"font_size", FONT_SIZE)
	edit.add_theme_color_override(&"font_color", Color.BLACK)
	edit.add_theme_color_override(&"font_placeholder_color", HINT_COLOR)
	edit.add_theme_color_override(&"caret_color", Color.BLACK)
	edit.add_theme_color_override(&"font_uneditable_color", Color.BLACK)
	for style_name: StringName in [&"normal", &"focus", &"read_only"]:
		var style := StyleBoxEmpty.new()
		style.content_margin_left = 4.0
		edit.add_theme_stylebox_override(style_name, style)
	add_child(edit)
	edit.position = at
	edit.custom_minimum_size = Vector2.ZERO
	edit.size = EDIT_SIZE
	LoginArt.ascii_only(edit)
	return edit


## The group combo: "ComboBox2" pieces (left, middle stretched, right with the arrow) showing the group; a click
## drops the group list below it.
func _add_combo(basic: UiLayoutData) -> void:
	var combo := Control.new()
	combo.position = Vector2(18, 57)
	combo.size = COMBO_SIZE
	add_child(combo)
	if basic != null:
		var left: TextureRect = UiSceneBuilder.make_canvas(basic, "ComboBox2/normal/0")
		var right: TextureRect = UiSceneBuilder.make_canvas(basic, "ComboBox2/normal/2")
		var middle: TextureRect = UiSceneBuilder.make_canvas(basic, "ComboBox2/normal/1")
		middle.position = Vector2(left.size.x, 0)
		middle.size = Vector2(COMBO_SIZE.x - left.size.x - right.size.x, COMBO_SIZE.y)
		right.position = Vector2(COMBO_SIZE.x - right.size.x, 0)
		for piece: TextureRect in [left, middle, right]:
			combo.add_child(piece)
	var label := UiText.new()
	label.font = Assets.ui_font(FONT_SIZE)
	label.font_size = FONT_SIZE
	label.color = Color.BLACK
	label.position = Vector2(6, 3)
	label.text = _group
	combo.add_child(label)
	combo.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			_toggle_combo_list(combo, label))


func _toggle_combo_list(combo: Control, label: UiText) -> void:
	if is_instance_valid(_combo_list):
		_combo_list.queue_free()
		return
	var names: Array = [ServerBuddies.DEFAULT_GROUP]
	for group: Variant in groups:
		if str(group) != ServerBuddies.DEFAULT_GROUP:
			names.append(str(group))
	_combo_list = Control.new()
	_combo_list.position = combo.position + Vector2(0, COMBO_SIZE.y)
	_combo_list.size = Vector2(COMBO_SIZE.x, names.size() * 18.0)
	add_child(_combo_list)
	_combo_list.draw.connect(func() -> void:
		_combo_list.draw_rect(Rect2(Vector2.ZERO, _combo_list.size), Color8(0xA5, 0xA1, 0x98)))
	for index: int in names.size():
		var row := UiText.new()
		row.font = Assets.ui_font(FONT_SIZE)
		row.font_size = FONT_SIZE
		row.color = Color.WHITE
		row.text = names[index]
		row.position = Vector2(6, 2 + index * 18)
		row.size = Vector2(COMBO_SIZE.x, 18)
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		var picked: String = names[index]
		row.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
				_group = picked
				label.text = picked
				_combo_list.queue_free())
		_combo_list.add_child(row)
