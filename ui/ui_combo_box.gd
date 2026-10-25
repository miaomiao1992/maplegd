## A combo box from UI/Basic.img's "ComboBox" (beige: left / middle stretched / the ▾ end, 17 px tall) showing the
## chosen option in Arial 12 black (centered in the part left of the arrow, or from x 6); a click opens the list under
## it: #F0EFEA with a 1 px #A5A198 border, 16 px rows of Arial 12 black, the hovered row #A5A198 with white text
## (live screenshots). Picking a row closes the list and emits [signal chosen] (the buddy add dialog's group, the
## mini-game boards).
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

var options: Array[String] = []
## Whether the chosen option is centered (the mini-game boards) or starts at x 6 (the buddy groups).
@export var centered: bool = false
## The text's size and left inset (a combo's fType and textLeft; Arial 12 and 6 px by default).
@export var font_size: int = FONT_SIZE
@export var text_left: float = TEXT_LEFT
var selected: int = 0:
	set(value):
		selected = value
		if _front != null:
			_front.queue_redraw()
var _arrow_width: float = 18.0
var _list: Control
var _hovered: int = -1
## The chosen option's text, over the pieces.
var _front: Control


## [param combo_size]: a code-built combo's size; a saved scene's combo keeps its own (none set here, so the scene's
## offsets win; audit P56-08).
func _init(combo_options: Array[String] = [], combo_size: Vector2 = Vector2.ZERO) -> void:
	options = combo_options
	if combo_size != Vector2.ZERO:
		size = combo_size
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	_front = Control.new()
	_front.size = size
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_chosen)
	add_child(_front)
	var basic: UiLayoutData = Assets.ui_layout(BASIC_UI)
	if basic == null:
		return
	var left: TextureRect = UiSceneBuilder.make_canvas(basic, PIECES + "0")
	var right: TextureRect = UiSceneBuilder.make_canvas(basic, PIECES + "2")
	var middle: TextureRect = UiSceneBuilder.make_canvas(basic, PIECES + "1")
	middle.position = Vector2(left.size.x, 0)
	middle.size = Vector2(size.x - left.size.x - right.size.x, right.size.y)
	right.position = Vector2(size.x - right.size.x, 0)
	_arrow_width = right.size.x
	for piece: TextureRect in [left, middle, right]:
		add_child(piece)
		move_child(piece, 0)


func _draw_chosen() -> void:
	var font: Font = Assets.ui_font(font_size)
	if font == null or selected >= options.size():
		return
	var text: String = options[selected]
	var x: float = text_left
	if centered:
		x = floorf((size.x - _arrow_width - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) / 2.0)
	_front.draw_string(font, Vector2(x, 2 + font.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size, Color.BLACK)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_toggle_list()
		accept_event()


func _toggle_list() -> void:
	if is_instance_valid(_list):
		_list.queue_free()
		return
	_hovered = -1
	_list = Control.new()
	_list.position = Vector2(0, size.y)
	_list.size = Vector2(size.x, options.size() * ROW_HEIGHT + 2)
	_list.mouse_filter = Control.MOUSE_FILTER_STOP
	_list.draw.connect(_draw_list)
	_list.gui_input.connect(_on_list_input)
	_list.mouse_exited.connect(func() -> void:
		_hovered = -1
		_list.queue_redraw())
	add_child(_list)


func _draw_list() -> void:
	_list.draw_rect(Rect2(Vector2.ZERO, _list.size), BORDER_COLOR)
	_list.draw_rect(Rect2(Vector2.ONE, _list.size - Vector2(2, 2)), LIST_COLOR)
	var font: Font = Assets.ui_font(font_size)
	if font == null:
		return
	for index: int in options.size():
		var top: float = 1 + ROW_HEIGHT * index
		if index == _hovered:
			_list.draw_rect(Rect2(1, top, _list.size.x - 2, ROW_HEIGHT), BORDER_COLOR)
		var text: String = options[index]
		var x: float = text_left
		if centered:
			x = floorf((size.x - _arrow_width - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
					/ 2.0)
		_list.draw_string(font, Vector2(x, top + 2 + font.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				font_size, Color.WHITE if index == _hovered else Color.BLACK)


func _on_list_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		var row: int = clampi(floori((motion.position.y - 1) / ROW_HEIGHT), 0, options.size() - 1)
		if row != _hovered:
			_hovered = row
			_list.queue_redraw()
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var row: int = clampi(floori((click.position.y - 1) / ROW_HEIGHT), 0, options.size() - 1)
		selected = row
		_list.queue_free()
		chosen.emit(row)
		_list.accept_event()
