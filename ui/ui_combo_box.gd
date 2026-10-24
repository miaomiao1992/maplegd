## A combo box from UI/Basic.img's "ComboBox2" (left / middle / right pieces stretched to [member size]) showing the
## chosen option (Arial 12 black at (6, 3)); a click opens the list under it: 18 px rows (Arial 12 white) on #A5A198.
## Picking a row closes the list and emits [signal chosen] (the buddy add dialog's group, the mini-game boards).
class_name UiComboBox
extends Control

signal chosen(index: int)

const BASIC_UI: String = "Basic"
const PIECES: String = "ComboBox2/normal/"
const FONT_SIZE: int = 12
const ROW_HEIGHT: float = 18.0
const TEXT_AT := Vector2(6, 3)
const LIST_COLOR := Color8(0xA5, 0xA1, 0x98)

var options: Array[String] = []
var selected: int = 0:
	set(value):
		selected = value
		if _label != null:
			_label.text = options[selected] if selected < options.size() else ""
var _label: UiText
var _list: Control


func _init(combo_options: Array[String] = [], combo_size: Vector2 = Vector2(75, 18)) -> void:
	options = combo_options
	size = combo_size
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	var basic: UiLayoutData = Assets.ui_layout(BASIC_UI)
	if basic != null:
		var left: TextureRect = UiSceneBuilder.make_canvas(basic, PIECES + "0")
		var right: TextureRect = UiSceneBuilder.make_canvas(basic, PIECES + "2")
		var middle: TextureRect = UiSceneBuilder.make_canvas(basic, PIECES + "1")
		middle.position = Vector2(left.size.x, 0)
		middle.size = Vector2(size.x - left.size.x - right.size.x, size.y)
		right.position = Vector2(size.x - right.size.x, 0)
		for piece: TextureRect in [left, middle, right]:
			add_child(piece)
	_label = UiText.new()
	_label.font = Assets.ui_font(FONT_SIZE)
	_label.font_size = FONT_SIZE
	_label.color = Color.BLACK
	_label.position = TEXT_AT
	add_child(_label)
	selected = selected


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_toggle_list()
		accept_event()


func _toggle_list() -> void:
	if is_instance_valid(_list):
		_list.queue_free()
		return
	_list = Control.new()
	_list.position = Vector2(0, size.y)
	_list.size = Vector2(size.x, options.size() * ROW_HEIGHT)
	_list.draw.connect(func() -> void: _list.draw_rect(Rect2(Vector2.ZERO, _list.size), LIST_COLOR))
	add_child(_list)
	for index: int in options.size():
		var row := UiText.new()
		row.font = Assets.ui_font(FONT_SIZE)
		row.font_size = FONT_SIZE
		row.color = Color.WHITE
		row.text = options[index]
		row.position = Vector2(TEXT_AT.x, 2 + index * ROW_HEIGHT)
		row.size = Vector2(size.x, ROW_HEIGHT)
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
				selected = index
				_list.queue_free()
				chosen.emit(index)
				row.accept_event())
		_list.add_child(row)
