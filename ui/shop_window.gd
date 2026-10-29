## The NPC shop window (decomp/spec/ui-drawing.md "Shop", ui-windows.md "Shop", npcs.md "Shops"; UI/UIShop.img/Shop),
## on its scene (res://ui/<client>/UIShop.tscn): the image's background and meso box, plus what
## [method build_extras] adds (Buy, Sell and Exit, a Recharge button per sell row, the two scroll bars). The rows are
## drawn by the script: six per pane, 40 px apart from y = 128. The NPC's goods on the left (icon at (9, y + 34), the
## name in Arial 12 at (50, y + 2) cut to 155 px, the meso icon at (50, y + 20) and "1,234 Mesos" at (65, y + 20)),
## the character's items of the chosen tab on the right (icon at (239, y + 34), count at (237, y + 20) for non-equips,
## name at (280, y + 2), the sell price at (295, y + 20), "Recharge: n" ending at x = 433 for stars and bullets). A
## selected row has the "select" bar under it ((44, y) / (274, y)) and white text, the others #333333. The meso box
## shows the character's mesos in Tahoma 11 #333333 ending at x = 449, y = 66. Buy: equipment and single items ask
## "Are you sure you want to buy it?" (SP 1181), stacks "How many are you willing to buy?" (SP 1187, up to a stack);
## Sell: SP 1188 / SP 1189 likewise; Recharge: SP 1206. One request at a time, until the server's result.
## The NPC loops its stand animation at (55, 76) facing right, the character stands at (289, 76) facing left
## (ui-drawing.md "Shop behavior"). Double-click buys / sells; the wheel scrolls the pane under the cursor; the
## window drags by y < 64. After a sale a "Buy Back" tab (x 64) lists the stacks sold this session, each with its
## count and what it paid, bought back at that price after "Are you sure you want to buy it?" (live 2026-10-22).
class_name ShopWindow
extends MapleWindow

signal buy_requested(index: int, item_id: int, quantity: int)
signal sell_requested(tab: int, slot: int, item_id: int, quantity: int)
signal recharge_requested(slot: int)
signal buy_back_requested(index: int)
signal close_requested
signal notice_wanted(text: String)
## A yes / no question: [param on_yes] runs on Yes.
signal confirm_wanted(text: String, on_yes: Callable)
signal number_wanted(prompt: String, default: int, low: int, high: int, on_value: Callable)

const UI_NAME: String = "UIShop"
const ROOT: String = "Shop"
## Pieces the image shows that the script draws itself (or that CW leaves unused).
const SHOWN: Array[String] = ["backgrnd", "mesoBox"]
const ROWS: int = 6
const ROW_TOP: int = 128
const ROW_PITCH: int = 40
const ROW_HEIGHT: int = 35
const BUY_LEFT: int = 7
const BUY_RIGHT: int = 205
const SELL_LEFT: int = 237
## The mouse wheel scrolls the buy pane left of this x, the sell pane from it (Phase 3 audit SHP-06).
const WHEEL_SPLIT_X: int = 227
const SELL_RIGHT: int = 435
const BUY_SELECT_X: int = 44
const SELL_SELECT_X: int = 274
const BUY_ICON_X: int = 9
const SELL_ICON_X: int = 239
const BUY_NAME_X: int = 50
const SELL_NAME_X: int = 280
const BUY_PRICE_X: int = 65
const SELL_PRICE_X: int = 295
const SELL_COUNT_X: int = 237
const NAME_WIDTH: int = 155
const RECHARGE_RIGHT: int = 433
const RECHARGE_BUTTON_X: int = 405
const MESO_RIGHT: int = 449
const MESO_TOP: int = 66
const SCROLL_TOP: int = 128
const BUY_SCROLL_X: int = 212
const SELL_SCROLL_X: int = 443
const SCROLL_LENGTH: int = 235
const SCROLL_PIECES: String = "VScr4"
## Sell tabs (Equip, Use, Set-up, Etc) at y = 96.
const SELL_TABS: Array[ItemData.Tab] = [ItemData.Tab.EQUIP, ItemData.Tab.USE, ItemData.Tab.SETUP, ItemData.Tab.ETC]
const SELL_TAB_X: Array[int] = [237, 281, 325, 369]
const TAB_TOP: int = 96
const TAB_SIZE := Vector2(44, 20)
## Buy tabs: All and Buy Back (tabs 1-3 aren't created), each 57 wide.
const BUY_TAB_ALL: int = 0
const BUY_TAB_BACK: int = 4
const BUY_TAB_SIZE := Vector2(57, 21)
const NORMAL_COLOR := Color8(0x33, 0x33, 0x33)
const SELECTED_COLOR := Color.WHITE
## A row the character can't buy for its citizenship (ui-drawing.md shop "Locked row"): the icon darkened by
## disabledBack, the "no" mark (not an active citizen of the town) or the lock (grade too low) over it at (7, rowY),
## and its name and price in these.
const LOCKED_COLOR := Color8(0x9A, 0xA9, 0xB5)
const LOCKED_SELECTED_COLOR := Color8(0xF7, 0xC0, 0x6E)
const FONT_SIZE: int = 12
const MESO_FONT_SIZE: int = 11
const MESOS_SUFFIX: String = " Mesos"
const RECHARGE_TEXT: String = "Recharge: %d"
const BUY_CONFIRM: String = "Are you sure you want to buy it?"
const BUY_COUNT: String = "How many are you willing to buy?"
const SELL_CONFIRM: String = "Are you sure you want to sell it?"
const SELL_COUNT: String = "How many are you willing to sell?"
const RECHARGE_CONFIRM: String = "Are you sure you want to recharge it?"
const NO_MESOS: String = "You don't have enough Mesos."
## Citizenship (characters.md "Citizenship" 7; SP 6074 / 6075): a row needing another town or a higher grade.
const NEEDS_TOWN: String = "%s citizenship required."
const NEEDS_GRADE: String = "You need to be Citizenship Grade %s or higher to purchase this item."
## A discounted price: the original struck through in #FF2020 (1 px at y + 27), the arrow at 70 + w, the new price
## 5 px after it (ui-drawing.md "Shop").
const STRIKE_COLOR := Color8(0xFF, 0x20, 0x20)
const STRIKE_DROP: int = 7
const ARROW_GAP: int = 5
const LOCK_X: int = 7
## SP 1207: selling a one-of-a-kind item.
const ONE_OF_A_KIND_SALE: String = "One-of-a-kind items cannot be \nrepurchased when sold."
## Result messages by code (npcs.md "Shops" 8).
const RESULT_TEXTS: Dictionary[int, String] = {
	1: "The vendor doesn't have enough in stock.",
	11: "The vendor doesn't have enough in stock.",
	2: NO_MESOS,
	17: NO_MESOS,
	7: "That item cannot be purchased right now.",
	9: "Please check if your inventory is full or not.",
	13: "You can't sell that item right now. You already have too many mesos on you.",
	20: "You need more items",
	21: "You must be under lv.%d to purchase this item",
	22: "You must be over lv.%d to purchase this item",
	23: "You can no longer purchase this item.",
	26: "Shop restocked.\r\nPlease close and reopen the window.",
}
const UNKNOWN_ERROR: String = "An unknown error prevented\r\nthe trade from completing."
const SILENT_CODES: Array[int] = [0, 10, 16]
## The window drags by its top strip.
const DRAG_HEIGHT: float = 64.0
## Where the NPC and the character stand in the top boxes; NPC 614 (the 24 Hr Mobile Store) plays "shop".
const NPC_AT := Vector2(55, 76)
const AVATAR_AT := Vector2(289, 76)
const SHOP_ACTION_NPC: int = 614

@export var layout: UiLayoutData
## The shop's NPC, goods and buy-back rows (from SHOP_OPEN).
var npc_id: int = 0
var goods: Array = []
## The citizenship town whose background the shop shows (0 for none).
var town_background: int = 0
var buy_back: Array = []
## The character's inventory (tab → slot → entry) and stats (its mesos), read live.
var inventory: Dictionary[int, Dictionary]
var stats: CharacterStats
## Where item tooltips go (the HUD's popup layer).
var tool_tip_layer: Control
## The character's look, for the figure in the top box.
var avatar_parts: Array[AvatarPartData] = []

var _sell_tab: int = 0
## The buy pane's tab: All (0) or Buy Back (4).
var _buy_tab: int = 0
var _buy_selected: int = -1
var _sell_selected: int = -1
var _pending: bool = false
## Double-clicks (CW's 500 ms, same row).
var _clicks := DoubleClick.new()
## The overlay the script draws on: above the image's pieces, below the buttons and scroll bars.
var _canvas := Control.new()
var _tool_tips: Array[ItemToolTip] = []
var _tool_tip_key: String = ""

var _repaint_queued: bool = false


func _init() -> void:
	drag_height = DRAG_HEIGHT


## Makes the layer's nodes again at the end of the frame (once, however many changes).
func _queue_repaint() -> void:
	if not _repaint_queued:
		_repaint_queued = true
		_add_content.call_deferred()


static func create() -> ShopWindow:
	var window := UiSceneBuilder.instantiate(UI_NAME) as ShopWindow
	if window != null:
		return window
	window = ShopWindow.new()
	window.layout = Assets.ui_layout(UI_NAME)
	if window.layout != null:
		UiSceneBuilder.build(window.layout, window)
		window.build_extras()
	return window


## Adds the nodes the image doesn't have: Buy, Sell and Exit, a Recharge button per sell row, the two scroll
## bars and the tab strips ("BuyTabs/Tab0" and "Tab4" (buy back), "SellTabs/Tab0".."Tab3"); the image's other
## pieces (bars, icons, button states) are hidden, drawn by the script.
func build_extras() -> void:
	var group: Node = get_node_or_null(ROOT)
	for child: Node in group.get_children() if group != null else []:
		if String(child.name) not in SHOWN:
			(child as CanvasItem).visible = false
	var background: SpriteData = layout.get_canvas(ROOT + "/backgrnd")
	if background != null:
		size = background.texture.get_size()
	for button: Array in [["Buy", "BtBuy"], ["Sell", "BtSell"], ["Exit", "BtExit"]]:
		var node: TextureButton = UiSceneBuilder.make_state_button(layout, "%s/%s" % [ROOT, button[1]])
		node.name = button[0]
		node.position = -Vector2(_first_origin("%s/%s/normal" % [ROOT, button[1]]))
		add_child(node)
	for row: int in ROWS:
		var recharge: TextureButton = UiSceneBuilder.make_state_button(layout, ROOT + "/BtRecharge")
		recharge.name = "Recharge%d" % (row + 1)
		recharge.position = Vector2(RECHARGE_BUTTON_X, _row_y(row) + 1)
		recharge.visible = false
		add_child(recharge)
	for bar: Array in [["BuyScroll", BUY_SCROLL_X], ["SellScroll", SELL_SCROLL_X]]:
		var scroll_bar := UiScrollBar.new()
		scroll_bar.name = bar[0]
		scroll_bar.pieces = SCROLL_PIECES
		scroll_bar.position = Vector2(bar[1], SCROLL_TOP)
		scroll_bar.size = Vector2(15, SCROLL_LENGTH)
		add_child(scroll_bar)
	var buy_tabs: Array[UiTab] = []
	for tab: int in [BUY_TAB_ALL, BUY_TAB_BACK]:
		var piece: SpriteData = layout.get_canvas("%s/TabBuy/enabled/%d" % [ROOT, tab])
		buy_tabs.append(_make_tab("TabBuy", tab, Rect2(-Vector2(piece.origin), BUY_TAB_SIZE)))
	_add_strip("BuyTabs", buy_tabs)
	var sell_tabs: Array[UiTab] = []
	for tab: int in SELL_TABS.size():
		sell_tabs.append(_make_tab("TabSell", tab, Rect2(Vector2(SELL_TAB_X[tab], TAB_TOP), TAB_SIZE)))
	_add_strip("SellTabs", sell_tabs)


## A tab of strip [param strip] ("TabBuy" / "TabSell"), clicked over [param area]: its enabled and disabled art at
## −their origins.
func _make_tab(strip: String, index: int, area: Rect2) -> UiTab:
	var tab := UiTab.new()
	tab.name = "Tab%d" % index
	tab.index = index
	tab.normal_look = ^"Disabled"
	tab.selected_look = ^"Enabled"
	tab.position = area.position
	tab.size = area.size
	for look: String in ["disabled", "enabled"]:
		var piece: SpriteData = layout.get_canvas("%s/%s/%s/%d" % [ROOT, strip, look, index])
		var rect := TextureRect.new()
		rect.name = look.capitalize()
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.texture = piece.texture
		rect.size = piece.texture.get_size()
		rect.position = -Vector2(piece.origin) - area.position
		tab.add_child(rect)
	return tab


func _add_strip(strip_name: String, tabs: Array[UiTab]) -> void:
	var strip := Control.new()
	strip.name = strip_name
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)
	for tab: UiTab in tabs:
		strip.add_child(tab)
	UiTab.group(tabs)


func _first_origin(path: String) -> Vector2i:
	var animation: SpriteAnimationData = layout.get_animation(path)
	return animation.frames[0].origin if animation != null and not animation.frames.is_empty() else Vector2i.ZERO


func _ready() -> void:
	if layout == null:
		return
	mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.name = "Content"
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.size = size
	add_child(_canvas)
	var image: Node = get_node_or_null(ROOT)
	move_child(_canvas, image.get_index() + 1 if image != null else 0)
	(get_node(^"Buy") as TextureButton).pressed.connect(_buy)
	(get_node(^"Sell") as TextureButton).pressed.connect(_sell)
	(get_node(^"Exit") as TextureButton).pressed.connect(close_requested.emit)
	for row: int in ROWS:
		(get_node("Recharge%d" % (row + 1)) as TextureButton).pressed.connect(
			func() -> void:
				_recharge(row),
		)
	for bar: StringName in [&"BuyScroll", &"SellScroll"]:
		(get_node(NodePath(bar)) as UiScrollBar).scrolled.connect(
			func(_first: int) -> void:
				refresh(),
		)
	for tab: UiTab in get_node(^"BuyTabs").get_children():
		tab.chosen.connect(_on_buy_tab_chosen)
	for tab: UiTab in get_node(^"SellTabs").get_children():
		tab.chosen.connect(_on_sell_tab_chosen)
	UiTab.pass_other_input(self)
	add_figures(self, npc_id, &"shop" if npc_id == SHOP_ACTION_NPC else &"stand", NPC_AT, avatar_parts, AVATAR_AT)
	refresh()


## Puts the NPC (looping [param action], facing right) at [param npc_at] and the character (standing, facing left) at
## [param avatar_at] in [param window]'s top boxes, above the image and below the buttons.
static func add_figures(
	window: Control,
	npc: int,
	action: StringName,
	npc_at: Vector2,
	parts: Array[AvatarPartData],
	avatar_at: Vector2,
) -> void:
	var data: NpcData = Assets.npc(npc)
	var animation: SpriteAnimationData = data.get_animation(action) if data != null else null
	if animation == null and data != null:
		animation = data.get_animation(&"stand")
	var at: int = window.get_node(^"Content").get_index() + 1 if window.has_node(^"Content") else 0
	if animation != null:
		var figure := SpriteAnimationPlayer.new()
		figure.name = "Npc"
		figure.animation = animation
		figure.position = npc_at
		figure.scale.x = -1.0
		window.add_child(figure)
		window.move_child(figure, at)
	if not parts.is_empty():
		var avatar := Avatar.new()
		avatar.name = "Avatar"
		avatar.position = avatar_at
		window.add_child(avatar)
		window.move_child(avatar, at)
		avatar.set_parts(parts, Assets.avatar_layers())
		avatar.show_action(&"stand1", true)


## Shows the goods, the chosen tab's items and the mesos again (after an inventory or meso change).
func refresh() -> void:
	if not is_node_ready():
		return
	if _buy_tab == BUY_TAB_BACK and buy_back.is_empty():
		_buy_tab = BUY_TAB_ALL
	var buy_scroll: UiScrollBar = get_node(^"BuyScroll")
	var rows: Array = _get_buy_rows()
	buy_scroll.set_range(rows.size(), ROWS, mini(buy_scroll.first, maxi(rows.size() - ROWS, 0)))
	if _buy_selected >= rows.size():
		_buy_selected = -1
	var sell_scroll: UiScrollBar = get_node(^"SellScroll")
	var items: Array = _get_sell_items()
	sell_scroll.set_range(items.size(), ROWS, mini(sell_scroll.first, maxi(items.size() - ROWS, 0)))
	if _sell_selected >= items.size():
		_sell_selected = -1
	for row: int in ROWS:
		var index: int = sell_scroll.first + row
		var entry: Array = items[index][1] if index < items.size() else []
		var button: TextureButton = get_node("Recharge%d" % (row + 1))
		button.visible = not entry.is_empty() and _get_recharge_cost(entry) > 0
	_queue_repaint()


## A shop result arrived: the next request may go out; failures say why.
func show_result(code: int, level: int) -> void:
	_pending = false
	if code in SILENT_CODES:
		return
	var text: String = RESULT_TEXTS.get(code, UNKNOWN_ERROR)
	notice_wanted.emit(text % level if text.contains("%d") else text)


## The buy pane's rows: the goods, or the buy-back list as rows {"item_id", "price", "count"}.
func _get_buy_rows() -> Array:
	return buy_back if _buy_tab == BUY_TAB_BACK else goods


## Takes new lists (SHOP_OPEN while the shop is open: after a sale or a buy-back).
func set_lists(new_goods: Array, new_buy_back: Array) -> void:
	goods = new_goods
	buy_back = new_buy_back
	refresh()


## A locked row's darkening and mark at (7, [param y]).
func _add_lock(good: Dictionary, y: int) -> void:
	for path: String in ["/disabledBack", "/icon/disabled" if good.has("locked_town") else "/icon/lock"]:
		var art: SpriteData = layout.get_canvas(ROOT + path)
		if art != null:
			UiNodeCanvas.texture(_canvas, art.texture, Vector2(LOCK_X, y))


func _row_y(row: int) -> int:
	return ROW_TOP + ROW_PITCH * row


## The sell pane's rows: [slot, entry] of the chosen tab, in slot order (worn equipment and items shops don't take
## left out: [method ItemData.is_sellable]).
func _get_sell_items() -> Array:
	var slots: Dictionary = inventory.get(SELL_TABS[_sell_tab], { }) if inventory != null else { }
	var keys: Array = slots.keys().filter(
		func(slot: int) -> bool:
			return slot > 0 and ItemData.is_sellable(int(slots[slot][0])),
	)
	keys.sort()
	return keys.map(
		func(slot: int) -> Array:
			return [slot, slots[slot]],
	)


## The cost to fill a rechargeable stack the shop sells; 0 when it can't be recharged here.
func _get_recharge_cost(entry: Array) -> int:
	var item_id: int = int(entry[0])
	if not ItemData.is_rechargeable(item_id):
		return 0
	for row: Dictionary in goods:
		if int(row["item_id"]) == item_id and float(row["unit_price"]) > 0.0:
			var missing: int = int(row["max_per_slot"]) - int(entry[1])
			return ceili(missing * float(row["unit_price"])) if missing > 0 else 0
	return 0


## Draws the rows, tabs and texts on the overlay (above the image, below the buttons).
func _add_content() -> void:
	_repaint_queued = false
	UiNodeCanvas.clear(_canvas)
	if layout == null:
		return
	# A citizenship town's shop shows the town's background (characters.md "Citizenship" 7).
	if town_background != 0:
		_add_piece("%s/citizenshipBackgrnd/%d" % [ROOT, town_background], Vector2.ZERO)
	for tab: UiTab in get_node(^"BuyTabs").get_children():
		tab.visible = tab.index == BUY_TAB_ALL or not buy_back.is_empty()
		tab.show_selected(tab.index == _buy_tab)
	for tab: UiTab in get_node(^"SellTabs").get_children():
		tab.show_selected(tab.index == _sell_tab)
	var font: Font = Assets.ui_font(FONT_SIZE)
	var meso_icon: SpriteData = layout.get_canvas(ROOT + "/meso")
	var first_buy: int = (get_node(^"BuyScroll") as UiScrollBar).first
	var buy_rows: Array = _get_buy_rows()
	for row: int in ROWS:
		var index: int = first_buy + row
		if index >= buy_rows.size():
			break
		var good: Dictionary = buy_rows[index]
		var y: int = _row_y(row)
		var selected: bool = index == _buy_selected
		if selected:
			_add_piece(ROOT + "/select", Vector2(BUY_SELECT_X, y), true)
		_add_item_icon(int(good["item_id"]), Vector2(BUY_ICON_X, y + 34))
		if int(good.get("count", 1)) > 1:
			_add_count(int(good["count"]), Vector2(BUY_LEFT, y + 20))
		var locked: bool = good.has("locked_town") or good.has("locked_grade")
		if locked:
			_add_lock(good, y)
		var color: Color = (
			(LOCKED_SELECTED_COLOR if selected else LOCKED_COLOR)
			if locked
			else (SELECTED_COLOR if selected else NORMAL_COLOR)
		)
		_add_text(
			font,
			FONT_SIZE,
			TextFormat.cut_to_width(_get_item_name(int(good["item_id"])), font, FONT_SIZE, NAME_WIDTH),
			Vector2(BUY_NAME_X, y + 2),
			color,
		)
		if meso_icon != null:
			UiNodeCanvas.texture(_canvas, meso_icon.texture, Vector2(BUY_NAME_X, y + 20))
		_add_buy_price(font, good, y, color)
	var items: Array = _get_sell_items()
	var first_sell: int = (get_node(^"SellScroll") as UiScrollBar).first
	for row: int in ROWS:
		var index: int = first_sell + row
		if index >= items.size():
			break
		var entry: Array = items[index][1]
		var item_id: int = int(entry[0])
		var y: int = _row_y(row)
		var selected: bool = index == _sell_selected
		if selected:
			_add_piece(ROOT + "/select", Vector2(SELL_SELECT_X, y), true)
		_add_item_icon(item_id, Vector2(SELL_ICON_X, y + 34))
		if ItemData.get_tab(item_id) != ItemData.Tab.EQUIP:
			_add_count(int(entry[1]), Vector2(SELL_COUNT_X, y + 20))
		var color: Color = SELECTED_COLOR if selected else NORMAL_COLOR
		var recharge: int = _get_recharge_cost(entry)
		var name_width: int = NAME_WIDTH - (30 + 2 if recharge > 0 else 0)
		_add_text(
			font,
			FONT_SIZE,
			TextFormat.cut_to_width(_get_item_name(item_id), font, FONT_SIZE, name_width),
			Vector2(SELL_NAME_X, y + 2),
			color,
		)
		if meso_icon != null:
			UiNodeCanvas.texture(_canvas, meso_icon.texture, Vector2(SELL_NAME_X, y + 20))
		var item: ItemData = Assets.item(item_id)
		var unit: int = (
			item.get_sell_price(int(entry[1]) if ItemData.is_rechargeable(item_id) else 1) if item != null else 0
		)
		_add_text(font, FONT_SIZE, TextFormat.group_digits(unit) + MESOS_SUFFIX, Vector2(SELL_PRICE_X, y + 20), color)
		if recharge > 0:
			var text: String = RECHARGE_TEXT % recharge
			var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x if font else 0.0
			_add_text(font, FONT_SIZE, text, Vector2(RECHARGE_RIGHT - width, y + 20), color)
	var meso_font: Font = Assets.ui_font(MESO_FONT_SIZE, false, "tahoma")
	if meso_font != null and stats != null:
		var mesos: String = TextFormat.group_digits(stats.meso)
		var meso_width: float = meso_font.get_string_size(mesos, HORIZONTAL_ALIGNMENT_LEFT, -1, MESO_FONT_SIZE).x
		_add_text(meso_font, MESO_FONT_SIZE, mesos, Vector2(MESO_RIGHT - meso_width, MESO_TOP), NORMAL_COLOR)


## Draws image piece [param path] at −its origin, or at [param at] when [param at_given].
func _add_piece(path: String, at: Vector2, at_given: bool = false) -> void:
	var piece: SpriteData = layout.get_canvas(path)
	if piece != null:
		UiNodeCanvas.texture(_canvas, piece.texture, at if at_given else -Vector2(piece.origin))


func _add_item_icon(item_id: int, anchor: Vector2) -> void:
	var icon: SpriteData = ItemSlot.get_icon(item_id)
	if icon != null:
		UiNodeCanvas.texture(_canvas, icon.texture, anchor - Vector2(icon.origin))


## Draws [param count] in Basic's ItemNo digits from [param at].
func _add_count(count: int, at: Vector2) -> void:
	var basic: UiLayoutData = Assets.ui_layout(ItemSlot.BASIC_UI)
	if basic == null:
		return
	var x: float = at.x
	for digit: String in str(count):
		var sprite: SpriteData = basic.get_canvas("%s/%s" % [ItemSlot.COUNT_DIGITS, digit])
		if sprite != null:
			UiNodeCanvas.texture(_canvas, sprite.texture, Vector2(x, at.y) - Vector2(sprite.origin))
			x += sprite.texture.get_width()


## Draws one line of [param text] from its top-left [param at].
func _add_text(font: Font, font_size: int, text: String, at: Vector2, color: Color) -> void:
	if font != null:
		UiNodeCanvas.text(_canvas, font, at + Vector2(0, font.get_ascent(font_size)), text, font_size, color)


static func _get_item_name(item_id: int) -> String:
	var item: ItemData = Assets.item(item_id)
	return item.item_name if item != null else str(item_id)


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		if drag_to(motion):
			return
		_update_tool_tip(motion.position)
		return
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
		end_drag()
		return
	if click == null or not click.pressed:
		return
	if click.button_index == MOUSE_BUTTON_LEFT and try_start_drag(click.position):
		accept_event()
		return
	if click.button_index == MOUSE_BUTTON_WHEEL_UP or click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		var bar: UiScrollBar = get_node(^"BuyScroll" if click.position.x < WHEEL_SPLIT_X else ^"SellScroll")
		var step: int = -1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		bar.set_range(bar.total, bar.page, clampi(bar.first + step, 0, bar.get_last_first()))
		refresh()
		accept_event()
		return
	if click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	var row: int = _get_row_at(click.position.y)
	if row < 0:
		return
	var now: int = Time.get_ticks_msec()
	if click.position.x >= BUY_LEFT and click.position.x < BUY_RIGHT:
		var index: int = (get_node(^"BuyScroll") as UiScrollBar).first + row
		if index < _get_buy_rows().size():
			_buy_selected = index
			if _clicks.press("buy%d" % index, now):
				_buy()
	elif click.position.x >= SELL_LEFT and click.position.x < SELL_RIGHT:
		var index: int = (get_node(^"SellScroll") as UiScrollBar).first + row
		if index < _get_sell_items().size():
			_sell_selected = index
			if _clicks.press("sell%d" % index, now):
				_sell()
	_queue_repaint()


## A click on buy tab [param tab] (the tab plays the tab sound).
func _on_buy_tab_chosen(tab: int) -> void:
	if tab != _buy_tab:
		_buy_tab = tab
		_buy_selected = -1
		(get_node(^"BuyScroll") as UiScrollBar).set_range(0, ROWS, 0)
		refresh()


## A click on sell tab [param tab] (the tab plays the tab sound).
func _on_sell_tab_chosen(tab: int) -> void:
	if tab != _sell_tab:
		_sell_tab = tab
		_sell_selected = -1
		var bar: UiScrollBar = get_node(^"SellScroll")
		bar.set_range(0, ROWS, 0)
		refresh()


## The pane row under y, or −1.
func _get_row_at(y: float) -> int:
	for row: int in ROWS:
		if y >= _row_y(row) and y < _row_y(row) + ROW_HEIGHT:
			return row
	return -1


func _update_tool_tip(at: Vector2) -> void:
	var row: int = _get_row_at(at.y)
	var entry: Array = []
	var key: String = ""
	# The whole row hovers (buy x 7-205, sell x 237-435; RE 2026-10-23, Phase 3 audit SHP-07).
	if row >= 0 and at.x >= BUY_LEFT and at.x < BUY_RIGHT:
		var index: int = (get_node(^"BuyScroll") as UiScrollBar).first + row
		var rows: Array = _get_buy_rows()
		if index < rows.size():
			var good: Dictionary = rows[index]
			entry = [int(good["item_id"]), int(good.get("count", 1))]
			if good.has("citizen_grade"):
				entry.append({ ItemToolTip.CITIZEN_KEY: [int(good["citizen_town"]), int(good["citizen_grade"])] })
			key = "buy%d" % index
	elif row >= 0 and at.x >= SELL_LEFT and at.x < SELL_RIGHT:
		var items: Array = _get_sell_items()
		var index: int = (get_node(^"SellScroll") as UiScrollBar).first + row
		if index < items.size():
			entry = items[index][1]
			key = "sell%d" % index
	_tool_tip_key = ItemToolTip.update_hover(
		tool_tip_layer,
		_tool_tips,
		_tool_tip_key,
		key,
		entry,
		inventory if inventory != null else { },
		stats,
		true,
		ItemToolTip.CURSOR_OFFSET,
		Vector2.ZERO,
	)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT or what == NOTIFICATION_PREDELETE:
		for tip: ItemToolTip in _tool_tips:
			if is_instance_valid(tip):
				tip.queue_free()
		_tool_tips.clear()
		_tool_tip_key = ""


## Buys the selected row: a yes / no for equipment, single items and stars, a quantity otherwise.
func _buy() -> void:
	if _pending or _buy_selected < 0 or _buy_selected >= _get_buy_rows().size() or stats == null:
		return
	if _buy_tab == BUY_TAB_BACK:
		var back_index: int = _buy_selected
		confirm_wanted.emit(
			BUY_CONFIRM,
			func() -> void:
				if int(buy_back[back_index]["price"]) > stats.meso:
					notice_wanted.emit(NO_MESOS)
				elif not _pending:
					_pending = true
					buy_back_requested.emit(back_index),
		)
		return
	var good: Dictionary = goods[_buy_selected]
	if good.has("locked_town"):
		notice_wanted.emit(NEEDS_TOWN % good["locked_town"])
		return
	if good.has("locked_grade"):
		notice_wanted.emit(NEEDS_GRADE % Citizenship.get_grade_name(int(good["locked_grade"])))
		return
	var index: int = _buy_selected
	var item_id: int = int(good["item_id"])
	var price: int = int(good["price"])
	var single: bool = (
		ItemData.get_tab(item_id) == ItemData.Tab.EQUIP
		or int(good["max_per_slot"]) <= 1 or ItemData.is_rechargeable(item_id)
	)
	if single:
		confirm_wanted.emit(
			BUY_CONFIRM,
			func() -> void:
				_buy_if_affordable(index, item_id, price, 1),
		)
		return
	number_wanted.emit(
		BUY_COUNT,
		1,
		1,
		maxi(int(good["max_per_slot"]), 1),
		func(quantity: int) -> void:
			_buy_if_affordable(index, item_id, price, quantity),
	)


## A buy row's price: plain, or (citizen discount) the original struck through, the arrow and the new price.
func _add_buy_price(font: Font, good: Dictionary, y: int, color: Color) -> void:
	var price: int = int(good["price"])
	var base: int = int(good.get("base_price", price))
	if base == price or font == null:
		_add_text(font, FONT_SIZE, TextFormat.group_digits(price) + MESOS_SUFFIX, Vector2(BUY_PRICE_X, y + 20), color)
		return
	var original: String = TextFormat.group_digits(base) + MESOS_SUFFIX
	var width: float = font.get_string_size(original, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	_add_text(font, FONT_SIZE, original, Vector2(BUY_PRICE_X, y + 20), color)
	UiNodeCanvas.rect(_canvas, Rect2(BUY_PRICE_X, y + 20 + STRIKE_DROP, width, 1), STRIKE_COLOR)
	var arrow: SpriteData = layout.get_canvas(ROOT + "/arrow")
	var arrow_x: float = BUY_PRICE_X + 5 + width
	var arrow_width: float = 0.0
	if arrow != null:
		UiNodeCanvas.texture(_canvas, arrow.texture, Vector2(arrow_x, y + 20) - Vector2(arrow.origin))
		arrow_width = arrow.texture.get_width()
	_add_text(
		font,
		FONT_SIZE,
		TextFormat.group_digits(price) + MESOS_SUFFIX,
		Vector2(arrow_x + arrow_width + ARROW_GAP, y + 20),
		color,
	)


## After the answer: price × [param quantity] must be within the mesos, else SP 155 (npcs.md 5).
func _buy_if_affordable(index: int, item_id: int, price: int, quantity: int) -> void:
	if price * quantity > stats.meso:
		notice_wanted.emit(NO_MESOS)
	else:
		_send_buy(index, item_id, quantity)


func _send_buy(index: int, item_id: int, quantity: int) -> void:
	if _pending:
		return
	_pending = true
	buy_requested.emit(index, item_id, quantity)


## Sells the selected row: a yes / no for equipment and stars, the count prompt for everything else, even a stack of
## one (npcs.md 6; Phase 3 audit SHP-04).
func _sell() -> void:
	var items: Array = _get_sell_items()
	if _pending or _sell_selected < 0 or _sell_selected >= items.size():
		return
	var slot: int = int(items[_sell_selected][0])
	var entry: Array = items[_sell_selected][1]
	var item_id: int = int(entry[0])
	var count: int = int(entry[1])
	var tab: int = SELL_TABS[_sell_tab]
	# A one-of-a-kind item: a yes / no warning (SP 1207), quantity 1 (npcs.md 6).
	if ItemData.is_one_of_a_kind(item_id):
		confirm_wanted.emit(
			ONE_OF_A_KIND_SALE,
			func() -> void:
				_send_sell(tab, slot, item_id, 1),
		)
		return
	if ItemData.get_tab(item_id) == ItemData.Tab.EQUIP or ItemData.is_rechargeable(item_id):
		confirm_wanted.emit(
			SELL_CONFIRM,
			func() -> void:
				_send_sell(tab, slot, item_id, count),
		)
		return
	number_wanted.emit(
		SELL_COUNT,
		count,
		1,
		count,
		func(quantity: int) -> void:
			_send_sell(tab, slot, item_id, quantity),
	)


func _send_sell(tab: int, slot: int, item_id: int, quantity: int) -> void:
	if _pending:
		return
	_pending = true
	sell_requested.emit(tab, slot, item_id, quantity)


## Recharges the stars or bullets on sell row [param row] after SP 1206.
func _recharge(row: int) -> void:
	var items: Array = _get_sell_items()
	var index: int = (get_node(^"SellScroll") as UiScrollBar).first + row
	if _pending or index >= items.size() or stats == null:
		return
	var slot: int = int(items[index][0])
	var cost: int = _get_recharge_cost(items[index][1])
	if cost <= 0:
		return
	if cost > stats.meso:
		notice_wanted.emit(NO_MESOS)
		return
	confirm_wanted.emit(
		RECHARGE_CONFIRM,
		func() -> void:
			if not _pending:
				_pending = true
				recharge_requested.emit(slot),
	)
