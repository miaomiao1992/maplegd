## A combo box from UI/Basic.img's "ComboBox" (beige: left / middle stretched / the ▾ end, 17 px tall) showing the
## chosen option in Arial 12 black (centered in the part left of the arrow, or from x 6); a click opens the list under
## it: #F0EFEA with a 1 px #A5A198 border, 16 px rows of Arial 12 black, the hovered row #A5A198 with white text
## (live screenshots). Picking a row closes the list and emits [signal chosen] (the buddy add dialog's group, the
## mini-game boards). Its parts are nodes: the three pieces, the chosen text ([UiText]) and the list (a border and a
## fill [ColorRect], the hover bar and one [UiText] per option).
class_name UiComboBox
extends Control

signal chosen(index: int)

const BASIC_UI: String = "Basic"
const PIECES: String = "ComboBox/normal/"
const FONT_SIZE: int = 12
const ROW_HEIGHT: float = 16.0
const TEXT_LEFT: float = 6.0
const LIST_COLOR := Color8(0xF0, 0xEF, 0xEA)
const BORDER_COLOR := Color8(0xA5, 0xA1, 0x98)

var options: Array[String] = []:
	set(value):
		options = value
		_show_chosen()
## Whether the chosen option is centered (the mini-game boards) or starts at x 6 (the buddy groups).
@export var centered: bool = false
## The text's size and left inset (a combo's fType and textLeft; Arial 12 and 6 px by default).
@export var font_size: int = FONT_SIZE
@export var text_left: float = TEXT_LEFT
var selected: int = 0:
	set(value):
		selected = value
		_show_chosen()
var _arrow_width: float = 18.0
var _list: Control
var _hovered: int = -1
## The chosen option's text, over the pieces.
var _front: UiText


## [param combo_size]: a code-built combo's size; a saved scene's combo keeps its own (none set here, so the scene's
## offsets win; audit P56-08).
func _init(combo_options: Array[String] = [], combo_size: Vector2 = Vector2.ZERO) -> void:
	options = combo_options
	if combo_size != Vector2.ZERO:
		size = combo_size
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	var basic: UiLayoutData = Assets.ui_layout(BASIC_UI)
	if basic != null:
		var left: TextureRect = UiSceneBuilder.make_canvas(basic, PIECES + "0")
		var right: TextureRect = UiSceneBuilder.make_canvas(basic, PIECES + "2")
		var middle: TextureRect = UiSceneBuilder.make_canvas(basic, PIECES + "1")
		middle.position = Vector2(left.size.x, 0)
		middle.size = Vector2(size.x - left.size.x - right.size.x, right.size.y)
		right.position = Vector2(size.x - right.size.x, 0)
		_arrow_width = right.size.x
		for piece: TextureRect in [left, middle, right]:
			add_child(piece)
	_front = _make_row_text("Chosen")
	add_child(_front)
	_show_chosen()


func _make_row_text(text_name: String) -> UiText:
	var text := UiText.new()
	text.name = text_name
	text.font = Assets.ui_font(font_size)
	text.font_size = font_size
	text.color = Color.BLACK
	return text


## The x of option [param text]: text_left, or centered left of the arrow.
func _get_text_x(text: String) -> float:
	var font: Font = Assets.ui_font(font_size)
	if not centered or font == null:
		return text_left
	return floorf(
		(size.x - _arrow_width - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) / 2.0
	)


func _show_chosen() -> void:
	if _front == null:
		return
	_front.visible = selected < options.size()
	if _front.visible:
		_front.text = options[selected]
		_front.position = Vector2(_get_text_x(_front.text), 2)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_toggle_list()
		accept_event()


## Opens the list under the combo (closes it when open): the border, the fill, the hover bar and the rows.
func _toggle_list() -> void:
	if is_instance_valid(_list):
		_list.queue_free()
		return
	_hovered = -1
	_list = Control.new()
	_list.name = "List"
	_list.position = Vector2(0, size.y)
	_list.size = Vector2(size.x, options.size() * ROW_HEIGHT + 2)
	_list.mouse_filter = Control.MOUSE_FILTER_STOP
	_list.gui_input.connect(_on_list_input)
	_list.mouse_exited.connect(
		func() -> void:
			_hovered = -1
			_show_hover(),
	)
	var border := ColorRect.new()
	border.name = "Border"
	border.color = BORDER_COLOR
	border.size = _list.size
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(border)
	var fill := ColorRect.new()
	fill.name = "Fill"
	fill.color = LIST_COLOR
	fill.position = Vector2.ONE
	fill.size = _list.size - Vector2(2, 2)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(fill)
	var hover := ColorRect.new()
	hover.name = "Hover"
	hover.color = BORDER_COLOR
	hover.size = Vector2(_list.size.x - 2, ROW_HEIGHT)
	hover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover.visible = false
	_list.add_child(hover)
	for index: int in options.size():
		var row: UiText = _make_row_text("Row%d" % index)
		row.text = options[index]
		row.position = Vector2(_get_text_x(options[index]), 1 + ROW_HEIGHT * index + 2)
		_list.add_child(row)
	add_child(_list)


## The hover bar under the hovered row, its text white.
func _show_hover() -> void:
	if not is_instance_valid(_list):
		return
	var hover: ColorRect = _list.get_node(^"Hover")
	hover.visible = _hovered >= 0
	hover.position = Vector2(1, 1 + ROW_HEIGHT * maxi(_hovered, 0))
	for index: int in options.size():
		(_list.get_node("Row%d" % index) as UiText).color = Color.WHITE if index == _hovered else Color.BLACK


func _on_list_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		var row: int = clampi(floori((motion.position.y - 1) / ROW_HEIGHT), 0, options.size() - 1)
		if row != _hovered:
			_hovered = row
			_show_hover()
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var row: int = clampi(floori((click.position.y - 1) / ROW_HEIGHT), 0, options.size() - 1)
		selected = row
		_list.queue_free()
		chosen.emit(row)
		_list.accept_event()
