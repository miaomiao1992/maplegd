## The MapleChat window (social.md "MapleChat" 5c-6; UI/MapleChat.img, window 27) in its three modes: normal
## ("MapleChat", 342 × 291, name tags), max ("MapleChat_Max", 342 × 387, the tags under the members' avatars; the mode
## it opens in) and min ("MapleChat_Min", 186 × 24, a new-chat lamp at (115, 7)). Min steps max → normal → min, max
## steps min → normal → max; switching keeps the top-left corner. Tags: 3 per page from "userinfo_lt", 89 + 2 apart,
## you first ("NameTag/0"), the others in slot order ("NameTag/1-3" by position), then "empty"; prev / next page
## between the two pages. The [RoomChatLog] keeps the room's lines (wrapped ones start with 4 spaces), 14 px apart,
## colored by the sender's position. Enter sends (no local echo); Enter on an empty input or Esc there gives focus back to the
## window. Close (and Esc, assumed) asks before leaving. Dragged by its top 20 px (assumed). Its scene
## (res://ui/<client>/MapleChatWindow.tscn, made by [method build_extras]) holds one container per mode (the art,
## the lamps, the buttons, the scroll bar and three tag slots, each a tag, an avatar and a name) plus the shared
## edit and log, which move to the shown mode.
class_name MapleChatWindow
extends Control

signal send_requested(text: String)
signal invite_requested
signal leave_requested
## claim (the siren): the Report window on the room's log.
signal report_requested

enum Mode {
	NORMAL,
	MIN,
	MAX,
}

const UI_NAME: String = "MapleChat"
const ROOTS: Dictionary[Mode, String] = {
	Mode.NORMAL: "MapleChat/",
	Mode.MIN: "MapleChat_Min/",
	Mode.MAX: "MapleChat_Max/",
}
const TAG: String = "NameTag/"
const TAGS_PER_PAGE: int = 3
const PAGES: int = 2
const NAME_WIDTH: float = 84.0
const FONT_SIZE: int = 12
const INPUT_LIMIT: int = 70
const DRAG_HEIGHT: float = 20.0
## Line colors by the sender's display position (fTypes 247 / 249 / 251 / 253), system lines black.
const POSITION_COLORS: Array[Color] = [
	Color8(0x21, 0x37, 0x54),
	Color8(0x00, 0x66, 0x99),
	Color8(0xCC, 0x00, 0x66),
	Color8(0x33, 0x66, 0x00),
	Color8(0x00, 0x66, 0x99),
	Color8(0xCC, 0x00, 0x66),
]
const SYSTEM_COLOR := Color.BLACK
const SCENE_NAME: String = "MapleChatWindow"
const MODE_NODES: Dictionary[Mode, String] = { Mode.NORMAL: "Normal", Mode.MIN: "Min", Mode.MAX: "Max" }
const MIN_BUTTONS: Array[String] = ["min", "max", "close"]
const ROOM_BUTTONS: Array[String] = ["prev", "next", "invite", "claim", "enter"]
const INPUT: NodePath = ^"Input"
const LOG: NodePath = ^"Log"

var mode: Mode = Mode.MAX
## Your character id (always display position 0).
var own_id: int = 0
## The six slots from the server: {"slot", "character_id", "name", "look"}.
var members: Array = []
var _page: int = 0
var _new_chat: bool = false
var _grab: Variant = null
var _layout: UiLayoutData
var _input: LineEdit
## The room log (kept across mode switches, like the input).
var _log: RoomChatLog
## The scroll bars already given to the log.
var _attached: Array[UiScrollBar] = []


static func create() -> MapleChatWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as MapleChatWindow
	var window := MapleChatWindow.new()
	window.build_extras()
	return window


## Adds the window's nodes (saved with its scene): a container per mode and the shared edit and log.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	for each_mode: Mode in [Mode.NORMAL, Mode.MIN, Mode.MAX]:
		add_child(_build_mode(layout, each_mode))
	var input: LineEdit = RoomChatLog.make_plain_input(INPUT_LIMIT)
	input.name = String(INPUT)
	input.custom_minimum_size = Vector2.ZERO
	add_child(input)
	var chat_log := RoomChatLog.new()
	chat_log.name = String(LOG)
	add_child(chat_log)


## [param each_mode]'s container: the background, the lamps (min) or the text box, the scroll bar and the tags
## (others), and the buttons.
static func _build_mode(layout: UiLayoutData, each_mode: Mode) -> Control:
	var root: String = ROOTS[each_mode]
	var holder := Control.new()
	holder.name = MODE_NODES[each_mode]
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, root + "backgrnd")
	background.name = "Background"
	holder.add_child(background)
	holder.size = background.size
	if each_mode == Mode.MIN:
		for lamp_name: String in ["newchat_disabled", "newchat_enabled"]:
			var lamp: TextureRect = _place_canvas(layout, root + "layer:" + lamp_name)
			lamp.name = lamp_name
			holder.add_child(lamp)
	else:
		var tags := Control.new()
		tags.name = "Tags"
		tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(tags)
		var top_left := Vector2(layout.get_vector(root + "vector:userinfo_lt"))
		var step: float = float(layout.get_value(root + "userInfo_entityWidth", 89)) + float(
			layout.get_value(root + "userInfo_margin", 2)
		)
		var tag_y: float = float(layout.get_value(root + "userInfo_nameTagY", 0))
		var avatar_offset := Vector2(layout.get_vector(root + "vector:avatar_offset"))
		for column: int in TAGS_PER_PAGE:
			var entity_at: Vector2 = top_left + Vector2(step * column, 0)
			var tag: TextureRect = UiSceneBuilder.make_canvas(layout, TAG + "empty")
			tag.name = "Tag%d" % column
			tag.position = entity_at + Vector2(0, tag_y)
			tags.add_child(tag)
			if each_mode == Mode.MAX:
				var avatar := Avatar.new()
				avatar.name = "Avatar%d" % column
				avatar.position = entity_at + avatar_offset
				tags.add_child(avatar)
			var label := UiText.new()
			label.name = "Name%d" % column
			label.font = Assets.ui_font(FONT_SIZE)
			label.font_size = FONT_SIZE
			label.color = Color.WHITE
			label.position = tag.position + Vector2(0, 2)
			tags.add_child(label)
		var textbox: TextureRect = _place_canvas(layout, root + "layer:textbox")
		textbox.name = "Textbox"
		holder.add_child(textbox)
		var scroll := UiScrollBar.new()
		scroll.name = "Scroll"
		scroll.pieces = str(layout.get_value(root + "scroll:chatScroll/path", "UI/Basic.img/VScr4")).get_file()
		scroll.position = Vector2(layout.get_vector(root + "scroll:chatScroll/lt"))
		scroll.size = Vector2(15, int(layout.get_value(root + "scroll:chatScroll/length", 203)))
		holder.add_child(scroll)
	var buttons: Array[String] = MIN_BUTTONS.duplicate()
	if each_mode != Mode.MIN:
		buttons.append_array(ROOM_BUTTONS)
	for button_name: String in buttons:
		var button: TextureButton = UiSceneBuilder.make_button(layout, root + "button:" + button_name)
		button.name = button_name
		holder.add_child(button)
	return holder


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null or not has_node(LOG):
		return
	_input = get_node(INPUT)
	LoginArt.ascii_only(_input)
	_input.text_submitted.connect(_on_submitted)
	_input.gui_input.connect(_on_input_key)
	_log = get_node(LOG)
	for each_mode: Mode in MODE_NODES:
		var holder: Control = get_node(MODE_NODES[each_mode])
		var buttons: Array[String] = MIN_BUTTONS.duplicate()
		if each_mode != Mode.MIN:
			buttons.append_array(ROOM_BUTTONS)
		for button_name: String in buttons:
			var button: TextureButton = holder.get_node(button_name)
			Hud.add_button_sounds(button)
			button.pressed.connect(_on_button.bind(button_name))
	_build()


## Switches to [param new_mode], keeping the top-left corner.
func set_mode(new_mode: Mode) -> void:
	if new_mode == mode:
		return
	mode = new_mode
	if mode != Mode.MIN:
		_new_chat = false
	_build()


## The min button: max → normal → min.
func step_down() -> void:
	match mode:
		Mode.MAX:
			set_mode(Mode.NORMAL)
		Mode.NORMAL:
			set_mode(Mode.MIN)


## The max button: min → normal → max.
func step_up() -> void:
	match mode:
		Mode.MIN:
			set_mode(Mode.NORMAL)
		Mode.NORMAL:
			set_mode(Mode.MAX)


## The MapleChat key or /mchat in a room: normal → max, min → normal (max stays).
func toggle_from_key() -> void:
	set_mode(Mode.MAX if mode != Mode.MIN else Mode.NORMAL)


## The room's new member list.
func set_members(records: Array) -> void:
	members = records
	if is_inside_tree():
		_build_tags()


## Members in display order: you first, then the others in slot order (each a record).
func get_display_members() -> Array:
	var shown: Array = []
	for record: Variant in members:
		if int((record as Dictionary).get("character_id", 0)) == own_id:
			shown.append(record)
	for record: Variant in members:
		var member_id: int = int((record as Dictionary).get("character_id", 0))
		if member_id != 0 and member_id != own_id:
			shown.append(record)
	return shown


## Adds a member line "name : text" in the sender's color.
func add_member_line(sender: String, text: String) -> void:
	var color: Color = SYSTEM_COLOR
	var shown: Array = get_display_members()
	for index: int in shown.size():
		if str((shown[index] as Dictionary).get("name", "")) == sender:
			color = POSITION_COLORS[index]
	_add_line("%s : %s" % [sender, text], color)


func add_system_line(text: String) -> void:
	_add_line(text, SYSTEM_COLOR)


func focus_input() -> void:
	if _input.is_inside_tree():
		_input.grab_focus()


func _add_line(text: String, color: Color) -> void:
	_log.add_line(text, color)
	if mode == Mode.MIN and not _new_chat:
		_new_chat = true
		_build()


func _get_root() -> String:
	return ROOTS[mode]


func _get_holder() -> Control:
	return get_node(MODE_NODES[mode])


## Shows the current mode's container and moves the edit and the log into place.
func _build() -> void:
	if _layout == null or _log == null:
		return
	for each_mode: Mode in MODE_NODES:
		(get_node(MODE_NODES[each_mode]) as CanvasItem).visible = each_mode == mode
	var holder: Control = _get_holder()
	size = holder.size
	var root: String = _get_root()
	_input.visible = mode != Mode.MIN
	_log.visible = mode != Mode.MIN
	if mode == Mode.MIN:
		(holder.get_node(^"newchat_enabled") as CanvasItem).visible = _new_chat
		(holder.get_node(^"newchat_disabled") as CanvasItem).visible = not _new_chat
		if _input.has_focus():
			_input.release_focus()
	else:
		var input_lt := Vector2(_layout.get_vector(root + "edit:chatinput/lt"))
		_input.position = input_lt
		_input.size = Vector2(_layout.get_vector(root + "edit:chatinput/rb")) - input_lt
		var log_lt := Vector2(_layout.get_vector(root + "vector:chatlog_lt"))
		_log.position = log_lt
		_log.resize_to(Vector2(_layout.get_vector(root + "vector:chatlog_rb")) - log_lt)
		var scroll: UiScrollBar = holder.get_node(^"Scroll")
		if not scroll in _attached:
			_attached.append(scroll)
			_log.attach_scroll(scroll)
		else:
			_log.use_scroll(scroll)
	(holder.get_node(^"min") as TextureButton).disabled = mode == Mode.MIN
	(holder.get_node(^"max") as TextureButton).disabled = mode == Mode.MAX
	_build_tags()


## A canvas at −its origin.
static func _place_canvas(layout: UiLayoutData, path: String) -> TextureRect:
	var rect: TextureRect = UiSceneBuilder.make_canvas(layout, path)
	var canvas: SpriteData = layout.get_canvas(path)
	if canvas != null:
		rect.position = -Vector2(canvas.origin)
	return rect


## Fills the shown page's tags: "0" for you, "1"-"3" by position for the others, "empty" past the members; names
## (cut to 84 px) centered on their tag, avatars in max mode.
func _build_tags() -> void:
	if _log == null or mode == Mode.MIN:
		return
	var tags: Control = _get_holder().get_node(^"Tags")
	var shown: Array = get_display_members()
	for column: int in TAGS_PER_PAGE:
		var position_index: int = _page * TAGS_PER_PAGE + column
		var record: Dictionary = shown[position_index] if position_index < shown.size() else { }
		var art: String = "empty"
		if not record.is_empty():
			art = "0" if position_index == 0 else str((position_index - 1) % 3 + 1)
		var tag: TextureRect = tags.get_node("Tag%d" % column)
		var tag_art: SpriteData = _layout.get_canvas(TAG + art)
		tag.texture = tag_art.texture if tag_art != null else null
		if tag_art != null:
			tag.size = tag_art.texture.get_size()
		var avatar: Avatar = tags.get_node_or_null("Avatar%d" % column)
		if avatar != null:
			avatar.visible = not record.is_empty()
			if avatar.visible:
				avatar.wear(record.get("look", []))
				avatar.show_action(avatar.stand_action, false)
		var label: UiText = tags.get_node("Name%d" % column)
		label.visible = not record.is_empty() and label.font != null
		if label.visible:
			label.text = _cut(str(record.get("name", "")), label.font)
			var width: float = label.font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
			label.position = (tag.position + Vector2((tag.size.x - width) / 2.0, 2)).floor()
	var holder: Control = _get_holder()
	(holder.get_node(^"prev") as TextureButton).disabled = _page == 0
	(holder.get_node(^"next") as TextureButton).disabled = _page == PAGES - 1


func _cut(text: String, font: Font) -> String:
	var shown: String = text
	while shown.length() > 1 and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > NAME_WIDTH:
		shown = shown.left(-1)
	return shown


func _on_button(button_name: String) -> void:
	match button_name:
		"min":
			step_down()
		"max":
			step_up()
		"close":
			leave_requested.emit()
		"prev", "next":
			_page = clampi(_page + (1 if button_name == "next" else -1), 0, PAGES - 1)
			_build_tags()
		"invite":
			invite_requested.emit()
		"enter":
			_on_submitted(_input.text)
		"claim":
			report_requested.emit()


func _on_submitted(text: String) -> void:
	if text.strip_edges().is_empty():
		_input.release_focus()
		return
	send_requested.emit(text)
	_input.clear()


func _on_input_key(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and _input.has_focus():
		_input.release_focus()
		_input.accept_event()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_grab = null
		if click.pressed and click.position.y < DRAG_HEIGHT:
			_grab = click.position
		accept_event()
	var motion := event as InputEventMouseMotion
	if motion != null and _grab != null:
		position = WindowPlacement.drag(self, motion, _grab)
		accept_event()
