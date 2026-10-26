## The edit mode's selection panel (decomp/spec/housing.md 18; UI/Housing.img/HomeDecoration/Control): the "selected"
## 9-slice frame around the piece's rect and, controlPanelOffsetY 17 under it, the 103 × 35 bar centered under the
## piece with the item's name (Arial 12 white, centered at the top) and the row at y 20: flip (4), front ▲ (19), back
## ▼ (32), the z edit (46–83; 0-100) and delete ✕ (87) (the art's origins; the live screenshot 18-45-33). Its scene
## (res://ui/<client>/HouseSelectionPanel.tscn, made by [method build_extras]) holds the frame (its tinted center,
## four edges stretched along the rect and four corners) and the bar (art, name, the z box and its border, the
## buttons and the z edit); [method show_for] places them.
class_name HouseSelectionPanel
extends Control

signal flip_pressed
signal front_pressed
signal back_pressed
signal z_typed(z: int)
signal delete_pressed

const UI_NAME: String = "Housing"
const SCENE_NAME: String = "HouseSelectionPanel"
const ROOT: String = "HomeDecoration/Control/"
const Z_EDIT := Rect2(46, 19, 37, 14)
## The z edit's place against its box, which puts its digits where live draws them.
const Z_TEXT_SHIFT := Vector2(1, 0)
const BAR_SIZE := Vector2(103, 35)
const FONT_SIZE: int = 12
const NAME_TOP: float = 2.0
const Z_LIMIT: int = 3
const CORNERS: Array[String] = ["nw", "ne", "sw", "se"]
## The frame's stretched pieces: the 1 × 1 center over the rect, the 1-px-long edges along its sides.
const STRETCHED: Array[String] = ["c", "n", "s", "w", "e"]
const BUTTON_NAMES: Array[String] = ["flip", "front", "back", "delete"]
const BAR: NodePath = ^"Bar"
const NAME: NodePath = ^"Bar/Name"
const Z_INPUT: NodePath = ^"Bar/ZEdit"

var _rect := Rect2()
var _z_edit: LineEdit


static func create() -> HouseSelectionPanel:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as HouseSelectionPanel
	var panel := HouseSelectionPanel.new()
	panel.build_extras()
	return panel


## Adds the panel's nodes (saved with its scene): the frame's corners and the bar with its art, name, z box and
## border, buttons and z edit.
func build_extras() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 200
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	for piece_name: String in STRETCHED:
		var stretched: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "selected/" + piece_name)
		stretched.name = piece_name.to_upper()
		stretched.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stretched.stretch_mode = TextureRect.STRETCH_SCALE
		add_child(stretched)
	for corner: String in CORNERS:
		var piece: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "selected/" + corner)
		piece.name = corner.to_upper()
		add_child(piece)
	var bar := Control.new()
	bar.name = String(BAR)
	bar.size = BAR_SIZE
	add_child(bar)
	var back: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	back.name = "Background"
	bar.add_child(back)
	var item_name := UiText.new()
	item_name.name = String(NAME).get_file()
	item_name.font = Assets.ui_font(FONT_SIZE)
	item_name.font_size = FONT_SIZE
	item_name.color = Color.WHITE
	item_name.position.y = NAME_TOP
	bar.add_child(item_name)
	var box := ColorRect.new()
	box.name = "ZBox"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.color = Color.WHITE
	box.position = Z_EDIT.position
	box.size = Z_EDIT.size
	bar.add_child(box)
	var border := ReferenceRect.new()
	border.name = "ZBorder"
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border.editor_only = false
	border.border_color = Color.BLACK
	border.border_width = 1.0
	border.position = Z_EDIT.position
	border.size = Z_EDIT.size
	bar.add_child(border)
	for button_name: String in BUTTON_NAMES:
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:" + button_name)
		button.name = button_name
		bar.add_child(button)
	var edit: LineEdit = RoomChatLog.make_plain_input(Z_LIMIT)
	edit.name = String(Z_INPUT).get_file()
	# The digits 3 px right of the box's border and 4 px below it (live 18-45-33).
	edit.position = Z_EDIT.position + Z_TEXT_SHIFT
	edit.size = Z_EDIT.size
	bar.add_child(edit)


func _ready() -> void:
	if not has_node(Z_INPUT):
		return
	var emitted: Array[Signal] = [flip_pressed, front_pressed, back_pressed, delete_pressed]
	for index: int in BUTTON_NAMES.size():
		var button: TextureButton = get_node(BAR).get_node(BUTTON_NAMES[index])
		Hud.add_button_sounds(button)
		var pressed_signal: Signal = emitted[index]
		button.pressed.connect(
			func() -> void:
				pressed_signal.emit(),
		)
	_z_edit = get_node(Z_INPUT)
	LoginArt.ascii_only(_z_edit)
	_z_edit.text_submitted.connect(
		func(typed: String) -> void:
			if typed.is_valid_int():
				z_typed.emit(int(typed)),
	)
	_place_corners()


## Frames [param view] and shows its name and [param z].
func show_for(view: FurnitureView, z: int) -> void:
	_rect = view.get_rect()
	var bar: Control = get_node_or_null(BAR)
	if bar == null:
		return
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var offset: float = float(layout.get_value(ROOT + "controlPanelOffsetY", 17)) if layout != null else 17.0
	bar.position = Vector2(floorf(_rect.get_center().x - bar.size.x / 2.0), _rect.end.y + offset)
	var item_name: UiText = get_node(NAME)
	item_name.text = view.item.item_name if view.item != null else ""
	if item_name.font != null:
		var width: float = item_name.font.get_string_size(item_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		item_name.position.x = floorf((bar.size.x - width) / 2.0)
	var edit: LineEdit = get_node(Z_INPUT)
	if not edit.has_focus():
		edit.text = str(z)
	_place_corners()


## The "selected" frame: the corners at the rect's corners and the edges along its sides (each at −origin), the
## center over the rect.
func _place_corners() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var spans: Dictionary[String, Rect2] = {
		"c": _rect,
		"n": Rect2(_rect.position, Vector2(_rect.size.x, 0)),
		"s": Rect2(Vector2(_rect.position.x, _rect.end.y), Vector2(_rect.size.x, 0)),
		"w": Rect2(_rect.position, Vector2(0, _rect.size.y)),
		"e": Rect2(Vector2(_rect.end.x, _rect.position.y), Vector2(0, _rect.size.y)),
	}
	for piece_name: String in STRETCHED:
		var art: SpriteData = layout.get_canvas(ROOT + "selected/" + piece_name)
		var stretched: TextureRect = get_node_or_null(piece_name.to_upper())
		if art == null or stretched == null:
			continue
		var span: Rect2 = spans[piece_name]
		var art_size: Vector2 = art.texture.get_size()
		stretched.position = span.position - Vector2(art.origin)
		stretched.size = Vector2(maxf(span.size.x, art_size.x), maxf(span.size.y, art_size.y))
	var points: Array[Vector2] = [
		_rect.position,
		Vector2(_rect.end.x, _rect.position.y),
		Vector2(_rect.position.x, _rect.end.y),
		_rect.end,
	]
	for index: int in CORNERS.size():
		var piece: SpriteData = layout.get_canvas(ROOT + "selected/" + CORNERS[index])
		var rect: TextureRect = get_node_or_null(CORNERS[index].to_upper())
		if piece != null and rect != null:
			rect.position = points[index] - Vector2(piece.origin)
