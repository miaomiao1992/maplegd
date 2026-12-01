## The Options window's combo box (decomp/spec/ui-windows.md 73c / 73d): the closed box
## UI/Basic.img/ComboBox/<state>/0 (5 × 17), /1 tiled ⌊(width − 24) / 5⌋ times, then /2 (the arrow, 18 × 17); the
## selected item at the layout's (textLeft, textTop) in fType 36 (Arial 11 black; a live screenshot puts it at
## textLeft, so the offset isn't ignored as the spec reads it). A press opens the list at (box x + 1, box y + 16), 221
## wide, 16 n + 1 tall: a #999999 border around #EEEEEE, row i at y 16 i + 1 (15 tall), the highlighted row
## (following the mouse, starting at the current item) on #A5A198 in fType 38 (Arial 11 white), the others black; a
## row's release picks it, a click elsewhere closes it. Hover shows mouseOver, a press shows pressed for 300 ms.
class_name OptionsComboBox
extends Control

signal selected(index: int)

const UI_NAME: String = "Basic"
const PIECE: float = 5.0
const ARROW: float = 18.0
const HEIGHT: float = 17.0
const LIST_OFFSET := Vector2(1, 16)
const LIST_WIDTH: float = 221.0
const ROW_PITCH: float = 16.0
const ROW_HEIGHT: float = 15.0
const FONT_SIZE: int = 11
const BORDER := Color8(0x99, 0x99, 0x99)
const FILL := Color8(0xEE, 0xEE, 0xEE)
const HIGHLIGHT := Color8(0xA5, 0xA1, 0x98)
## A row's text from its row's top-left, cut to the row (live).
const ROW_TEXT_AT := Vector2(6, 2)
const PRESSED_MS: int = 300
## The scrolling list's bar ([member max_rows]).
const SCROLL_PIECES: String = "VScr4"
const SCROLL_WIDTH: float = 15.0

## An Array[String], not a PackedStringArray: Godot 4.8-beta1's export drops PackedStringArray properties saved on
## scene nodes.
@export var items: Array[String] = []
@export var index: int = 0
@export var disabled: bool = false
## The selected item's offset (the layout's textLeft / textTop).
@export var text_at := Vector2(8, 2)
## The text's Arial size (the Options window's 11; the Key Bindings window's D-Pad Slots combo 12).
@export var font_size: int = FONT_SIZE
## The rows the open list shows at most (0: all). Past it the list scrolls, with a VScr4 bar at its right: the clone's
## choice for the Report window's character list, which CW lets run off the screen on a full map.
@export var max_rows: int = 0

var _state: String = "normal"
var _pressed_until_ms: int = 0
var _list: Control
var _highlight: int = 0
## The first row the open list shows.
var _first: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	mouse_entered.connect(
		func() -> void:
			_set_state("mouseOver"),
	)
	mouse_exited.connect(
		func() -> void:
			_set_state("normal"),
	)
	refresh()


func set_index(new_index: int) -> void:
	index = clampi(new_index, 0, maxi(items.size() - 1, 0))
	refresh()


func refresh() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var state: String = "disabled" if disabled else _state
	for piece: int in 3:
		var art: SpriteData = layout.get_canvas("ComboBox/%s/%d" % [state, piece])
		var rect: TextureRect = get_node_or_null("Piece%d" % piece)
		if rect == null:
			rect = TextureRect.new()
			rect.name = "Piece%d" % piece
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rect.stretch_mode = TextureRect.STRETCH_TILE
			rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			add_child(rect)
		rect.texture = art.texture if art != null else null
	var tiles: int = floori((size.x - 24.0) / PIECE)
	(get_node(^"Piece0") as TextureRect).position = Vector2.ZERO
	(get_node(^"Piece0") as TextureRect).size = Vector2(PIECE, HEIGHT)
	(get_node(^"Piece1") as TextureRect).position = Vector2(PIECE, 0)
	(get_node(^"Piece1") as TextureRect).size = Vector2(PIECE * tiles, HEIGHT)
	(get_node(^"Piece2") as TextureRect).position = Vector2(PIECE * (tiles + 1), 0)
	(get_node(^"Piece2") as TextureRect).size = Vector2(ARROW, HEIGHT)
	var text: UiText = get_node_or_null(^"Text")
	if text == null:
		text = UiText.new()
		text.name = "Text"
		text.font = Assets.ui_font(font_size)
		text.font_size = font_size
		text.color = Color.BLACK
		text.position = text_at
		text.size = Vector2(size.x - ARROW - text_at.x, HEIGHT - text_at.y)
		add_child(text)
	text.text = items[index] if index >= 0 and index < items.size() else ""


func _set_state(state: String) -> void:
	if Time.get_ticks_msec() < _pressed_until_ms:
		return
	_state = state
	refresh()


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or disabled or button.button_index != MOUSE_BUTTON_LEFT or not button.pressed:
		return
	accept_event()
	_state = "pressed"
	_pressed_until_ms = Time.get_ticks_msec() + PRESSED_MS
	refresh()
	get_tree().create_timer(PRESSED_MS / 1000.0).timeout.connect(
		func() -> void:
			if is_instance_valid(self):
				_state = "mouseOver" if UiRects.has_mouse(self) else "normal"
				refresh(),
	)
	Sfx.play(self, "UI/BtMouseClick")
	if is_instance_valid(_list):
		_close_list()
	else:
		_open_list()


## Opens the list over everything (top level).
func _open_list() -> void:
	_highlight = clampi(index, 0, maxi(items.size() - 1, 0))
	_first = 0
	_keep_highlight_shown()
	_list = Control.new()
	_list.name = "ComboList"
	_list.mouse_filter = Control.MOUSE_FILTER_STOP
	_list.top_level = true
	_list.z_index = 10
	_list.global_position = global_position + LIST_OFFSET
	_list.size = Vector2(LIST_WIDTH, ROW_PITCH * _shown_rows() + 1)
	var border := ColorRect.new()
	border.color = BORDER
	border.size = _list.size
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(border)
	var fill := ColorRect.new()
	fill.color = FILL
	fill.position = Vector2.ONE
	fill.size = _list.size - Vector2(2, 2)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(fill)
	var row_width: float = LIST_WIDTH - 2 - (SCROLL_WIDTH if _is_scrolling() else 0.0)
	for slot: int in _shown_rows():
		var back := ColorRect.new()
		back.name = "Row%d" % slot
		back.position = Vector2(1, ROW_PITCH * slot + 1)
		back.size = Vector2(row_width, ROW_HEIGHT)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.clip_contents = true
		_list.add_child(back)
		var text := UiText.new()
		text.name = "Text"
		text.font = Assets.ui_font(font_size)
		text.font_size = font_size
		text.position = ROW_TEXT_AT
		text.size = Vector2(row_width - ROW_TEXT_AT.x, ROW_HEIGHT)
		back.add_child(text)
	if _is_scrolling():
		var bar := UiScrollBar.new()
		bar.name = "Scroll"
		bar.pieces = SCROLL_PIECES
		bar.position = Vector2(LIST_WIDTH - 1 - SCROLL_WIDTH, 1)
		bar.size = Vector2(SCROLL_WIDTH, _list.size.y - 2)
		_list.add_child(bar)
		bar.scrolled.connect(
			func(first: int) -> void:
				_first = first
				_show_highlight(),
		)
	_list.gui_input.connect(_on_list_input)
	add_child(_list)
	_show_highlight()


## The rows the open list has room for.
func _shown_rows() -> int:
	return mini(items.size(), max_rows) if max_rows > 0 else items.size()


func _is_scrolling() -> bool:
	return max_rows > 0 and items.size() > max_rows


## Scrolls the open list so the highlight is in view.
func _keep_highlight_shown() -> void:
	var rows: int = _shown_rows()
	if _highlight < _first:
		_first = _highlight
	elif _highlight >= _first + rows:
		_first = _highlight - rows + 1
	_first = clampi(_first, 0, maxi(items.size() - rows, 0))


func _show_highlight() -> void:
	for slot: int in _shown_rows():
		var row: int = _first + slot
		var back: ColorRect = _list.get_node("Row%d" % slot)
		back.color = HIGHLIGHT if row == _highlight else Color(0, 0, 0, 0)
		var text: UiText = back.get_node(^"Text")
		text.text = items[row] if row < items.size() else ""
		text.color = Color.WHITE if row == _highlight else Color.BLACK
	var bar: UiScrollBar = _list.get_node_or_null(^"Scroll")
	if bar != null:
		bar.set_range(items.size(), _shown_rows(), _first)


func _on_list_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		var row: int = _row_at(motion.position)
		if row >= 0 and row != _highlight:
			_highlight = row
			_show_highlight()
		return
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if _is_scrolling():
			var step: int = -1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1
			_first = clampi(_first + step, 0, items.size() - _shown_rows())
			_show_highlight()
		return
	if button != null and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
		var row: int = _row_at(button.position)
		if row >= 0:
			index = row
			refresh()
			selected.emit(index)
		_close_list()
		_list = null


## The item under [param point] in the open list (-1 for none, or over the scroll bar).
func _row_at(point: Vector2) -> int:
	if _is_scrolling() and point.x >= LIST_WIDTH - 1 - SCROLL_WIDTH:
		return -1
	var slot: int = int((point.y - 1) / ROW_PITCH)
	if slot < 0 or slot >= _shown_rows():
		return -1
	return _first + slot


## Whether the list is open.
func is_list_open() -> bool:
	return is_instance_valid(_list)


## Opens the list from the keyboard (Left / Right / Down on the focused box; ui-windows.md 73d).
## [param click]: false for a list reopened while typing (the Report window's character box), which plays no sound.
func open_list(click: bool = true) -> void:
	if not disabled and not is_list_open():
		if click:
			Sfx.play(self, "UI/BtMouseClick")
		_open_list()


## Moves the open list's highlight by [param step] rows (Up / Down), kept on the list.
func move_highlight(step: int) -> void:
	if is_list_open():
		_highlight = clampi(_highlight + step, 0, items.size() - 1)
		_keep_highlight_shown()
		_show_highlight()


## Picks the highlighted row (Enter) and closes the list.
func pick_highlight() -> void:
	if not is_list_open():
		return
	index = _highlight
	refresh()
	_close_list()
	selected.emit(index)


## Closes the open list (nothing picked).
func close_list() -> void:
	_close_list()


func _close_list() -> void:
	if is_instance_valid(_list):
		_list.queue_free()
	_list = null


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_list):
		return
	var button := event as InputEventMouseButton
	if (
		button != null and button.pressed and not UiRects.has_event(_list, button)
		and not UiRects.has_event(self, button)
	):
		_close_list()
