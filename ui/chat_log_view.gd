## The expanded chat log window over the status bar's chat strip (decomp/spec/ui.md 48): the strip's
## "chatbackgrnd1" stretched over it, then a row per [constant ROW_HEIGHT] px from the top, each line with its type's
## background and text color (decomp/spec/ui-drawing.md "Chat") after its "[HH:MM]", and UI/ChatLog.img's "scroll"
## bar on the right. Long lines wrap onto continuation rows at whole words (by choice; CW breaks mid-word).
## Measured on live CW screenshots (UI at 2×): GDI Arial 14, rows 16 px (font height + 2) from the window's top,
## text 1 px below the row's top; the window spans x 4-570 of the bar and ends at y 4, 65 px tall by default (4
## rows); line backgrounds span x 11-551, the time starts at x 13 and the text 3 px after it. A row breaks before a
## character that would pass x 538 of the bar (the code's split width (W − 11) − 30 from the time's x; three live
## wrapped rows agree). Continuation rows start at the time's x with five spaces (decomp/spec/ui-drawing.md "Chat").
## A log shorter than the window sits at its bottom (CUIChatLog__Redraw_q draws upward from the newest row).
## The window is the log area plus a [constant HEADER] px header above it; its bottom stays put (decomp/spec/ui.md
## 48). Its top edge resizes it (ui-drawing.md "Chat log resize"): the status bar's "chat/resize" bar always shows
## at (0, 13); y 12-18 of the window shows cursor 7; dragging (cursor 9) previews the new extent in black at
## α 128 from the mouse down, the new height being the window's bottom minus the mouse, kept within
## [constant MIN_HEIGHT]-[constant MAX_HEIGHT], applied on release. The height isn't saved yet (CW keeps it in
## its settings). The chat tabs (ui.md 49a; "All" and "Social", filters on the one log) stand on the resize bar,
## partly above the window's top edge: a left press on one selects it and shows its newest line.
## The look is child nodes on a "Canvas" under the scroll bar ([UiNodeCanvas]), made once:
## the background, a [ChatLogView.RowView] per row that can show, the resize bar, the preview and the tabs. The rows
## are filled after a change (deferred, once a frame); the preview follows the mouse at once. An incoming line only
## lays out its own rows; a resize, a tab switch or the Message Time option lays out every line again.
class_name ChatLogView
extends Control

## A row with a linked item was pressed: [param link] is {"item_id", "data"}.
signal item_link_clicked(link: Dictionary)
## A row of a line with a sender was right-clicked at [param at] (the view's pixels).
signal sender_menu_wanted(sender: String, at: Vector2)
## A whisper-enabled megaphone badge was clicked: whisper to [param sender].
signal badge_whisper_wanted(sender: String)


## One shown row's nodes, made once and filled per refresh, in drawing order: the line type's background, the time,
## the text (the part before an item span when there is one), the span twice (faux bold) and the rest, a megaphone's
## name prefix, its badge icon and its channel's two digits.
class RowView:
	var back: ColorRect
	var time: UiText
	var text: UiText
	var span: UiText
	var span_shifted: UiText
	var after: UiText
	var prefix: UiText
	var badge: TextureRect
	var digits: Array[TextureRect] = []


	## The nodes of saved row [param row] (made by [method build]).
	func _init(row: Control) -> void:
		back = row.get_node(^"Back")
		time = row.get_node(^"Time")
		text = row.get_node(^"Text")
		span = row.get_node(^"Span")
		span_shifted = row.get_node(^"SpanShifted")
		after = row.get_node(^"After")
		prefix = row.get_node(^"Prefix")
		badge = row.get_node(^"Badge")
		for index: int in 2:
			digits.append(row.get_node("Digit%d" % index))


	## Adds a row's nodes to [param row], hidden, in drawing order.
	static func build(row: Control) -> void:
		UiNodeCanvas.pooled_rect(row).name = "Back"
		for text_name: String in ["Time", "Text", "Span", "SpanShifted", "After", "Prefix"]:
			UiNodeCanvas.pooled_text(row).name = text_name
		UiNodeCanvas.pooled_texture(row).name = "Badge"
		for index: int in 2:
			UiNodeCanvas.pooled_texture(row).name = "Digit%d" % index


	## Hides every node (an empty row).
	func clear() -> void:
		for node: CanvasItem in [back, time, text, span, span_shifted, after, prefix, badge, digits[0], digits[1]]:
			node.visible = false


## One chat tab's saved nodes: its piece in both states and its name.
class TabView:
	var normal: TextureRect
	var selected: TextureRect
	var label: UiText


	func _init(tab: Control) -> void:
		normal = tab.get_node(^"Normal")
		selected = tab.get_node(^"Selected")
		label = tab.get_node(^"Label")


	## The piece as drawn now.
	func get_piece(is_selected: bool) -> TextureRect:
		return selected if is_selected else normal


## Row [param row]'s text with [param span] (at [param span_at]) faux-bold in its line type's span color.
func _show_with_span(view: RowView, row: Array, span_at: int, span: String, baseline: float, color: Color) -> void:
	var text: String = row[1]
	var x: float = float(row[2])
	var before: String = text.left(span_at)
	UiNodeCanvas.show_text(view.text, _font, Vector2(x, baseline), before, FONT_SIZE, color)
	x += _font.get_string_size(before, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var span_color: Color = ITEM_SPAN_COLORS.get(int(row[0]), color)
	UiNodeCanvas.show_text(view.span, _font, Vector2(x, baseline), span, FONT_SIZE, span_color)
	UiNodeCanvas.show_text(view.span_shifted, _font, Vector2(x + 1, baseline), span, FONT_SIZE, span_color)
	x += _font.get_string_size(span, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var rest: String = text.substr(span_at + span.length())
	UiNodeCanvas.show_text(view.after, _font, Vector2(x, baseline), rest, FONT_SIZE, color)


## A megaphone line's badge (social.md "Megaphones and notices" 2): w = the name's width + 3 (the name before the
## server's " : "; measured on live Maple_A_261010_203306: 8 px from the name's ink to the badge's); the text, from
## its ':', starts at w + 40; the channel digits at w + 11 / w + 16, 5 down.
const MEGAPHONE_UI: String = "Megaphone"
const BADGE_SPLIT: String = " : "
const BADGE_PREFIX_KEEP: int = 0
const BADGE_PREFIX_GAP: int = 3
const BADGE_TEXT_GAP: int = 40
const BADGE_DIGIT_X: Array[int] = [11, 16]
const BADGE_DIGIT_TOP: int = 5
## The "[Item Name]" span's color by line type (social.md "Megaphones and notices", the link).
const ITEM_SPAN_COLORS: Dictionary[int, Color] = { 15: Color8(0xFF, 0xFE, 0x99), 37: Color8(0x0F, 0x59, 0x62) }
const FONT_SIZE: int = 14
const ROW_HEIGHT: int = FONT_SIZE + 2
## A row's text cell starts 1 px above the row top and its background 1 px above that (fitted to live 2026-10-20
## 23-15-27 with the window ending on the bar's border row; the spec draws the text at rowTop and the fill at
## rowTop − 1, so the clone's rows sit 1 px lower than CW's own origin).
const TEXT_TOP: int = -1
const BACKGROUND_TOP: int = -2
const WIDTH: int = 566
const DEFAULT_HEIGHT: int = 65
## From the window's left edge.
const BACKGROUND_LEFT: int = 7
const BACKGROUND_WIDTH: int = 541
const TEXT_LEFT: int = 9
const TEXT_RIGHT: int = 534
## Continuation rows lose their leading spaces and get this prefix instead (about 20 px), except for the types in
## [constant NO_INDENT] (decomp/spec/ui-drawing.md "Chat").
const WRAP_PREFIX: String = "     "
const NO_INDENT: Array[int] = [6, 7, 8, 9, 10, 11, 23, 24, 26, 28, 32]
const TIME_GAP: int = 3
const SCROLL_BAR_LEFT: int = 551
## UI/ChatLog.img "scroll" (the same pixels as Basic's VScr4).
const SCROLL_BAR_UI: String = "ChatLog"
const SCROLL_BAR: String = "scroll"
## Rows a mouse wheel notch scrolls (assumed).
const WHEEL_ROWS: int = 1
const HEADER: float = 17.0
## The log area (background, rows, scroll bar) starts this far down the window; the window ends 2 px below it
## (ui-drawing.md "Chat log": scroll bar at y 15, row top H + 15 − k·rowH; live: the background from y 15).
const CONTENT_TOP: int = 15
const MIN_HEIGHT: int = 26
const MAX_HEIGHT: int = 325
const RESIZE_BAND := Vector2(12, 18)
## The resize bar (ui-drawing.md "Chat log resize"): UI/StatusBar.img's "chat/resize", its bottom at y 16 of the
## window (so its top at y 13), always shown.
const RESIZE_ART: String = "chat/resize"
const RESIZE_ART_BOTTOM: int = 16
## The chat tabs (ui-drawing.md "Chat", the tab rows): UI/StatusBar.img's "chat/tab" pieces, "selected" for the
## selected tab, from x 2 with 1 px between them, their bottom at y 13 of the window whatever their height. A tab's
## hit box is its piece as drawn.
const TAB_NORMAL: String = "chat/tab/normal"
const TAB_SELECTED: String = "chat/tab/selected"
const TAB_LEFT: int = 2
const TAB_GAP: int = 1
const TAB_BOTTOM: int = 13
## A tab's name ("chat/tab/font:normal" and "font:selected": Arial 12 bold), centered in the piece both ways with
## integer division, the font's height taken as its size.
const TAB_FONT_SIZE: int = 12
const TAB_COLOR := Color8(0xDB, 0xDB, 0xDB)
const TAB_SELECTED_COLOR := Color.WHITE
## The name's cell starts this far below the centered position: none by the code's reading (the caps then sit 4 px
## from the normal piece's top and bottom). To be set from a live capture of the tabs, like the log rows'
## [constant TEXT_TOP].
const TAB_LABEL_SHIFT: int = 0
const PREVIEW_COLOR := Color(0, 0, 0, 0.5)
const RESIZE_CURSOR: int = GameCursor.RESIZE_BAND
const RESIZING_CURSOR: int = 9

var chat_log: ChatLog:
	set(value):
		if chat_log != null:
			chat_log.changed.disconnect(_on_log_changed)
			chat_log.tab_changed.disconnect(_on_tab_changed)
		chat_log = value
		if chat_log != null:
			# The log window starts on the saved tab (social.md "Chat tabs: All and Social" 6).
			chat_log.restore_tab()
			chat_log.changed.connect(_on_log_changed)
			chat_log.tab_changed.connect(_on_tab_changed)
		_show_tabs()
		_rebuild()
## "chatbackgrnd1" of the status bar.
@export var background: Texture2D

var _font: Font
## The Basic "VScr4" scroll bar (a saved child, made by [method build]).
var _scroll_bar: UiScrollBar:
	get:
		return get_node_or_null(^"ScrollBar") as UiScrollBar
## [type, text, x, time (on a line's first row)], one per row.
var _rows: Array[Array] = []
## Each row's linked item (an item megaphone's {"item_id", "data"}; empty for none), alongside [member _rows].
var _row_links: Array[Dictionary] = []
## Each row's line's sender (the name before " : " of a line with one; empty for none).
var _row_senders: PackedStringArray = PackedStringArray()
## The log area's height (the window is [constant HEADER] taller), the window's bottom in the parent, and the
## resize state: a drag on, its previewed height.
var height: int = DEFAULT_HEIGHT
var _bottom: float = 0.0
var _resizing: bool = false
var _preview_height: int = 0
## The lines laid out in [member _rows]: the log's array, how many of its lines (the selected tab's among them have
## rows), and with the time or not.
var _laid_lines: Array[Array] = []
var _laid_count: int = 0
var _laid_timed: bool = false

var _canvas: Control
var _background_rect: TextureRect
## One per row that can show (the most rows at [constant MAX_HEIGHT]).
var _row_views: Array[RowView] = []
var _preview: ColorRect
## One per tab of [constant ChatLog.TAB_NAMES].
var _tab_views: Array[TabView] = []
var _repaint_queued: bool = false


func _init() -> void:
	size = Vector2(WIDTH, DEFAULT_HEIGHT)
	_font = Assets.ui_font(FONT_SIZE)
	if _font == null:
		_font = ThemeDB.fallback_font


## Fills the rows' nodes at the end of the frame (once, however many changes).
func _queue_repaint() -> void:
	if not _repaint_queued:
		_repaint_queued = true
		_fill_rows.call_deferred()


## Adds the look's nodes and the scroll bar as child nodes (the status bar's scene saves them): under the bar, the
## "Canvas" holder with the background, a [ChatLogView.RowView]'s nodes per row that can show ("Row<i>"), the resize
## bar, the preview and the tabs ("Tabs/Tab<i>"), the pieces from the status bar's [param layout].
func build(layout: UiLayoutData) -> void:
	var canvas := Control.new()
	canvas.name = "Canvas"
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	var background_rect: TextureRect = UiNodeCanvas.pooled_texture(canvas)
	background_rect.name = "Background"
	background_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background_rect.stretch_mode = TextureRect.STRETCH_SCALE
	@warning_ignore("integer_division")
	for row: int in MAX_HEIGHT / ROW_HEIGHT:
		var row_group := Control.new()
		row_group.name = "Row%d" % row
		row_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		canvas.add_child(row_group)
		RowView.build(row_group)
	var resize_art: TextureRect = UiSceneBuilder.make_canvas(layout, RESIZE_ART)
	resize_art.name = "ResizeArt"
	resize_art.position = Vector2(0, RESIZE_ART_BOTTOM - resize_art.size.y)
	canvas.add_child(resize_art)
	UiNodeCanvas.pooled_rect(canvas).name = "Preview"
	_build_tabs(layout, canvas)
	var scroll_bar := UiScrollBar.new()
	scroll_bar.name = "ScrollBar"
	scroll_bar.pieces_ui = SCROLL_BAR_UI
	scroll_bar.pieces = SCROLL_BAR
	scroll_bar.position = Vector2(SCROLL_BAR_LEFT, 0.0)
	scroll_bar.size = Vector2(15, size.y)
	add_child(scroll_bar)


## The tab strip: per tab a "Tab<i>" group at its x with the piece in both states ("Normal", "Selected", each with
## its bottom at [constant TAB_BOTTOM]) and its name ("Label"); [method _show_tabs] shows the state.
func _build_tabs(layout: UiLayoutData, canvas: Control) -> void:
	var tabs := Control.new()
	tabs.name = "Tabs"
	tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(tabs)
	var x: float = TAB_LEFT
	for index: int in ChatLog.TAB_NAMES.size():
		var tab := Control.new()
		tab.name = "Tab%d" % index
		tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab.position = Vector2(x, 0)
		tabs.add_child(tab)
		var width: float = 0.0
		for state: Array in [["Normal", TAB_NORMAL], ["Selected", TAB_SELECTED]]:
			var piece: TextureRect = UiSceneBuilder.make_canvas(layout, state[1])
			piece.name = state[0]
			piece.position = Vector2(0, TAB_BOTTOM - piece.size.y)
			tab.add_child(piece)
			width = piece.size.x
		var label := UiText.new()
		label.name = "Label"
		label.font = Assets.ui_font(TAB_FONT_SIZE, true)
		label.font_size = TAB_FONT_SIZE
		label.text = ChatLog.TAB_NAMES[index]
		tab.add_child(label)
		_place_tab(TabView.new(tab), index == ChatLog.TAB_ALL)
		x += width + TAB_GAP


## Shows tab [param view] selected or not: its piece, and its name centered in that piece in the state's color.
static func _place_tab(view: TabView, is_selected: bool) -> void:
	view.normal.visible = not is_selected
	view.selected.visible = is_selected
	var piece: TextureRect = view.get_piece(is_selected)
	var label: UiText = view.label
	label.color = TAB_SELECTED_COLOR if is_selected else TAB_COLOR
	var width: int = 0
	if label.font != null:
		width = int(label.font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TAB_FONT_SIZE).x)
	@warning_ignore("integer_division")
	label.position = (
		piece.position
		+ Vector2((int(piece.size.x) - width) / 2, (int(piece.size.y) - TAB_FONT_SIZE) / 2 + TAB_LABEL_SHIFT)
	)
	label.size = Vector2(width, TAB_FONT_SIZE)


## Shows the log's selected tab on the strip.
func _show_tabs() -> void:
	for index: int in _tab_views.size():
		_place_tab(_tab_views[index], chat_log != null and index == chat_log.selected_tab)


## The tab whose piece (as drawn) holds [param at], −1 for none.
func _get_tab_at(at: Vector2) -> int:
	for index: int in _tab_views.size():
		var view: TabView = _tab_views[index]
		var piece: TextureRect = view.get_piece(view.selected.visible)
		var corner: Vector2 = (piece.get_parent() as Control).position + piece.position
		if Rect2(corner, piece.size).has_point(at):
			return index
	return -1


## The tabs reach above the window's top edge and are pressed there too (ui.md 49a).
func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(point) or _get_tab_at(point) >= 0


## Another tab was selected: its lines, from the newest (social.md "Chat tabs: All and Social" 5).
func _on_tab_changed() -> void:
	_show_tabs()
	_rebuild()
	if _scroll_bar != null:
		_scroll_bar.set_range(_rows.size(), get_visible_rows(), _rows.size())
		_queue_repaint()


func _ready() -> void:
	_canvas = get_node(^"Canvas")
	_background_rect = _canvas.get_node(^"Background")
	for row: Node in _canvas.get_children():
		if row.name.begins_with("Row"):
			_row_views.append(RowView.new(row))
	_preview = _canvas.get_node(^"Preview")
	for tab: Node in _canvas.get_node(^"Tabs").get_children():
		_tab_views.append(TabView.new(tab))
	_show_tabs()
	_scroll_bar.scrolled.connect(
		func(_first: int) -> void:
			_queue_repaint(),
	)
	# The saved scene places the log area; the window adds the header above it.
	_bottom = position.y + size.y
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_height(height)
	# Message Time can change in the Options window.
	GameOptions.get_options().applied.connect(_rebuild)


## Sets the log area's height (kept within the limits), the window growing upward from its bottom.
func set_height(new_height: int) -> void:
	height = clampi(new_height, MIN_HEIGHT, MAX_HEIGHT)
	size = Vector2(WIDTH, height + HEADER)
	position.y = _bottom - size.y
	if _scroll_bar != null:
		_scroll_bar.position = Vector2(SCROLL_BAR_LEFT, CONTENT_TOP)
		_scroll_bar.size = Vector2(15, height)
	_rebuild()


## The rows that fit (decomp/spec/ui.md 48: height / (font height + 2)).
func get_visible_rows() -> int:
	@warning_ignore("integer_division")
	return height / ROW_HEIGHT


## Lays the lines out in rows again, staying at the end if the view was there.
func _rebuild() -> void:
	if _scroll_bar == null:
		return
	var at_end: bool = _scroll_bar.first >= _scroll_bar.get_last_first()
	_rows.clear()
	_row_links.clear()
	_row_senders.clear()
	_laid_lines = []
	_laid_count = 0
	# The time shows only with the Message Time option (ui-drawing.md "Chat").
	_laid_timed = GameOptions.get_options().is_on("chat_timestamp")
	if chat_log != null:
		_laid_lines = chat_log.lines
		_lay_out_from(0)
	_scroll_bar.set_range(_rows.size(), get_visible_rows(), _rows.size() if at_end else _scroll_bar.first)
	_queue_repaint()


## The log changed: a new line only adds its own rows (staying at the end if the view was there); a trimmed log
## or a changed Message Time option lays every line out again.
func _on_log_changed() -> void:
	if _scroll_bar == null:
		return
	var timed: bool = GameOptions.get_options().is_on("chat_timestamp")
	if not is_same(chat_log.lines, _laid_lines) or chat_log.lines.size() < _laid_count or timed != _laid_timed:
		_rebuild()
		return
	var at_end: bool = _scroll_bar.first >= _scroll_bar.get_last_first()
	_lay_out_from(_laid_count)
	_scroll_bar.set_range(_rows.size(), get_visible_rows(), _rows.size() if at_end else _scroll_bar.first)
	_queue_repaint()


## Adds the rows of the log's lines from [param first] on: those the selected tab shows.
func _lay_out_from(first: int) -> void:
	for index: int in range(first, _laid_lines.size()):
		var line: Array = _laid_lines[index]
		if not ChatLog.is_in_tab(chat_log.selected_tab, int(line[0])):
			continue
		_add_rows(int(line[0]), line[1], line[2] if _laid_timed else "", line[3] if line.size() > 3 else { })
	_laid_count = _laid_lines.size()


## Breaks [param text] (after [param time]) before each character that would pass [constant TEXT_RIGHT]. A line
## with a megaphone badge ([param extras]) is laid out from its name (w = the name's width + 3: the
## whisper icon at x + w + 1, the channel's two digits at x + w + 11 / x + w + 16, the text at x + w + 40; social.md
## "Megaphones and notices" 2), the badge after it and the text from its ':', so the line reads "Name [badge] : text"
## (live Maple_A_261010_203306). An item megaphone's "[Item Name]" ([code]extras.span[/code])
## is drawn faux-bold (twice, 1 px apart) in [constant ITEM_SPAN_COLORS].
func _add_rows(type: int, text: String, time: String, extras: Dictionary = { }) -> void:
	var x: int = TEXT_LEFT
	if not time.is_empty():
		x += int(_font.get_string_size(time, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x) + TIME_GAP
	var rest: String = text
	var cut: int = text.find(BADGE_SPLIT)
	# The badge row also draws the prefix before the badge; its text starts after the badge.
	var badge: Dictionary = { }
	if not extras.is_empty() and cut >= 0:
		var prefix: String = text.left(cut + BADGE_PREFIX_KEEP)
		var w: int = int(_font.get_string_size(prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x) + BADGE_PREFIX_GAP
		badge = {
			"badge_x": x + w,
			"prefix": text.left(cut),
			"prefix_x": x,
			"channel": int(extras.get("channel", 0)),
			"whisper": bool(extras.get("whisper", true)),
			"span": str(extras.get("span", "")),
		}
		rest = text.substr(cut + 1)
		x += w + BADGE_TEXT_GAP
	while true:
		var fitting: int = _count_fitting(rest, x)
		var row: Array = [
			type,
			rest if fitting >= rest.length() else rest.left(fitting).strip_edges(false, true),
			x,
			time,
		]
		if not badge.is_empty():
			row.append(badge)
			badge = { }
		_rows.append(row)
		_row_links.append(extras.get("item", { }))
		_row_senders.append(get_sender(type, text))
		if fitting >= rest.length():
			return
		rest = rest.substr(fitting).strip_edges(true, false)
		if not NO_INDENT.has(type):
			rest = WRAP_PREFIX + rest
		x = TEXT_LEFT
		time = ""


## A megaphone line's badge (social.md "Megaphones and notices" 2): Megaphone/ch0 (whisper on) or ch1 at
## (badge_x + 1, top + 1), the channel's two digits (Megaphone/Num) at badge_x + 11 / + 16, top + 5.
func _show_badge(view: RowView, badge: Dictionary, top: float) -> void:
	var layout: UiLayoutData = Assets.ui_layout(MEGAPHONE_UI)
	if layout == null:
		return
	var x: float = float(badge["badge_x"])
	var icon: SpriteData = layout.get_canvas("Megaphone/ch0" if bool(badge["whisper"]) else "Megaphone/ch1")
	if icon != null:
		UiNodeCanvas.show_texture(view.badge, icon.texture, Vector2(x + 1, top + 1))
	var digits: String = "%02d" % (int(badge["channel"]) + 1)
	for index: int in 2:
		var digit: SpriteData = layout.get_canvas("Megaphone/Num/" + digits[index])
		if digit != null:
			UiNodeCanvas.show_texture(
				view.digits[index],
				digit.texture,
				Vector2(x + BADGE_DIGIT_X[index], top + BADGE_DIGIT_TOP),
			)


## How many characters of [param text] go on a row from [param x] before [constant TEXT_RIGHT]: up to the last space
## that fits, so words stay whole (a word longer than the row still breaks; at least one character).
func _count_fitting(text: String, x: float) -> int:
	var pen: float = x
	for index: int in text.length():
		pen += _font.get_char_size(text.unicode_at(index), FONT_SIZE).x
		if pen > TEXT_RIGHT and index > 0:
			return UiText.back_to_word(text, index)
	return text.length()


## Fills the window's nodes: the background, each visible row's fill, time, text, span and badge (the rows past the
## log hidden), then the resize preview.
func _fill_rows() -> void:
	_repaint_queued = false
	# Not ready yet: _ready lays the log out and fills the rows.
	if _canvas == null:
		return
	_background_rect.visible = background != null
	if background != null:
		# The background runs to the window's bottom (live: it darkens the rows down to the status bar's border).
		var area := Rect2(0, CONTENT_TOP, size.x, size.y - CONTENT_TOP)
		_background_rect.texture = background
		_background_rect.flip_h = area.size.x < 0.0
		_background_rect.flip_v = area.size.y < 0.0
		_background_rect.position = area.position
		_background_rect.size = area.size.abs()
	var ascent: float = _font.get_ascent(FONT_SIZE)
	var first: int = _scroll_bar.first
	var shown: int = mini(get_visible_rows(), _rows.size() - first)
	var empty_rows: int = get_visible_rows() - shown
	for slot: int in _row_views.size():
		var view: RowView = _row_views[slot]
		view.clear()
		if slot >= shown:
			continue
		var row: Array = _rows[first + slot]
		# Rows hang from the bottom: the k-th from the bottom at H + 15 − k·rowH.
		var top: float = CONTENT_TOP + height - (get_visible_rows() - slot - empty_rows) * ROW_HEIGHT
		var back: Color = ChatLog.get_background(row[0])
		if back.a > 0.0:
			UiNodeCanvas.show_rect(
				view.back,
				Rect2(BACKGROUND_LEFT, top + BACKGROUND_TOP, BACKGROUND_WIDTH, ROW_HEIGHT),
				back,
			)
		var color: Color = ChatLog.get_text_color(row[0])
		var baseline: float = top + TEXT_TOP + ascent
		if not row[3].is_empty():
			UiNodeCanvas.show_text(view.time, _font, Vector2(TEXT_LEFT, baseline), row[3], FONT_SIZE, color)
		var span: String = str(row[4].get("span", "")) if row.size() > 4 else ""
		var span_at: int = row[1].find(span) if not span.is_empty() else -1
		if span_at < 0:
			UiNodeCanvas.show_text(view.text, _font, Vector2(row[2], baseline), row[1], FONT_SIZE, color)
		else:
			_show_with_span(view, row, span_at, span, baseline, color)
		if row.size() > 4:
			UiNodeCanvas.show_text(
				view.prefix,
				_font,
				Vector2(float(row[4]["prefix_x"]), baseline),
				str(row[4]["prefix"]),
				FONT_SIZE,
				color,
			)
			_show_badge(view, row[4], top + TEXT_TOP)
	_show_resize()


## The resize's preview while a resize is on.
func _show_resize() -> void:
	_preview.visible = false
	if _resizing:
		UiNodeCanvas.show_rect(_preview, Rect2(0, size.y - _preview_height, size.x, _preview_height), PREVIEW_COLOR)


## The line types with a sender (social.md "Item megaphone details", the link 1): 0-5, 12, 13, 15-20, 22, 25-27, 37,
## 38; not the system lines or 31.
const SENDER_TYPES: Array[int] = [0, 1, 2, 3, 4, 5, 12, 13, 15, 16, 17, 18, 19, 20, 22, 25, 26, 27, 37, 38]
## The lines whose badge click asks for a whisper to the sender (with the whisper flag on).
const WHISPER_BADGE_TYPES: Array[int] = [13, 15, 16, 20, 27, 37]
## The badge's hit box: 34 px wide, 3 px right of where its icon is drawn (badge_x + 1), over the 12 px row.
const BADGE_HIT_SHIFT: float = 3.0
const BADGE_HIT_WIDTH: float = 34.0


## The sender a line of [param type] names, parsed from the text: before ">>" on a whisper (cut at "["), else
## before the first ":" (a <…> tag skipped); the last word of that. Empty for a line without one.
static func get_sender(type: int, text: String) -> String:
	if type not in SENDER_TYPES:
		return ""
	var head: String
	# ">>" marks the sender only on a whisper line (a normal line may contain it; audit OPT-14).
	var whisper: int = text.find(">>") if type == ChatType.WHISPER else -1
	if whisper >= 0:
		head = text.left(whisper)
		if head.contains("["):
			head = head.left(head.find("["))
	else:
		var colon: int = text.find(":")
		if colon < 0:
			return ""
		head = text.left(colon)
		var tag_end: int = head.find(">")
		if head.begins_with("<") and tag_end >= 0:
			head = head.substr(tag_end + 1)
	var words: PackedStringArray = head.strip_edges().split(" ", false)
	return words[words.size() - 1] if not words.is_empty() else ""


## Whether [param at] is on row [param row]'s whisper-enabled badge icon.
func _is_on_whisper_badge(row: int, at: Vector2) -> bool:
	var entry: Array = _rows[row]
	if (
		entry.size() <= 4 or int(entry[0]) not in WHISPER_BADGE_TYPES
		or not bool(entry[4]["whisper"]) or _row_senders[row].is_empty()
	):
		return false
	var left: float = float(entry[4]["badge_x"]) + 1.0 + BADGE_HIT_SHIFT
	return at.x >= left and at.x < left + BADGE_HIT_WIDTH


## The row (an index of the rows) shown at height [param y], −1 for none.
func _get_row_at(y: float) -> int:
	var first: int = _scroll_bar.first
	var shown: int = mini(get_visible_rows(), _rows.size() - first)
	var empty_rows: int = get_visible_rows() - shown
	for slot: int in shown:
		var top: float = CONTENT_TOP + height - (get_visible_rows() - slot - empty_rows) * ROW_HEIGHT
		if y >= top and y < top + ROW_HEIGHT:
			return first + slot
	return -1


## The cursor over the window: the resize band's (decomp/spec/ui.md 29).
func get_cursor_state(at: Vector2) -> int:
	if _resizing:
		return RESIZING_CURSOR
	return RESIZE_CURSOR if _in_band(at) else GameCursor.NORMAL


## Whether [param at] is in the resize band: not over a chat tab, whose box reaches the band's first row.
func _in_band(at: Vector2) -> bool:
	return at.y >= RESIZE_BAND.x and at.y <= RESIZE_BAND.y and _get_tab_at(at) < 0


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _resizing:
			_preview_height = clampi(int(size.y - motion.position.y), MIN_HEIGHT, MAX_HEIGHT)
		_show_resize()
	var button := event as InputEventMouseButton
	# A right release on a line with a sender opens the sender's user menu (anywhere on the row).
	if button != null and button.button_index == MOUSE_BUTTON_RIGHT and not button.pressed:
		var row: int = _get_row_at(button.position.y)
		if row >= 0 and not _row_senders[row].is_empty():
			sender_menu_wanted.emit(_row_senders[row], button.position)
			accept_event()
		return
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		# A press on a chat tab selects it: no resize drag, no row click (ui.md 49a).
		var tab: int = _get_tab_at(button.position) if button.pressed and not _resizing else -1
		if tab >= 0 and chat_log != null:
			chat_log.select_tab(tab)
			accept_event()
			return
		if button.pressed and not _in_band(button.position):
			var row: int = _get_row_at(button.position.y)
			# A whisper-enabled badge starts a whisper to the sender.
			if row >= 0 and _is_on_whisper_badge(row, button.position):
				badge_whisper_wanted.emit(_row_senders[row])
				accept_event()
			# A left press on an item megaphone's row shows its item (social.md "Item megaphone details" 3).
			elif row >= 0 and not _row_links[row].is_empty():
				item_link_clicked.emit(_row_links[row])
				accept_event()
		if button.pressed and _in_band(button.position):
			_resizing = true
			GameCursor.forced_state = RESIZING_CURSOR
			_preview_height = height
			accept_event()
		elif not button.pressed and _resizing:
			_resizing = false
			GameCursor.forced_state = -1
			set_height(_preview_height)
			accept_event()
		_show_resize()
		return
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_LEFT or button.button_index == MOUSE_BUTTON_RIGHT:
		return
	var step: int = 0
	if button.button_index == MOUSE_BUTTON_WHEEL_UP:
		step = -WHEEL_ROWS
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		step = WHEEL_ROWS
	if step != 0:
		_scroll_bar.set_range(_rows.size(), get_visible_rows(), _scroll_bar.first + step)
		_queue_repaint()
		accept_event()
