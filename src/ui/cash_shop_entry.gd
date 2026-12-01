## One commodity in the Cash Shop's grid (login-and-channels.md "The Cash Shop window" 3; UI/CashShopUI.img/saleEntry,
## 235 × 87; live 2026-10-24_18-55-25): the back, the item's icon doubled at posIcon (12, 76) (its origin's base), the
## name at posName (90, 11) cut with "..." before the quantity "(n)" right-aligned at posQuantity (223, 11) (both Arial
## 12 black), the original price struck through right-aligned at posOriginalPrice (222, 36) when discounted, the price
## on the buy button (90, 55) 134 × 21 (centered), the discount label (discountRateBack at posDiscountRateLabel (86, 52)
## with "n%" at +posDiscountRateText (12, 1)), the tag (new / sale / hot / event by "Class") at (8, 6), the gender mark
## at (68, 68) for a gendered item, the cart check (62, 9) and the details button (10, 62) on packages. A selected entry
## shows the cyan frame (chkCoupon/checked at (−2, −2): live 2026-10-24_18-56-36, not its lt (−4, −3)). An empty cell
## shows "empty". Its scene (res://ui/<client>/CashShopEntry.tscn, made by [method build_extras]) holds the nodes;
## [method show_commodity] fills them.
class_name CashShopEntry
extends Control

signal buy_pressed(sn: int)
signal cart_toggled(sn: int)
signal detail_pressed(sn: int)
signal selected(sn: int)
## A double-click: the preview tries the item on (login-and-channels.md 7).
signal tried(sn: int)

const UI_NAME: String = "CashShopUI"
const SCENE_NAME: String = "CashShopEntry"
const ROOT: String = "saleEntry/"
## The selection frame's top-left (live; the data's chkCoupon/lt says (−4, −3)).
const FRAME_AT := Vector2(-2, -2)
const FONT_SIZE: int = 12
const PRICE_FORMAT: String = "%s MP"
const QUANTITY_FORMAT: String = "(%d)"
const DISCOUNT_FORMAT: String = "%d%%"
## The name's room: 134 px less the quantity's width (login-and-channels.md 7).
const NAME_ROOM: float = 134.0
## Live draws the cart check 2 px right of and 1 px below chkToCart/lt, and the strike 6 px below the text's top.
const CART_SHIFT := Vector2(2, 1)
const STRIKE_DROP: float = 6.0
## The discount rate's text: black 10 px, centered on posDiscountRateText (12, 1) (login-and-channels.md 7).
const RATE_SIZE: int = 10
const STRIKE_COLOR := Color.BLACK
const DISCOUNT_COLOR := Color.BLACK

## The commodity shown (0: an empty cell).
var sn: int = 0
## How many more the account may buy (−1: no limit); 0 disables the price button and hides the checks.
var buy_left: int = -1
var _item_id: int = 0
var _tips: Array[ItemToolTip] = []
var _tip_key: String = ""
## A package's own tooltip ([CashShopPackageTip]) while the mouse is over this entry.
var _package_tip: CashShopPackageTip
var in_cart: bool = false
var is_selected: bool = false


static func create() -> CashShopEntry:
	var entry := UiSceneBuilder.instantiate(SCENE_NAME) as CashShopEntry
	if entry != null:
		return entry
	entry = CashShopEntry.new()
	entry.build_extras()
	return entry


## Adds the entry's nodes (saved with its scene).
func build_extras() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	for piece: String in ["backgrnd", "empty"]:
		var rect: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + piece)
		rect.name = piece.capitalize()
		add_child(rect)
	size = (get_node(^"Backgrnd") as TextureRect).size
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(icon)
	for tag_name: String in CashShopData.TAGS.values():
		var tag: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "tag/" + tag_name)
		tag.name = "Tag_" + tag_name
		tag.position = -Vector2(layout.get_canvas(ROOT + "tag/" + tag_name).origin)
		add_child(tag)
	for gender: String in ["male", "female"]:
		var mark: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + gender)
		mark.name = gender.capitalize()
		mark.position = -Vector2(layout.get_canvas(ROOT + gender).origin)
		add_child(mark)
	add_child(_make_text("ItemName", Vector2(layout.get_vector(ROOT + "posName"))))
	var quantity: UiText = _make_text("Quantity", Vector2.ZERO)
	add_child(quantity)
	var original: UiText = _make_text("OriginalPrice", Vector2.ZERO)
	add_child(original)
	var strike := ColorRect.new()
	strike.name = "Strike"
	strike.color = STRIKE_COLOR
	strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strike)
	var buy: TextureButton = make_state_button(layout, ROOT + "btBuy")
	buy.name = "Buy"
	add_child(buy)
	var price: UiText = _make_text("Price", Vector2.ZERO)
	buy.add_child(price)
	var discount: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "discountRateBack")
	discount.name = "Discount"
	discount.position = Vector2(layout.get_vector(ROOT + "posDiscountRateLabel"))
	add_child(discount)
	var rate: UiText = _make_text("Rate", Vector2(layout.get_vector(ROOT + "posDiscountRateText")))
	rate.font = Assets.ui_font(RATE_SIZE)
	rate.font_size = RATE_SIZE
	rate.color = DISCOUNT_COLOR
	discount.add_child(rate)
	var detail: TextureButton = make_state_button(layout, ROOT + "btDetail")
	detail.name = "Detail"
	add_child(detail)
	var cart := TextureButton.new()
	cart.name = "Cart"
	cart.texture_normal = layout.get_canvas(ROOT + "chkToCart/unchecked").texture
	cart.position = Vector2(layout.get_vector(ROOT + "chkToCart/lt")) + CART_SHIFT
	add_child(cart)
	var buy_check := TextureRect.new()
	buy_check.name = "BuyCheck"
	buy_check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buy_check.position = Vector2(layout.get_vector(ROOT + "chkBuy/lt"))
	add_child(buy_check)
	var frame: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "chkCoupon/checked")
	frame.name = "Frame"
	frame.position = FRAME_AT
	add_child(frame)


func _ready() -> void:
	if not has_node(^"Buy"):
		return
	var buy: TextureButton = get_node(^"Buy")
	buy.pressed.connect(
		func() -> void:
			if sn != 0:
				buy_pressed.emit(sn),
	)
	var detail: TextureButton = get_node(^"Detail")
	detail.pressed.connect(
		func() -> void:
			if sn != 0:
				detail_pressed.emit(sn),
	)
	var cart: TextureButton = get_node(^"Cart")
	cart.pressed.connect(
		func() -> void:
			if sn != 0:
				cart_toggled.emit(sn),
	)
	mouse_exited.connect(
		func() -> void:
			_show_tip(false),
	)
	tree_exiting.connect(
		func() -> void:
			if _package_tip != null and is_instance_valid(_package_tip):
				_package_tip.queue_free(),
	)
	show_commodity(sn, { })


## Shows commodity [param new_sn] ([param commodity]: its catalog fields; an empty one shows the empty cell).
## [param detail]: the details button shows (packages and coupons); [param in_cart_tab]: no tag, and the check is the
## Cart's buy check.
func show_commodity(new_sn: int, commodity: Dictionary, detail: bool = false, in_cart_tab: bool = false) -> void:
	# Another commodity (a page turn under the mouse): its package tooltip goes.
	if new_sn != sn and _package_tip != null and is_instance_valid(_package_tip):
		_package_tip.queue_free()
		_package_tip = null
	sn = new_sn
	_item_id = int(commodity.get("ItemId", 0)) if sn != 0 else 0
	if not has_node(^"Buy"):
		return
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var filled: bool = sn != 0 and not commodity.is_empty()
	for node_name: String in [
		"Backgrnd",
		"Icon",
		"ItemName",
		"Quantity",
		"OriginalPrice",
		"Strike",
		"Buy",
		"Discount",
		"Detail",
		"Cart",
		"Male",
		"Female",
	]:
		(get_node(node_name) as CanvasItem).visible = filled
	(get_node(^"Empty") as CanvasItem).visible = not filled
	for tag_name: String in CashShopData.TAGS.values():
		(get_node("Tag_" + tag_name) as CanvasItem).visible = (
			filled and not in_cart_tab and CashShopData.TAGS.get(int(commodity.get("Class", -1)), "") == tag_name
		)
	(get_node(^"Frame") as CanvasItem).visible = filled and is_selected
	if not filled:
		return
	var item_id: int = int(commodity.get("ItemId", 0))
	var item: ItemData = Assets.item(item_id)
	var icon: TextureRect = get_node(^"Icon")
	var art: SpriteData = ItemSlot.get_icon(item_id)
	icon.texture = art.texture if art != null else null
	if art != null:
		icon.size = art.texture.get_size() * 2.0
		icon.position = Vector2(layout.get_vector(ROOT + "posIcon")) - Vector2(art.origin) * 2.0
	var gender: int = int(commodity.get("Gender", 2))
	(get_node(^"Male") as CanvasItem).visible = gender == 0
	(get_node(^"Female") as CanvasItem).visible = gender == 1
	var count: int = int(commodity.get("Count", 1))
	var quantity: UiText = get_node(^"Quantity")
	quantity.text = QUANTITY_FORMAT % count if count > 1 else ""
	var quantity_right: float = float(layout.get_vector(ROOT + "posQuantity").x)
	var quantity_width: float = _width(quantity)
	quantity.position = Vector2(quantity_right - quantity_width, layout.get_vector(ROOT + "posQuantity").y)
	var item_name: UiText = get_node(^"ItemName")
	var room: float = NAME_ROOM - (quantity_width if count > 1 else 0.0)
	item_name.text = TextFormat.cut_to_width_trimmed(
		item.item_name if item != null else "",
		item_name.font,
		FONT_SIZE,
		room,
	)
	var price: int = int(commodity.get("Price", 0))
	var original_price: int = int(commodity.get("originalPrice", price))
	var discounted: bool = int(commodity.get("discount", 0)) != 0 and original_price > price
	var original: UiText = get_node(^"OriginalPrice")
	original.text = PRICE_FORMAT % TextFormat.group_digits(original_price) if discounted else ""
	var original_at := Vector2(layout.get_vector(ROOT + "posOriginalPrice"))
	original.position = Vector2(original_at.x - _width(original), original_at.y)
	var strike: ColorRect = get_node(^"Strike")
	strike.visible = discounted
	strike.position = original.position + Vector2(0, STRIKE_DROP)
	strike.size = Vector2(_width(original), 1)
	var buy: TextureButton = get_node(^"Buy")
	var price_text: UiText = buy.get_node(^"Price")
	price_text.text = PRICE_FORMAT % TextFormat.group_digits(price)
	price_text.position = Vector2(floorf((buy.size.x - _width(price_text)) / 2.0), 3)
	var discount: Control = get_node(^"Discount")
	discount.visible = discounted
	if discounted:
		@warning_ignore("integer_division")
		var rate: int = (original_price - price) * 100 / original_price
		var rate_text: UiText = discount.get_node(^"Rate")
		rate_text.text = DISCOUNT_FORMAT % rate
		rate_text.position.x = float(layout.get_vector(ROOT + "posDiscountRateText").x) - floorf(
			_width(rate_text) / 2.0
		)
	(get_node(^"Detail") as CanvasItem).visible = detail
	var cart: TextureButton = get_node(^"Cart")
	# The detail button or the cart, never both (d4.c 0x141147187; live 18-55-25; audit P56-06).
	cart.visible = not in_cart_tab and not detail and buy_left != 0
	buy.disabled = buy_left == 0
	cart.texture_normal = layout.get_canvas(ROOT + ("chkToCart/checked" if in_cart else "chkToCart/unchecked")).texture
	var check: TextureRect = get_node(^"BuyCheck")
	check.visible = in_cart_tab and buy_left != 0
	check.texture = layout.get_canvas(ROOT + ("chkBuy/checked" if is_selected else "chkBuy/unchecked")).texture
	(get_node(^"Frame") as CanvasItem).visible = is_selected and not in_cart_tab


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_show_tip(true)
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and sn != 0:
		if click.double_click:
			tried.emit(sn)
		else:
			selected.emit(sn)
		accept_event()


## The item tooltip at the cursor + (0, 20), clamped to the stage (login-and-channels.md 7 "Hover"), or none.
func _show_tip(shown: bool) -> void:
	var host: Control = get_parent_control()
	while host != null and not host is CashShopStage:
		host = host.get_parent_control()
	if host == null:
		return
	var catalog: CashShopData = CashShopData.get_catalog()
	if shown and catalog != null and catalog.is_package(_item_id):
		# A package shows its contents (login-and-channels.md 7 "Package tooltip"), following the mouse.
		if _package_tip == null or not is_instance_valid(_package_tip):
			var available: Callable = host.get(&"get_available_at")
			_package_tip = CashShopPackageTip.show_package(catalog, sn, buy_left, int(available.call(sn)))
			host.add_child(_package_tip)
		LineToolTip.place(_package_tip, host)
		return
	if _package_tip != null and is_instance_valid(_package_tip):
		_package_tip.queue_free()
	_package_tip = null
	var sale: Dictionary = { ItemToolTip.SALE_KEY: true }
	if buy_left >= 0:
		sale[ItemToolTip.SALE_LIMIT_KEY] = buy_left
		var shop: CashShopData = CashShopData.get_catalog()
		if shop != null:
			sale[ItemToolTip.SALE_LIMIT_KIND_KEY] = CashShopRules.get_limit_kind(shop.commodities.get(sn, { }))
	var entry: Array = [_item_id, 1, sale] if shown and _item_id != 0 else []
	_tip_key = ItemToolTip.update_hover(
		host,
		_tips,
		_tip_key,
		"%d:%d" % [sn, _item_id] if not entry.is_empty() else "",
		entry,
		{ },
		null,
		false,
	)


static func _make_text(text_name: String, at: Vector2) -> UiText:
	var line := UiText.new()
	line.name = text_name
	line.font = Assets.ui_font(FONT_SIZE)
	line.font_size = FONT_SIZE
	line.color = Color.BLACK
	line.position = at
	line.size = Vector2(160, FONT_SIZE + 4)
	return line


## A button from a state group ("normal" / "pressed" / "disabled" / "mouseOver", each a one-frame animation), placed at
## −its origin.
static func make_state_button(layout: UiLayoutData, path: String) -> TextureButton:
	var button := TextureButton.new()
	# CW buttons take the keyboard focus only from code.
	button.focus_mode = Control.FOCUS_NONE
	var states: Dictionary = {
		"normal": "texture_normal",
		"pressed": "texture_pressed",
		"disabled": "texture_disabled",
		"mouseOver": "texture_hover",
	}
	for state: String in states:
		var frame: SpriteData = layout.get_canvas("%s/%s/0" % [path, state])
		if frame != null:
			button.set(states[state], frame.texture)
			if state == "normal":
				button.position = -Vector2(frame.origin)
				button.size = frame.texture.get_size()
	return button


static func _width(line: UiText) -> float:
	return TextFormat.text_width(line.font, line.text, line.font_size)
