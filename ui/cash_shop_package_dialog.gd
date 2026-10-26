## The Cash Shop's package detail (login-and-channels.md "The Cash Shop window" 7; UI/CashShopUI.img/packageDetail,
## 398 wide; live 2026-10-24_19-00-38): "backgrnd_t" (118), "backgrnd_c" tiled for the rows, "backgrnd_b" (17); the
## package's icon doubled with its base at icon (17, 97), its name at packageName (96, 47) (Arial 14 bold white) and
## "%d Items" (SP 6004) at entityCount (96, 66) (Arial 12 white); a row per commodity in two columns, 188 × 41 at
## (10 + 192 × (i % 2), 118 + 45 × (i / 2)): its back, the icon with its base at (4, 37) and "name x%d" at (43, 2)
## (Arial 12 black, wrapped at 140); "button:close" (379, 6) closes it, a hover shows the item's tooltip. Its scene
## (res://ui/<client>/CashShopPackageDialog.tscn, made by [method build_extras]) holds one row, copied per item.
class_name CashShopPackageDialog
extends Control

const UI_NAME: String = "CashShopUI"
const SCENE_NAME: String = "CashShopPackageDialog"
const ROOT: String = "packageDetail/"
const COLUMN_STEP: float = 192.0
const NAME_SIZE: int = 14
const FONT_SIZE: int = 12
const NAME_WRAP: float = 140.0
const ITEMS: String = "%d Items"
const ROW_NAME: String = "%s x%d"
const DRAG_HEIGHT: float = 20.0
## A row's hover box (the entity's 188 × 41).
const ROW_SIZE := Vector2(188, 41)

var _grab: Variant = null
var _tips: Array[ItemToolTip] = []
var _tip_key: String = ""


static func create() -> CashShopPackageDialog:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as CashShopPackageDialog
	var dialog := CashShopPackageDialog.new()
	dialog.build_extras()
	return dialog


func build_extras() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var top: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd_t")
	top.name = "Top"
	add_child(top)
	var middle: TiledTextureRect = UiSceneBuilder.make_tiled_canvas(layout, ROOT + "backgrnd_c")
	middle.name = "Middle"
	add_child(middle)
	var bottom: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd_b")
	bottom.name = "Bottom"
	add_child(bottom)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon)
	add_child(
		_text("PackageName", Vector2(layout.get_vector(ROOT + "vector:packageName")), NAME_SIZE, Color.WHITE, true)
	)
	add_child(_text("Count", Vector2(layout.get_vector(ROOT + "vector:entityCount")), FONT_SIZE, Color.WHITE))
	var rows := Control.new()
	rows.name = "Rows"
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rows)
	var row := Control.new()
	row.name = "Row0"
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var back: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "entity/backgrnd")
	back.name = "Back"
	row.add_child(back)
	row.size = back.size
	var row_icon := TextureRect.new()
	row_icon.name = "Icon"
	row_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(row_icon)
	var row_name := Label.new()
	row_name.name = "ItemName"
	row_name.autowrap_mode = TextServer.AUTOWRAP_WORD
	row_name.position = Vector2(layout.get_vector(ROOT + "entity/name"))
	row_name.size = Vector2(NAME_WRAP, back.size.y)
	row_name.add_theme_font_override(&"font", Assets.ui_font(FONT_SIZE))
	row_name.add_theme_font_size_override(&"font_size", FONT_SIZE)
	row_name.add_theme_color_override(&"font_color", Color.BLACK)
	row_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(row_name)
	rows.add_child(row)
	var close: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "button:close")
	close.name = "Close"
	add_child(close)


func _ready() -> void:
	mouse_exited.connect(_update_tip.bind(Vector2(-1, -1)))
	tree_exiting.connect(_update_tip.bind(Vector2(-1, -1)))
	var close: TextureButton = get_node_or_null(^"Close")
	if close == null:
		return
	Hud.add_button_sounds(close)
	close.pressed.connect(queue_free)


## Shows package [param item_id]: its commodities from [param catalog].
func show_package(item_id: int, catalog: CashShopData) -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var item: ItemData = Assets.item(item_id)
	(get_node(^"PackageName") as UiText).text = item.item_name if item != null else ""
	var sns: Array = catalog.packages.get(item_id, [])
	(get_node(^"Count") as UiText).text = ITEMS % sns.size()
	var icon: TextureRect = get_node(^"Icon")
	var art: SpriteData = ItemSlot.get_icon(item_id)
	if art != null:
		icon.texture = art.texture
		icon.size = art.texture.get_size() * 2.0
		icon.position = Vector2(layout.get_vector(ROOT + "vector:icon")) - Vector2(art.origin) * 2.0
	var rows: Control = get_node(^"Rows")
	var template: Control = rows.get_child(0)
	var top: TextureRect = get_node(^"Top")
	var pitch: float = float(layout.get_value(ROOT + "entity/h", 41)) + float(
		layout.get_value(ROOT + "entity/margin", 4)
	)
	var left: float = float(layout.get_vector(ROOT + "vector:entity_offset").x)
	for index: int in sns.size():
		var row: Control = template if index == 0 else template.duplicate()
		if index > 0:
			rows.add_child(row)
		@warning_ignore("integer_division")
		row.position = Vector2(left + COLUMN_STEP * (index % 2), top.size.y + pitch * (index / 2))
		var commodity: Dictionary = catalog.commodities.get(int(sns[index]), { })
		var row_item_id: int = int(commodity.get("ItemId", 0))
		var row_item: ItemData = Assets.item(row_item_id)
		row.set_meta(&"item_id", row_item_id)
		(row.get_node(^"ItemName") as Label).text = ROW_NAME % [
			row_item.item_name if row_item != null else "",
			int(commodity.get("Count", 1)),
		]
		var row_icon: TextureRect = row.get_node(^"Icon")
		var row_art: SpriteData = ItemSlot.get_icon(row_item_id)
		row_icon.texture = row_art.texture if row_art != null else null
		if row_art != null:
			row_icon.size = row_art.texture.get_size()
			row_icon.position = Vector2(layout.get_vector(ROOT + "entity/icon")) - Vector2(row_art.origin)
	@warning_ignore("integer_division")
	var row_count: int = (sns.size() + 1) / 2
	var middle: TiledTextureRect = get_node(^"Middle")
	var bottom: TextureRect = get_node(^"Bottom")
	middle.position = Vector2(0, top.size.y)
	middle.size = Vector2(top.size.x, pitch * row_count)
	bottom.position = Vector2(0, middle.position.y + middle.size.y)
	size = Vector2(top.size.x, bottom.position.y + bottom.size.y)


static func _text(text_name: String, at: Vector2, font_size: int, color: Color, bold: bool = false) -> UiText:
	var line := UiText.new()
	line.name = text_name
	line.font = Assets.ui_font(font_size, bold)
	line.font_size = font_size
	line.color = color
	line.position = at
	line.size = Vector2(280, font_size + 4)
	return line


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
	if motion != null:
		_update_tip(motion.position)


## The hovered row's item tooltip (the sale entry's, with its trade line), none off the rows.
func _update_tip(at: Vector2) -> void:
	var item_id: int = 0
	for row: Node in get_node(^"Rows").get_children():
		var control := row as Control
		if control != null and control.visible and Rect2(control.position, ROW_SIZE).has_point(at):
			item_id = int(control.get_meta(&"item_id", 0))
	var host: Control = get_parent_control()
	if host == null:
		return
	var entry: Array = [item_id, 1, { ItemToolTip.SALE_KEY: true }] if item_id != 0 else []
	_tip_key = ItemToolTip.update_hover(
		host,
		_tips,
		_tip_key,
		str(item_id) if item_id != 0 else "",
		entry,
		{ },
		null,
		false,
	)
