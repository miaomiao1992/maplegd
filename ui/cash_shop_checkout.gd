## The Cash Shop's check-out dialog (login-and-channels.md "The Cash Shop window" 5; UI/CashShopUI.img/checkOut,
## 442 wide; live 2026-10-24_18-58-42): "backgrnd_t" (80), "backgrnd_c" tiled for each further row, "backgrnd_b" (180)
## with the tail. A row per commodity from entity_lt (2, 34), 41 + 4 apart: the select check (10, 14), the icon back
## (29, 3) with the icon at posIcon (35, 11), the name at posName (81, 3), the count box (93, 31)-(128, 46) between
## minus (79, 33) and plus (131, 33), the price right-aligned at posPrice (429, 35). The tail (from the bottom piece's
## top): "Final Cost" at (14, 20), the currency check and its label at (80, 21) / (105, 21) on leafPointBackgrnd (the
## clone's only currency, Maple Points: always checked), the total right-aligned at (429, 20), "Attention" (8, 43)
## and its text in (8, 59)-(429, 117), the question (9, 127), Buy (233, 154), Gift (301, 154; disabled: no gifting)
## and Cancel (369, 154). The texts are the live screenshot's (their StringPool ids aren't known). Its scene
## (res://ui/<client>/CashShopCheckout.tscn, made by [method build_extras]) holds one row, copied per commodity.
class_name CashShopCheckout
extends Control

## Buy pressed: commodity SN → quantity.
signal bought(counts: Dictionary)

const UI_NAME: String = "CashShopUI"
const SCENE_NAME: String = "CashShopCheckout"
const ROOT: String = "checkOut/"
const MAX_COUNT: int = 100
const FONT_SIZE: int = 12
const NAME_SIZE: int = 12
const PRICE_SIZE: int = 12
## The attention text: Arial 11 on 14 px lines (live).
const DESC_SIZE: int = 11
const DESC_LINE: int = 14
const FINAL_COST: String = "Final Cost"
const CURRENCY: String = "Maple Points"
const ATTENTION: String = "Attention"
const ATTENTION_TEXT: String = (
	"Purchasing virtual currency or a digital item only grants you a license to use the "
	+ "currency or item within MapleStory.\nFor the full license details, please check the Terms of Service and End "
	+ "User License Agreement."
)
const CONFIRM: String = "Are you sure you want to complete the purchase?"
const ATTENTION_COLOR := Color8(0x2B, 0x4E, 0x7A)
const TEXT_GRAY := Color8(0x8C, 0x8C, 0x8C)
const DRAG_HEIGHT: float = 20.0

var catalog: CashShopData
## The rows: SN → quantity, in order.
var counts: Dictionary = { }
var _grab: Variant = null


static func create() -> CashShopCheckout:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as CashShopCheckout
	var dialog := CashShopCheckout.new()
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
	var rows := Control.new()
	rows.name = "Rows"
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.position = Vector2(layout.get_vector(ROOT + "vector:entity_lt"))
	add_child(rows)
	rows.add_child(_make_row(layout))
	var tail := Control.new()
	tail.name = "Tail"
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tail)
	var currency_back: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "tail/canvas:leafPointBackgrnd")
	currency_back.position = -Vector2(layout.get_canvas(ROOT + "tail/canvas:leafPointBackgrnd").origin)
	tail.add_child(currency_back)
	tail.add_child(
		_text(
			"FinalCost",
			FINAL_COST,
			Vector2(layout.get_vector(ROOT + "tail/vector:posFinalCost")),
			NAME_SIZE,
			Color.WHITE,
		)
	)
	var check: TextureRect = _make_check(true)
	check.position = Vector2(layout.get_vector(ROOT + "tail/check:leafPoint/lt"))
	tail.add_child(check)
	tail.add_child(
		_text(
			"Currency",
			CURRENCY,
			Vector2(layout.get_vector(ROOT + "tail/vector:posLeafPoint")),
			NAME_SIZE,
			Color.WHITE,
		)
	)
	var total: UiText = _text("Total", "", Vector2.ZERO, PRICE_SIZE, Color.WHITE)
	total.align_right = true
	total.size = Vector2(200, PRICE_SIZE + 4)
	total.position = Vector2(layout.get_vector(ROOT + "tail/vector:posTotalPrice")) - Vector2(total.size.x, 0)
	tail.add_child(total)
	tail.add_child(
		_text(
			"Attention",
			ATTENTION,
			Vector2(layout.get_vector(ROOT + "tail/vector:posAttentionTitle")),
			NAME_SIZE,
			ATTENTION_COLOR,
		)
	)
	var desc_lt := Vector2(layout.get_vector(ROOT + "tail/vector:posAttentionDesc_lt"))
	var desc_rb := Vector2(layout.get_vector(ROOT + "tail/vector:posAttentionDesc_rb"))
	var desc := Label.new()
	desc.name = "AttentionText"
	desc.text = ATTENTION_TEXT
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	desc.position = desc_lt
	desc.size = desc_rb - desc_lt
	var desc_font: Font = Assets.ui_font(DESC_SIZE)
	desc.add_theme_font_override(&"font", desc_font)
	desc.add_theme_font_size_override(&"font_size", DESC_SIZE)
	if desc_font != null:
		desc.add_theme_constant_override(&"line_spacing", DESC_LINE - int(desc_font.get_height(DESC_SIZE)))
	desc.add_theme_color_override(&"font_color", TEXT_GRAY)
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tail.add_child(desc)
	tail.add_child(
		_text(
			"Confirm",
			CONFIRM,
			Vector2(layout.get_vector(ROOT + "tail/vector:posConfirmMsg")),
			NAME_SIZE,
			Color.BLACK,
		)
	)
	for button_name: String in ["buy", "gift", "cancel"]:
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + "tail/button:" + button_name)
		button.name = button_name.capitalize()
		tail.add_child(button)
	(tail.get_node(^"Gift") as TextureButton).disabled = true


func _ready() -> void:
	if not has_node(^"Tail"):
		return
	var tail: Control = get_node(^"Tail")
	var buy: TextureButton = tail.get_node(^"Buy")
	Hud.add_button_sounds(buy)
	buy.pressed.connect(
		func() -> void:
			var chosen: Dictionary = { }
			for row: Node in get_node(^"Rows").get_children():
				if row.get_meta(&"sn", 0) != 0 and bool(row.get_meta(&"checked", true)):
					chosen[int(row.get_meta(&"sn"))] = int(counts.get(int(row.get_meta(&"sn")), 1))
			queue_free()
			if not chosen.is_empty():
				bought.emit(chosen),
	)
	var cancel: TextureButton = tail.get_node(^"Cancel")
	Hud.add_button_sounds(cancel)
	cancel.pressed.connect(queue_free)


## Shows [param sns] (each bought once at first).
func show_items(sns: Array[int]) -> void:
	catalog = ServerCashShop.get_catalog()
	counts.clear()
	for sn: int in sns:
		counts[sn] = 1
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var rows: Control = get_node(^"Rows")
	var template: Control = rows.get_child(0)
	for index: int in range(rows.get_child_count() - 1, 0, -1):
		rows.get_child(index).queue_free()
	var pitch: float = float(layout.get_value(ROOT + "entity/h", 41)) + float(
		layout.get_value(ROOT + "entity/margin", 4)
	)
	for index: int in sns.size():
		var row: Control = template if index == 0 else template.duplicate()
		if index > 0:
			rows.add_child(row)
		row.position = Vector2(0, pitch * index)
		_fill_row(row, sns[index])
	var top: TextureRect = get_node(^"Top")
	var middle: TiledTextureRect = get_node(^"Middle")
	var bottom: TextureRect = get_node(^"Bottom")
	middle.position = Vector2(0, top.size.y)
	middle.size = Vector2(top.size.x, pitch * maxi(sns.size() - 1, 0))
	bottom.position = Vector2(0, top.size.y + middle.size.y)
	(get_node(^"Tail") as Control).position = bottom.position
	size = Vector2(top.size.x, bottom.position.y + bottom.size.y)
	_show_total()


func _fill_row(row: Control, sn: int) -> void:
	row.set_meta(&"sn", sn)
	row.set_meta(&"checked", true)
	var commodity: Dictionary = catalog.commodities.get(sn, { })
	var item_id: int = int(commodity.get("ItemId", 0))
	var item: ItemData = Assets.item(item_id)
	(row.get_node(^"ItemName") as UiText).text = item.item_name if item != null else ""
	var icon: TextureRect = row.get_node(^"Icon")
	var art: SpriteData = ItemSlot.get_icon(item_id)
	icon.texture = art.texture if art != null else null
	if art != null:
		icon.size = art.texture.get_size()
		icon.position = Vector2(Assets.ui_layout(UI_NAME).get_vector(ROOT + "entity/posIcon")) + ItemSlot.ICON_BASE - Vector2(
			art.origin
		)
	var minus: TextureButton = row.get_node(^"Minus")
	var plus: TextureButton = row.get_node(^"Plus")
	for connection: Dictionary in minus.pressed.get_connections():
		minus.pressed.disconnect(connection["callable"])
	for connection: Dictionary in plus.pressed.get_connections():
		plus.pressed.disconnect(connection["callable"])
	minus.pressed.connect(
		func() -> void:
			_change(row, sn, -1),
	)
	plus.pressed.connect(
		func() -> void:
			_change(row, sn, 1),
	)
	_show_row(row, sn)


func _change(row: Control, sn: int, step: int) -> void:
	counts[sn] = clampi(int(counts.get(sn, 1)) + step, 1, MAX_COUNT)
	_show_row(row, sn)
	_show_total()


func _show_row(row: Control, sn: int) -> void:
	var commodity: Dictionary = catalog.commodities.get(sn, { })
	var count: int = int(counts.get(sn, 1))
	(row.get_node(^"Count") as UiText).text = str(count)
	var price: UiText = row.get_node(^"Price")
	price.text = CashShopEntry.PRICE_FORMAT % CashShopEntry.format_points(int(commodity.get("Price", 0)) * count)


func _show_total() -> void:
	var total: int = 0
	for sn: Variant in counts:
		total += int((catalog.commodities.get(sn, { }) as Dictionary).get("Price", 0)) * int(counts[sn])
	var tail: Control = get_node(^"Tail")
	(tail.get_node(^"Total") as UiText).text = CashShopEntry.PRICE_FORMAT % CashShopEntry.format_points(total)


## The total of the rows (points).
func get_total() -> int:
	var total: int = 0
	for sn: Variant in counts:
		total += int((catalog.commodities.get(sn, { }) as Dictionary).get("Price", 0)) * int(counts[sn])
	return total


func _make_row(layout: UiLayoutData) -> Control:
	var row := Control.new()
	row.name = "Row0"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var check: TextureRect = _make_check(true)
	check.position = Vector2(layout.get_vector(ROOT + "entity/chkSelect/lt"))
	row.add_child(check)
	var icon_back: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "entity/iconBackgrnd")
	icon_back.position = -Vector2(layout.get_canvas(ROOT + "entity/iconBackgrnd").origin)
	row.add_child(icon_back)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	row.add_child(_text("ItemName", "", Vector2(layout.get_vector(ROOT + "entity/posName")), NAME_SIZE, Color.WHITE))
	var count_lt := Vector2(layout.get_vector(ROOT + "entity/editCount/lt"))
	var count_rb := Vector2(layout.get_vector(ROOT + "entity/editCount/rb"))
	var box := ColorRect.new()
	box.color = Color.WHITE
	box.position = count_lt
	box.size = count_rb - count_lt
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(box)
	var count: UiText = _text("Count", "1", count_lt + Vector2(14, 0), NAME_SIZE, Color.BLACK)
	row.add_child(count)
	for button_name: String in ["btMinus", "btPlus"]:
		var button: TextureButton = CashShopEntry._make_state_button(layout, ROOT + "entity/" + button_name)
		button.name = button_name.trim_prefix("bt")
		row.add_child(button)
	var price: UiText = _text("Price", "", Vector2.ZERO, PRICE_SIZE, Color.WHITE)
	price.align_right = true
	price.size = Vector2(200, PRICE_SIZE + 4)
	price.position = Vector2(layout.get_vector(ROOT + "entity/posPrice")) - Vector2(price.size.x, 0)
	row.add_child(price)
	return row


## A checkbox (UI/Basic.img CheckBox/0: frame 1 checked, 0 not; M).
static func _make_check(checked: bool) -> TextureRect:
	var check := TextureRect.new()
	check.name = "Check"
	check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	var art: SpriteData = basic.get_canvas("CheckBox/0/%d" % (1 if checked else 0)) if basic != null else null
	check.texture = art.texture if art != null else null
	return check


static func _text(text_name: String, text: String, at: Vector2, font_size: int, color: Color) -> UiText:
	var line := UiText.new()
	line.name = text_name
	line.font = Assets.ui_font(font_size)
	line.font_size = font_size
	line.color = color
	line.text = text
	line.position = at
	line.size = Vector2(360, font_size + 4)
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
