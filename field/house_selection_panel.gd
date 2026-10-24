## The edit mode's selection panel (decomp/spec/housing.md 18; UI/Housing.img/HomeDecoration/Control): the "selected"
## 9-slice frame around the piece's rect and, controlPanelOffsetY 17 under it, the 103 × 35 bar centered under the
## piece with the item's name (Arial 12 white, centered at the top) and the row at y 20: flip (4), front ▲ (19), back
## ▼ (32), the z edit (46–83; 0-100) and delete ✕ (87) (the art's origins; the live screenshot 18-45-33).
class_name HouseSelectionPanel
extends Node2D

signal flip_pressed
signal front_pressed
signal back_pressed
signal z_typed(z: int)
signal delete_pressed

const UI_NAME: String = "Housing"
const ROOT: String = "HomeDecoration/Control/"
const Z_EDIT := Rect2(46, 19, 37, 14)

var _rect := Rect2()
var _bar: Control
var _name: String = ""
var _z_edit: LineEdit


func _ready() -> void:
	z_index = 200
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	_bar = Control.new()
	_bar.size = Vector2(103, 35)
	_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	for entry: Array in [["button:flip", flip_pressed], ["button:front", front_pressed],
			["button:back", back_pressed], ["button:delete", delete_pressed]]:
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + str(entry[0]))
		Hud.add_button_sounds(button)
		var emitted: Signal = entry[1]
		button.pressed.connect(func() -> void: emitted.emit())
		_bar.add_child(button)
	_z_edit = RoomChatLog.make_input(3)
	_z_edit.position = Z_EDIT.position + Vector2(2, -2)
	_z_edit.size = Z_EDIT.size + Vector2(0, 4)
	_z_edit.text_submitted.connect(func(typed: String) -> void:
		if typed.is_valid_int():
			z_typed.emit(int(typed)))
	_bar.add_child(_z_edit)


## Frames [param view] and shows its name and [param z].
func show_for(view: FurnitureView, z: int) -> void:
	_rect = view.get_rect()
	_name = view.item.item_name if view.item != null else ""
	if _bar != null:
		var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
		var offset: float = float(layout.get_value(ROOT + "controlPanelOffsetY", 17)) if layout != null else 17.0
		_bar.position = Vector2(floorf(_rect.get_center().x - _bar.size.x / 2.0), _rect.end.y + offset)
		_bar.queue_redraw()
		if not _z_edit.has_focus():
			_z_edit.text = str(z)
	queue_redraw()


func _draw() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var corners: Dictionary = {"nw": _rect.position, "ne": Vector2(_rect.end.x, _rect.position.y),
		"sw": Vector2(_rect.position.x, _rect.end.y), "se": _rect.end}
	for corner: String in corners:
		var piece: SpriteData = layout.get_canvas(ROOT + "selected/" + corner)
		if piece != null:
			draw_texture(piece.texture, Vector2(corners[corner]) - Vector2(piece.origin))


func _draw_bar() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var font: Font = Assets.ui_font(12)
	if layout == null or font == null:
		return
	var back: SpriteData = layout.get_canvas(ROOT + "backgrnd")
	if back != null:
		_bar.draw_texture(back.texture, Vector2.ZERO)
	var width: float = font.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	_bar.draw_string(font, Vector2(floorf((_bar.size.x - width) / 2.0), 2 + font.get_ascent(12)), _name,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	_bar.draw_rect(Z_EDIT, Color.WHITE)
	_bar.draw_rect(Z_EDIT, Color.BLACK, false, 1.0)
