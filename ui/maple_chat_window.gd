## The MapleChat window (social.md "MapleChat" 5c-6; UI/MapleChat.img, window 27) in its three modes: normal
## ("MapleChat", 342 × 291, name tags), max ("MapleChat_Max", 342 × 387, the tags under the members' avatars; the mode
## it opens in) and min ("MapleChat_Min", 186 × 24, a new-chat lamp at (115, 7)). Min steps max → normal → min, max
## steps min → normal → max; switching keeps the top-left corner. Tags: 3 per page from "userinfo_lt", 89 + 2 apart,
## you first ("NameTag/0"), the others in slot order ("NameTag/1-3" by position), then "empty"; prev / next page
## between the two pages. The log keeps the room's lines (wrapped ones start with 4 spaces), 14 px apart, colored by
## the sender's position. Enter sends (no local echo); Enter on an empty input or Esc there gives focus back to the
## window. Close (and Esc, assumed) asks before leaving. Dragged by its top 20 px (assumed).
class_name MapleChatWindow
extends Control

signal send_requested(text: String)
signal invite_requested
signal leave_requested

enum Mode { NORMAL, MIN, MAX }

const UI_NAME: String = "MapleChat"
const ROOTS: Dictionary[Mode, String] = {Mode.NORMAL: "MapleChat/", Mode.MIN: "MapleChat_Min/",
	Mode.MAX: "MapleChat_Max/"}
const TAG: String = "NameTag/"
const TAGS_PER_PAGE: int = 3
const PAGES: int = 2
const NAME_WIDTH: float = 84.0
const FONT_SIZE: int = 12
const LINE_PITCH: float = 14.0
const WRAP_PREFIX: String = "    "
const INPUT_LIMIT: int = 70
const DRAG_HEIGHT: float = 20.0
## Line colors by the sender's display position (fTypes 247 / 249 / 251 / 253), system lines black.
const POSITION_COLORS: Array[Color] = [Color8(0x21, 0x37, 0x54), Color8(0x00, 0x66, 0x99), Color8(0xCC, 0x00, 0x66),
	Color8(0x33, 0x66, 0x00), Color8(0x00, 0x66, 0x99), Color8(0xCC, 0x00, 0x66)]
const SYSTEM_COLOR := Color.BLACK

var mode: Mode = Mode.MAX
## Your character id (always display position 0).
var own_id: int = 0
## The six slots from the server: {"slot", "character_id", "name", "look"}.
var members: Array = []
var _page: int = 0
## Every line of the room: [text, color].
var _lines: Array[Array] = []
## The wrapped rows: [text, color].
var _rows: Array[Array] = []
var _first_row: int = 0
var _new_chat: bool = false
var _grab: Variant = null
var _layout: UiLayoutData
var _content: Control
var _input: LineEdit
var _scroll: UiScrollBar
var _log: Control


static func create() -> MapleChatWindow:
	return MapleChatWindow.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	_input = LineEdit.new()
	_input.name = "Input"
	_input.max_length = INPUT_LIMIT
	_input.keep_editing_on_text_submit = true
	_input.context_menu_enabled = false
	_input.add_theme_font_override(&"font", Assets.ui_font(FONT_SIZE))
	_input.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_input.add_theme_color_override(&"font_color", Color.BLACK)
	_input.add_theme_color_override(&"caret_color", Color.BLACK)
	for style_name: StringName in [&"normal", &"focus", &"read_only"]:
		var style := StyleBoxEmpty.new()
		style.content_margin_left = 0.0
		_input.add_theme_stylebox_override(style_name, style)
	_input.text_submitted.connect(_on_submitted)
	_input.gui_input.connect(_on_input_key)
	LoginArt.ascii_only(_input)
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
	_lines.append([text, color])
	if mode == Mode.MIN:
		_new_chat = true
		_build()
		return
	var at_end: bool = _first_row >= _rows.size() - _get_visible_rows()
	_wrap_line(text, color)
	if at_end:
		_first_row = maxi(_rows.size() - _get_visible_rows(), 0)
	_refresh_log()


func _get_root() -> String:
	return ROOTS[mode]


func _build() -> void:
	if _layout == null:
		return
	if _input.get_parent() != null:
		_input.get_parent().remove_child(_input)
	if _content != null:
		_content.queue_free()
	_log = null
	_scroll = null
	_content = Control.new()
	_content.name = "Content"
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	var root: String = _get_root()
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout, root + "backgrnd")
	_content.add_child(background)
	size = background.size
	_content.size = size
	if mode == Mode.MIN:
		var lamp: TextureRect = _place_canvas(root + ("layer:newchat_enabled" if _new_chat else "layer:newchat_disabled"))
		_content.add_child(lamp)
	else:
		_content.add_child(_place_canvas(root + "layer:textbox"))
		var input_lt := Vector2(_layout.get_vector(root + "edit:chatinput/lt"))
		var input_rb := Vector2(_layout.get_vector(root + "edit:chatinput/rb"))
		_input.position = input_lt
		_input.custom_minimum_size = Vector2.ZERO
		_content.add_child(_input)
		_input.size = input_rb - input_lt
		var log_lt := Vector2(_layout.get_vector(root + "vector:chatlog_lt"))
		var log_rb := Vector2(_layout.get_vector(root + "vector:chatlog_rb"))
		_log = Control.new()
		_log.name = "Log"
		_log.position = log_lt
		_log.size = log_rb - log_lt
		_log.clip_contents = true
		_log.mouse_filter = Control.MOUSE_FILTER_PASS
		_log.draw.connect(_draw_log.bind(_log))
		_log.gui_input.connect(_on_log_input)
		_content.add_child(_log)
		_scroll = UiScrollBar.new()
		_scroll.pieces = str(_layout.get_value(root + "scroll:chatScroll/path", "UI/Basic.img/VScr4")).get_file()
		_scroll.position = Vector2(_layout.get_vector(root + "scroll:chatScroll/lt"))
		_scroll.size = Vector2(15, int(_layout.get_value(root + "scroll:chatScroll/length", 203)))
		_scroll.scrolled.connect(func(first: int) -> void:
			_first_row = first
			_log.queue_redraw())
		_content.add_child(_scroll)
		_rewrap()
		_first_row = maxi(_rows.size() - _get_visible_rows(), 0)
		_refresh_log()
	var buttons: Array[String] = ["min", "max", "close"]
	if mode != Mode.MIN:
		buttons.append_array(["prev", "next", "invite", "claim", "enter"])
	for button_name: String in buttons:
		var button: TextureButton = UiSceneBuilder.make_button(_layout, root + "button:" + button_name)
		button.name = button_name
		Hud.add_button_sounds(button)
		button.pressed.connect(_on_button.bind(button_name))
		_content.add_child(button)
	(_content.get_node("min") as TextureButton).disabled = mode == Mode.MIN
	(_content.get_node("max") as TextureButton).disabled = mode == Mode.MAX
	_build_tags()


## A canvas at −its origin.
func _place_canvas(path: String) -> TextureRect:
	var rect: TextureRect = UiSceneBuilder.make_canvas(_layout, path)
	var canvas: SpriteData = _layout.get_canvas(path)
	if canvas != null:
		rect.position = -Vector2(canvas.origin)
	return rect


func _build_tags() -> void:
	if _content == null or mode == Mode.MIN:
		return
	var old: Node = _content.get_node_or_null(^"Tags")
	if old != null:
		old.queue_free()
	var tags := Control.new()
	tags.name = "Tags"
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(tags)
	_content.move_child(tags, 1)
	var root: String = _get_root()
	var top_left := Vector2(_layout.get_vector(root + "vector:userinfo_lt"))
	var step: float = float(_layout.get_value(root + "userInfo_entityWidth", 89)) \
			+ float(_layout.get_value(root + "userInfo_margin", 2))
	var tag_y: float = float(_layout.get_value(root + "userInfo_nameTagY", 0))
	var avatar_offset := Vector2(_layout.get_vector(root + "vector:avatar_offset"))
	var shown: Array = get_display_members()
	var font: Font = Assets.ui_font(FONT_SIZE)
	for column: int in TAGS_PER_PAGE:
		var position_index: int = _page * TAGS_PER_PAGE + column
		var entity_at: Vector2 = top_left + Vector2(step * column, 0)
		var record: Dictionary = shown[position_index] if position_index < shown.size() else {}
		var art: String = "empty"
		if not record.is_empty():
			art = "0" if position_index == 0 else str((position_index - 1) % 3 + 1)
		var tag: TextureRect = UiSceneBuilder.make_canvas(_layout, TAG + art)
		tag.position = entity_at + Vector2(0, tag_y)
		tags.add_child(tag)
		if record.is_empty():
			continue
		if mode == Mode.MAX:
			var avatar := Avatar.new()
			avatar.position = entity_at + avatar_offset
			tags.add_child(avatar)
			avatar.wear(record.get("look", []))
			avatar.show_action(avatar.stand_action, false)
		if font != null:
			var label := UiText.new()
			label.font = font
			label.font_size = FONT_SIZE
			label.color = Color.WHITE
			label.text = _cut(str(record.get("name", "")), font)
			var width: float = font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
			label.position = (tag.position + Vector2((tag.size.x - width) / 2.0, 2)).floor()
			tags.add_child(label)
	var prev: TextureButton = _content.get_node_or_null(^"prev")
	var next: TextureButton = _content.get_node_or_null(^"next")
	if prev != null:
		prev.disabled = _page == 0
		next.disabled = _page == PAGES - 1


func _cut(text: String, font: Font) -> String:
	var shown: String = text
	while shown.length() > 1 and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > NAME_WIDTH:
		shown = shown.left(-1)
	return shown


func _get_visible_rows() -> int:
	if _log == null:
		return 1
	return maxi(int(_log.size.y / LINE_PITCH), 1)


func _rewrap() -> void:
	_rows.clear()
	for line: Array in _lines:
		_wrap_line(str(line[0]), line[1])


## Splits [param text] into rows that fit the log; wrapped rows start with 4 spaces.
func _wrap_line(text: String, color: Color) -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null or _log == null:
		_rows.append([text, color])
		return
	var rest: String = text
	while true:
		var fitting: int = rest.length()
		var pen: float = 0.0
		for index: int in rest.length():
			pen += font.get_char_size(rest.unicode_at(index), FONT_SIZE).x
			if pen > _log.size.x and index > 0:
				fitting = index
				break
		_rows.append([rest.left(fitting), color])
		if fitting >= rest.length():
			return
		rest = WRAP_PREFIX + rest.substr(fitting)


func _refresh_log() -> void:
	if _scroll == null:
		return
	_scroll.set_range(_rows.size(), _get_visible_rows(), _first_row)
	_first_row = _scroll.first
	_log.queue_redraw()


func _draw_log(canvas: Control) -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null or canvas != _log:
		return
	var ascent: float = font.get_ascent(FONT_SIZE)
	for row: int in mini(_get_visible_rows(), _rows.size() - _first_row):
		var entry: Array = _rows[_first_row + row]
		canvas.draw_string(font, Vector2(0, LINE_PITCH * row + ascent), str(entry[0]), HORIZONTAL_ALIGNMENT_LEFT, -1,
				FONT_SIZE, entry[1])


func _on_log_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_first_row += -1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		_refresh_log()
		_log.accept_event()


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
			# The Report window isn't built yet (Phase 6).
			pass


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
