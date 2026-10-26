## A room's chat log (MapleChat, trade): colored lines wrapped at the control's width (by character, or by word with
## [member wrap_words]; each wrapped row starts with [member wrap_prefix]), [member line_pitch] px apart, Arial 12. It
## keeps every line for the room; a [UiScrollBar] given to [method attach_scroll] pages it and the wheel steps one row.
## A new line scrolls to the end when the view was at the end. Each visible row is a [UiText] child ("Row<i>"), made to
## match the height.
class_name RoomChatLog
extends Control

const FONT_SIZE: int = 12

var line_pitch: float = 14.0
var wrap_prefix: String = "    "
## Whether a wrapped row breaks after its last space instead of at the last fitting character (CW breaks mid-word;
## the clone keeps words whole by the user's choice).
var wrap_words: bool = true
## Every line: [text, color].
var _lines: Array[Array] = []
## The wrapped rows: [text, color].
var _rows: Array[Array] = []
var _first_row: int = 0
var _scroll: UiScrollBar


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS


## A room's chat edit: Arial 12 black on the art's own box, [param limit] characters, ASCII only.
static func make_input(limit: int) -> LineEdit:
	var input: LineEdit = make_plain_input(limit)
	LoginArt.ascii_only(input)
	return input


## [method make_input]'s edit without the ASCII filter, for a saved scene (its window calls
## [method LoginArt.ascii_only] once loaded, since a connection made before saving isn't kept).
static func make_plain_input(limit: int) -> LineEdit:
	var input := LineEdit.new()
	input.name = "Input"
	input.max_length = limit
	input.keep_editing_on_text_submit = true
	input.context_menu_enabled = false
	input.add_theme_font_override(&"font", Assets.ui_font(FONT_SIZE))
	input.add_theme_font_size_override(&"font_size", FONT_SIZE)
	input.add_theme_color_override(&"font_color", Color.BLACK)
	input.add_theme_color_override(&"caret_color", Color.BLACK)
	for style_name: StringName in [&"normal", &"focus", &"read_only"]:
		var style := StyleBoxEmpty.new()
		style.content_margin_left = 0.0
		input.add_theme_stylebox_override(style_name, style)
	# Outside the tree the overrides don't reach the minimum size yet (it stays the default theme's 31 px), so a size
	# set before saving would be clamped.
	input.notification(Control.NOTIFICATION_THEME_CHANGED)
	return input


## Resizes the log (a window mode change): the lines wrap again and the view goes to the end.
func resize_to(new_size: Vector2) -> void:
	size = new_size
	_rewrap()
	_first_row = maxi(_rows.size() - get_visible_rows(), 0)
	_refresh()


## Uses [param scroll] for paging.
func attach_scroll(scroll: UiScrollBar) -> void:
	_scroll = scroll
	_scroll.scrolled.connect(
		func(first: int) -> void:
			_first_row = first
			_show_rows(),
	)
	_refresh()


## Pages with [param scroll] again, one already given to [method attach_scroll] (a window switching modes).
func use_scroll(scroll: UiScrollBar) -> void:
	_scroll = scroll
	_refresh()


func add_line(text: String, color: Color) -> void:
	var at_end: bool = _first_row >= _rows.size() - get_visible_rows()
	_lines.append([text, color])
	_wrap_line(text, color)
	if at_end:
		_first_row = maxi(_rows.size() - get_visible_rows(), 0)
	_refresh()


func clear() -> void:
	_lines.clear()
	_rows.clear()
	_first_row = 0
	_refresh()


func get_visible_rows() -> int:
	return maxi(int(size.y / line_pitch), 1)


func _rewrap() -> void:
	_rows.clear()
	for line: Array in _lines:
		_wrap_line(str(line[0]), line[1])


## Splits [param text] into rows that fit the width; wrapped rows start with [member wrap_prefix].
func _wrap_line(text: String, color: Color) -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		_rows.append([text, color])
		return
	var rest: String = text
	while true:
		var fitting: int = rest.length()
		var pen: float = 0.0
		for index: int in rest.length():
			pen += font.get_char_size(rest.unicode_at(index), FONT_SIZE).x
			if pen > size.x and index > 0:
				fitting = index
				break
		if wrap_words and fitting < rest.length():
			fitting = UiText.back_to_word(rest, fitting, wrap_prefix.length())
		_rows.append([rest.left(fitting), color])
		if fitting >= rest.length():
			return
		rest = wrap_prefix + rest.substr(fitting)


func _refresh() -> void:
	if is_instance_valid(_scroll) and not _scroll.is_queued_for_deletion():
		_scroll.set_range(_rows.size(), get_visible_rows(), _first_row)
		_first_row = _scroll.first
	else:
		_first_row = clampi(_first_row, 0, maxi(_rows.size() - get_visible_rows(), 0))
	_show_rows()


## Fills the row nodes from [member _first_row], adding or removing nodes to match the visible row count.
func _show_rows() -> void:
	var count: int = get_visible_rows()
	while get_child_count() > count:
		var extra: Node = get_child(get_child_count() - 1)
		remove_child(extra)
		extra.queue_free()
	while get_child_count() < count:
		var row_text := UiText.new()
		row_text.name = "Row%d" % get_child_count()
		row_text.font = Assets.ui_font(FONT_SIZE)
		row_text.font_size = FONT_SIZE
		add_child(row_text)
	for row: int in count:
		var row_text: UiText = get_child(row)
		row_text.position = Vector2(0, line_pitch * row)
		row_text.size = Vector2(size.x, line_pitch)
		var index: int = _first_row + row
		row_text.visible = index < _rows.size()
		if row_text.visible:
			row_text.text = str(_rows[index][0])
			row_text.color = _rows[index][1]


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_first_row += -1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		_refresh()
		accept_event()
