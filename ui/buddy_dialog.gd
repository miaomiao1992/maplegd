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
## Edits take ASCII only; Esc or Cancel closes. Its scene (res://ui/<client>/BuddyDialog.tscn, made by
## [method build_extras]) holds one container per kind (frame, prompt, text boxes, edits, combo, check box, label and
## buttons); [member kind] picks the one shown.
class_name BuddyDialog
extends Control

## OK: the edits' texts (ADD: the name; MEMO: the memo; BLACKLIST: the name and the nickname as its memo) and the
## combo's group.
signal confirmed(first: String, second: String)

enum Kind {
	ADD,
	MEMO,
	BLACKLIST,
}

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
const COMBO_SIZE := Vector2(229, 17)
const MEMO_MAX: int = 200
const NAME_MAX: int = 12
const SCENE_NAME: String = "BuddyDialog"
const KIND_NODES: Dictionary[Kind, String] = { Kind.ADD: "Add", Kind.MEMO: "Memo", Kind.BLACKLIST: "Blacklist" }
const HEIGHTS: Dictionary[Kind, float] = { Kind.ADD: 181.0, Kind.MEMO: 141.0, Kind.BLACKLIST: 161.0 }

var kind: Kind = Kind.ADD
## The groups the ADD combo offers ("Default Group" first) and the name MEMO shows.
var groups: Array = []
var shown_name: String = ""
var _group: String = ServerBuddies.DEFAULT_GROUP


static func open(dialog_kind: Kind, group_names: Array = [], name_text: String = "") -> BuddyDialog:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	var dialog: BuddyDialog
	if ResourceLoader.exists(path):
		dialog = load(path).instantiate() as BuddyDialog
	else:
		dialog = BuddyDialog.new()
		dialog.build_extras()
	dialog.kind = dialog_kind
	dialog.groups = group_names
	dialog.shown_name = name_text
	return dialog


## Adds the dialog's nodes (saved with its scene): a container per kind.
func build_extras() -> void:
	for each_kind: Kind in KIND_NODES:
		add_child(_build_kind(each_kind))


static func _build_kind(each_kind: Kind) -> Control:
	var holder := Control.new()
	holder.name = KIND_NODES[each_kind]
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var height: float = HEIGHTS[each_kind]
	holder.size = Vector2(WIDTH, height)
	_add_frame(holder, Assets.ui_layout("PopupWindow"), "Notice4" if each_kind == Kind.ADD else "Notice5", height)
	var prompt: String = MEMO_PROMPT if each_kind == Kind.MEMO else ADD_PROMPT
	var prompt_at := Vector2(22, 19 if each_kind == Kind.MEMO else 22)
	var lines: PackedStringArray = prompt.split("\r\n")
	for index: int in lines.size():
		_add_label(holder, "Prompt%d" % index, lines[index], prompt_at + Vector2(0, index * LINE_PITCH), Color.WHITE)
	var button_y: float = 151.0
	match each_kind:
		Kind.ADD:
			var combo := UiComboBox.new([], COMBO_SIZE)
			combo.name = "Combo"
			combo.position = Vector2(18, 57)
			holder.add_child(combo)
			_add_edit(holder, "First", Vector2(17, 78), NAME_HINT, NAME_MAX)
			var check := UiCheckBox.new()
			check.name = "AccountFriend"
			check.position = Vector2(17, 118)
			check.checked = false
			check.disabled = true
			holder.add_child(check)
			_add_label(holder, "AccountFriendLabel", ACCOUNT_FRIEND, Vector2(36, 118), ACCOUNT_FRIEND_COLOR)
		Kind.MEMO:
			var nickname: LineEdit = _add_edit(holder, "Nickname", Vector2(17, 44), "", NAME_MAX)
			nickname.editable = false
			_add_edit(holder, "First", Vector2(17, 66), MEMO_HINT, MEMO_MAX)
			button_y = 110.0
		Kind.BLACKLIST:
			_add_edit(holder, "First", Vector2(17, 64), NAME_HINT, NAME_MAX)
			_add_edit(holder, "Second", Vector2(17, 86), NICKNAME_HINT, NAME_MAX)
			button_y = 130.0
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	for entry: Array in [["BtOK2", 160.0], ["BtCancel2", 210.0]]:
		var button: TextureButton = UiSceneBuilder.make_state_button(basic, entry[0])
		button.name = entry[0]
		button.position = Vector2(entry[1], button_y)
		holder.add_child(button)
	return holder


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not has_node(KIND_NODES[kind]):
		return
	size = Vector2(WIDTH, HEIGHTS[kind])
	# Only the kind shown stays (the others' edits must not take focus).
	for each_kind: Kind in KIND_NODES:
		if each_kind != kind:
			get_node(KIND_NODES[each_kind]).queue_free()
	var holder: Control = get_node(KIND_NODES[kind])
	var first: LineEdit = holder.get_node(^"First")
	var second: LineEdit = holder.get_node_or_null(^"Second")
	for edit: Node in holder.get_children():
		if edit is LineEdit:
			LoginArt.ascii_only(edit)
			# Saved a few px taller (its minimum outside the tree), so sized again here.
			(edit as LineEdit).size = EDIT_SIZE
	var account_friend: UiCheckBox = holder.get_node_or_null(^"AccountFriend")
	if account_friend != null:
		# Not saved with the scene: the box stays off (character buddies only).
		account_friend.disabled = true
	match kind:
		Kind.ADD:
			var names: Array[String] = [ServerBuddies.DEFAULT_GROUP]
			for group: Variant in groups:
				if str(group) != ServerBuddies.DEFAULT_GROUP:
					names.append(str(group))
			var combo: UiComboBox = holder.get_node(^"Combo")
			combo.options = names
			combo.selected = maxi(names.find(_group), 0)
			combo.chosen.connect(
				func(index: int) -> void:
					_group = names[index],
			)
		Kind.MEMO:
			(holder.get_node(^"Nickname") as LineEdit).text = shown_name
	if kind != Kind.MEMO and not shown_name.is_empty():
		first.text = shown_name
		first.caret_column = shown_name.length()
	first.grab_focus.call_deferred()
	for entry: Array in [["BtOK2", true], ["BtCancel2", false]]:
		var button: TextureButton = holder.get_node(str(entry[0]))
		Hud.add_button_sounds(button)
		if entry[1]:
			button.pressed.connect(
				func() -> void:
					_confirm(first, second),
			)
		else:
			button.pressed.connect(queue_free)
	first.text_submitted.connect(
		func(_text: String) -> void:
			_confirm(first, second),
	)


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
static func _add_frame(holder: Control, popup: UiLayoutData, frame: String, height: float) -> void:
	if popup == null:
		return
	var top: TextureRect = UiSceneBuilder.make_canvas(popup, frame + "/t")
	top.name = "Top"
	holder.add_child(top)
	var bottom: TextureRect = UiSceneBuilder.make_canvas(popup, frame + "/s")
	bottom.name = "Bottom"
	var center: TextureRect = UiSceneBuilder.make_canvas(popup, frame + "/c")
	center.name = "Center"
	center.position = Vector2(0, top.size.y)
	center.size = Vector2(WIDTH, height - top.size.y - bottom.size.y)
	holder.add_child(center)
	bottom.position = Vector2(0, height - bottom.size.y)
	holder.add_child(bottom)


static func _add_label(holder: Control, label_name: String, text: String, at: Vector2, color: Color) -> void:
	var label := UiText.new()
	label.name = label_name
	label.font = Assets.ui_font(FONT_SIZE)
	label.font_size = FONT_SIZE
	label.color = color
	label.text = text
	label.position = at
	holder.add_child(label)


## An edit over UserList's "textBox" at [param at] with a gray [param hint] while empty.
static func _add_edit(holder: Control, edit_name: String, at: Vector2, hint: String, max_length: int) -> LineEdit:
	var layout: UiLayoutData = Assets.ui_layout("UserList")
	var box: TextureRect = UiSceneBuilder.make_canvas(layout, "textBox") if layout != null else TextureRect.new()
	box.name = edit_name + "Box"
	box.position = at
	holder.add_child(box)
	var edit := LineEdit.new()
	edit.name = edit_name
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
	# Outside the tree the overrides reach the minimum size only after this (else the size clamps to 31 px).
	edit.notification(Control.NOTIFICATION_THEME_CHANGED)
	edit.position = at
	edit.custom_minimum_size = Vector2.ZERO
	edit.size = EDIT_SIZE
	holder.add_child(edit)
	return edit
