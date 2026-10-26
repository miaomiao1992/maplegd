## A Cash Shop sort combo (UI/CashShopUI.img/<panel>/combo:sort; live 2026-10-24_18-55-40): the button art (87 × 18)
## with the chosen option centered on textLeft 44 (Arial 12 white); a click opens the list under it, boxWidth 89 wide,
## a row 18 px a option on backColor #315573 (the hovered one backFocusedColor #36AADD) with a 1 px borderColor
## border, the texts centered like the button's. Built from nodes: the button, its text, the list (a ColorRect with a
## row each).
class_name CashShopCombo
extends Control

signal chosen(index: int)

const FONT_SIZE: int = 12
const ROW_HEIGHT: float = 18.0

@export var options: Array[String] = []
@export var text_center: float = 44.0
@export var box_width: float = 89.0
@export var back_color := Color8(0x31, 0x55, 0x73)
@export var focused_color := Color8(0x36, 0xAA, 0xDD)
@export var border_color := Color.BLACK
var selected: int = 0
var _list: Control


## A combo from [param layout]'s combo node at [param path] with [param combo_options].
static func create(layout: UiLayoutData, path: String, combo_options: Array[String]) -> CashShopCombo:
	var combo := CashShopCombo.new()
	combo.options = combo_options
	var lt := Vector2(layout.get_vector(path + "/lt"))
	var rb := Vector2(layout.get_vector(path + "/rb"))
	combo.position = lt
	combo.size = rb - lt
	combo.text_center = float(layout.get_value(path + "/textLeft", 44))
	combo.box_width = float(layout.get_value(path + "/boxWidth", 89))
	combo.back_color = _argb(str(layout.get_value(path + "/backColor", "ff315573")).hex_to_int())
	combo.focused_color = _argb(str(layout.get_value(path + "/backFocusedColor", "ff36aadd")).hex_to_int())
	combo.border_color = _argb(str(layout.get_value(path + "/borderColor", "ff000000")).hex_to_int())
	var button := TextureButton.new()
	button.name = "Button"
	# CW buttons take the keyboard focus only from code.
	button.focus_mode = Control.FOCUS_NONE
	var states: Dictionary = {
		"normal": "texture_normal",
		"pressed": "texture_pressed",
		"mouseOver": "texture_hover",
		"disabled": "texture_disabled",
	}
	for state: String in states:
		var art: SpriteData = layout.get_canvas("%s/button/%s/1" % [path, state])
		if art != null:
			button.set(states[state], art.texture)
	combo.add_child(button)
	var text := UiText.new()
	text.name = "Text"
	text.font = Assets.ui_font(FONT_SIZE)
	text.font_size = FONT_SIZE
	text.color = Color.WHITE
	text.position = Vector2(0, float(layout.get_value(path + "/textTop", 2)))
	text.size = Vector2(combo.size.x, FONT_SIZE + 4)
	combo.add_child(text)
	return combo


func _ready() -> void:
	var button: TextureButton = get_node_or_null(^"Button")
	if button == null:
		return
	button.pressed.connect(_toggle_list)
	_show_chosen()


func select(index: int) -> void:
	selected = clampi(index, 0, maxi(options.size() - 1, 0))
	_show_chosen()


func _show_chosen() -> void:
	var text: UiText = get_node_or_null(^"Text")
	if text == null or options.is_empty():
		return
	text.text = options[selected]
	text.position.x = floorf(text_center - _width(text.text) / 2.0)


func _toggle_list() -> void:
	if is_instance_valid(_list):
		_list.queue_free()
		return
	_list = ColorRect.new()
	(_list as ColorRect).color = border_color
	_list.position = Vector2(0, size.y)
	_list.size = Vector2(box_width, ROW_HEIGHT * options.size() + 2)
	_list.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_list)
	for index: int in options.size():
		var row := ColorRect.new()
		row.color = focused_color if index == selected else back_color
		row.position = Vector2(1, 1 + ROW_HEIGHT * index)
		row.size = Vector2(box_width - 2, ROW_HEIGHT)
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.mouse_entered.connect(
			func() -> void:
				row.color = focused_color,
		)
		row.mouse_exited.connect(
			func() -> void:
				row.color = back_color,
		)
		row.gui_input.connect(
			func(event: InputEvent) -> void:
				var click := event as InputEventMouseButton
				if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
					select(index)
					_list.queue_free()
					chosen.emit(index),
		)
		_list.add_child(row)
		var text := UiText.new()
		text.font = Assets.ui_font(FONT_SIZE)
		text.font_size = FONT_SIZE
		text.color = Color.WHITE
		text.text = options[index]
		text.size = Vector2(box_width, FONT_SIZE + 4)
		text.position = Vector2(floorf(text_center - _width(options[index]) / 2.0) - 1, 2)
		row.add_child(text)


func _width(text: String) -> float:
	var font: Font = Assets.ui_font(FONT_SIZE)
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x if font != null else 0.0


static func _argb(value: int) -> Color:
	value = value & 0xFFFFFFFF
	return Color8((value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF, (value >> 24) & 0xFF)
