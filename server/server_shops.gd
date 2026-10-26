## The server's half of NPC shops (decomp/spec/npcs.md "Shops"): talking to a shop NPC (one without a script that
## [ShopTableData] lists) opens its shop; buy, sell and recharge requests are checked here and answered with a result
## code, the meso and inventory changes going out as usual. The client's own checks are repeated: the server decides
## every outcome.
class_name ServerShops
extends RefCounted

const SECONDS_PER_DAY: int = 86400
const TABLE_PATH: String = "res://server/data/shop_table_cw.tres"
## The most mesos a character may carry (npcs.md "Storage" 8; the same 64-bit cap).
const MESO_CAP: int = 499_999_999_999

static var _table: ShopTableData


static func get_table() -> ShopTableData:
	if _table == null:
		_table = load(TABLE_PATH) as ShopTableData
	return _table


## The citizenship towns' shops (cw-systems.md §25): their grade-gated rows need active citizenship there. Raymond
## 232, Oak 233, Flint 234 (Henesys); Max 428, Weston 429, Ben 430 (Kerning City).
const SHOP_TOWNS: Dictionary[int, int] = {
	232: Citizenship.HENESYS,
	233: Citizenship.HENESYS,
	234: Citizenship.HENESYS,
	428: Citizenship.KERNING,
	429: Citizenship.KERNING,
	430: Citizenship.KERNING,
}
## The shops whose goods take the citizen discount (assumed from the wiki's "buff potions, pet food, return scrolls,
## some general-store items": the general stores and Dr. Faymus 410; the per-item tags are server-side).
const DISCOUNT_SHOPS: Dictionary[int, int] = {
	232: Citizenship.HENESYS,
	428: Citizenship.KERNING,
	410: Citizenship.KERNING,
}


## Whether NPC [param npc_id] runs a shop.
static func has_shop(npc_id: int) -> bool:
	return get_table() != null and get_table().has_shop(npc_id)


## Opens [param npc_id]'s shop for the character: every row with its bundle, unit price, stack size and the
## citizenship fields (characters.md "Citizenship" 7): the price after the citizen discount ("base_price" the
## original), and a row the character may not buy names the town ("locked_town") or the grade ("locked_grade") it
## needs. The shop's town background shows when its first row needs a town.
static func open(session: ClientSession, npc_id: int) -> void:
	var rows: Array = _get_rows(npc_id)
	var goods: Array = []
	for row: ShopItemData in rows:
		var item: ItemData = Assets.item(row.item_id)
		var rechargeable: bool = ItemData.is_rechargeable(row.item_id)
		var good: Dictionary = {
			"item_id": row.item_id,
			"price": get_price(session.character, npc_id, row),
			"base_price": row.price,
			"quantity": 1,
			"unit_price": item.get_unit_price() if item != null and rechargeable else 0.0,
			"max_per_slot": item.get_slot_max() if item != null else 1,
			"level_limit": 0,
		}
		good.merge(_get_lock(session.character, npc_id, row))
		goods.append(good)
	session.character.shop_npc = npc_id
	var buy_back: Array = get_buy_back(session.character).map(
		func(sold: Dictionary) -> Dictionary:
			return { "item_id": int(sold["entry"][0]), "count": int(sold["entry"][1]), "price": int(sold["price"]) },
	)
	var town_background: int = (
		SHOP_TOWNS.get(npc_id, 0)
		if (not rows.is_empty() and (rows[0] as ShopItemData).citizen_grade > 0)
		else 0
	)
	session.send_to_client(Packet.shop_open(npc_id, goods, buy_back, town_background))


## The price [param character] pays for [param row] in [param npc_id]'s shop: the citizen discount (2 × grade + 3 %,
## 25 % at grade 10) when it is active in the shop's discount town, unless that would drop the price below 0.7 × the
## item's sell price.
static func get_price(character: ServerCharacter, npc_id: int, row: ShopItemData) -> int:
	var town: int = DISCOUNT_SHOPS.get(npc_id, 0)
	var citizenship: String = ServerCitizenship.get_text(character)
	if town == 0 or Citizenship.get_active_town(citizenship) != town:
		return row.price
	var discounted: int = Citizenship.apply_discount(
		row.price,
		Citizenship.get_shop_discount(Citizenship.get_active_grade(citizenship)),
	)
	var item: ItemData = Assets.item(row.item_id)
	var floor_price: float = 0.7 * item.get_sell_price(1) if item != null else 0.0
	return row.price if discounted < floor_price else discounted


## What keeps [param character] from buying [param row]: {"locked_town": name} for a town it isn't active in,
## {"locked_grade": grade} for a higher grade, {} when nothing does.
static func _get_lock(character: ServerCharacter, npc_id: int, row: ShopItemData) -> Dictionary:
	var town: int = SHOP_TOWNS.get(npc_id, 0)
	if row.citizen_grade <= 0 or town == 0:
		return { }
	var citizenship: String = ServerCitizenship.get_text(character)
	if Citizenship.get_active_town(citizenship) != town:
		return { "locked_town": Citizenship.TOWN_NAMES[town] }
	if Citizenship.get_active_grade(citizenship) < row.citizen_grade:
		return { "locked_grade": row.citizen_grade }
	return { }


## A shop request: buy, sell, recharge or close.
static func handle(session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	if character.shop_npc == 0:
		return
	match int(message.get("type", -1)):
		Packet.SHOP_BUY:
			session.send_to_client(Packet.shop_result(_buy(session, message)))
		Packet.SHOP_SELL:
			var code: int = _sell(session, message)
			session.send_to_client(Packet.shop_result(code))
			# The lists follow again (result 10): the sold stack joins the buy-back tab.
			if code == Packet.SHOP_OK:
				open(session, character.shop_npc)
		Packet.SHOP_BUY_BACK:
			var code: int = _buy_back(session, int(message.get("index", -1)))
			session.send_to_client(Packet.shop_result(code))
			if code == Packet.SHOP_OK:
				open(session, character.shop_npc)
		Packet.SHOP_RECHARGE:
			session.send_to_client(Packet.shop_result(_recharge(session, int(message.get("slot", 0)))))
		Packet.SHOP_CLOSE:
			character.shop_npc = 0


## Closes the character's shop (a map change, a disconnect).
static func close(session: ClientSession) -> void:
	session.character.shop_npc = 0


static func _get_rows(npc_id: int) -> Array:
	var rows: Array = []
	if get_table() == null:
		return rows
	for row: ShopItemData in get_table().get_goods(npc_id):
		if Assets.item(row.item_id) != null:
			rows.append(row)
	return rows


## Buys a row: its bundle (a full stack of stars or bullets, else [code]quantity[/code] items), paid at once.
static func _buy(session: ClientSession, message: Dictionary) -> int:
	var rows: Array = _get_rows(session.character.shop_npc)
	var index: int = int(message.get("index", -1))
	if index < 0 or index >= rows.size():
		return Packet.SHOP_UNKNOWN_ERROR
	var row: ShopItemData = rows[index]
	var item: ItemData = Assets.item(row.item_id)
	if (
		row.item_id != int(message.get("item_id", 0)) or item == null
		or not _get_lock(session.character, session.character.shop_npc, row).is_empty()
	):
		return Packet.SHOP_UNKNOWN_ERROR
	var rechargeable: bool = ItemData.is_rechargeable(row.item_id)
	var quantity: int = (
		1
		if rechargeable or ItemData.get_tab(row.item_id) == ItemData.Tab.EQUIP
		else clampi(int(message.get("quantity", 1)), 1, item.get_slot_max())
	)
	var count: int = item.get_slot_max() if rechargeable else quantity
	var cost: int = get_price(session.character, session.character.shop_npc, row) * quantity
	var stats: CharacterStats = session.character.stats
	# The cost must lie in 1 .. 499,999,999,999 (npcs.md Shops 5).
	if cost < 1 or cost > MESO_CAP:
		return Packet.SHOP_UNKNOWN_ERROR
	if cost > stats.meso:
		return Packet.SHOP_NO_MESOS
	var item_stats: Dictionary = EquipSlots.make_stats(item.info) if EquipSlots.get_slot(row.item_id) != 0 else { }
	var changed: Dictionary = session.character.inventory.add(row.item_id, count, item.get_slot_max(), item_stats)
	if changed.is_empty():
		return Packet.SHOP_INVENTORY_FULL
	stats.meso -= cost
	session.send_to_client(Packet.inventory_operation(ItemData.get_tab(row.item_id), changed))
	session.send_to_client(Packet.stat_changed(session.character.get_stat_values(["meso"])))
	return Packet.SHOP_OK


## Sells [code]quantity[/code] from a slot (a rechargeable stack goes whole) for the item's sell price.
static func _sell(session: ClientSession, message: Dictionary) -> int:
	var tab: int = int(message.get("tab", 0))
	var slot: int = int(message.get("slot", 0))
	var inventory: Inventory = session.character.inventory
	var held: Array = inventory.tabs.get(tab, { }).get(slot, [])
	if slot <= 0 or held.is_empty() or int(held[0]) != int(message.get("item_id", 0)):
		return Packet.SHOP_UNKNOWN_ERROR
	var item: ItemData = Assets.item(int(held[0]))
	if item == null or not ItemData.is_sellable(item.id):
		return Packet.SHOP_UNKNOWN_ERROR
	var quantity: int = (
		int(held[1])
		if ItemData.is_rechargeable(item.id)
		else clampi(int(message.get("quantity", 1)), 1, int(held[1]))
	)
	var gain: int = item.get_sell_price(quantity)
	var stats: CharacterStats = session.character.stats
	if stats.meso + gain > MESO_CAP:
		return Packet.SHOP_TOO_MANY_MESOS
	var sold: Array = [int(held[0]), quantity]
	if held.size() > 2:
		sold.append((held[2] as Dictionary).duplicate(true))
	var taken: Array = inventory.take(tab, slot, quantity)
	if taken.is_empty():
		return Packet.SHOP_UNKNOWN_ERROR
	# One-of-a-kind items can't be bought back (SP 1207).
	if not ItemData.is_one_of_a_kind(int(sold[0])):
		get_buy_back(session.character).append({ "entry": sold, "price": gain })
	stats.meso += gain
	var left: Array = inventory.tabs.get(tab, { }).get(slot, [])
	session.send_to_client(
		Packet.inventory_operation(tab, { slot: left if not left.is_empty() else [int(held[0]), 0] })
	)
	session.send_to_client(Packet.stat_changed(session.character.get_stat_values(["meso"])))
	return Packet.SHOP_OK


## [param character]'s buy-back list, emptied first when its day has ended (it resets at the end of the day, UTC;
## live, the user 2026-10-23).
static func get_buy_back(character: ServerCharacter) -> Array[Dictionary]:
	@warning_ignore("integer_division")
	var today: int = int(Time.get_unix_time_from_system()) / SECONDS_PER_DAY
	if character.buy_back_day != today:
		character.buy_back.clear()
		character.buy_back_day = today
	return character.buy_back


## Buys back stack [param index] of the buy-back list for what selling it paid.
static func _buy_back(session: ClientSession, index: int) -> int:
	var buy_back: Array[Dictionary] = get_buy_back(session.character)
	if index < 0 or index >= buy_back.size():
		return Packet.SHOP_UNKNOWN_ERROR
	var entry: Array = buy_back[index]["entry"]
	var price: int = int(buy_back[index]["price"])
	var item: ItemData = Assets.item(int(entry[0]))
	var stats: CharacterStats = session.character.stats
	if item == null:
		return Packet.SHOP_UNKNOWN_ERROR
	if price > stats.meso:
		return Packet.SHOP_NO_MESOS
	var changed: Dictionary = session.character.inventory.add(
		item.id,
		int(entry[1]),
		item.get_slot_max(),
		entry[2] if entry.size() > 2 else { },
	)
	if changed.is_empty():
		return Packet.SHOP_INVENTORY_FULL
	buy_back.remove_at(index)
	stats.meso -= price
	session.send_to_client(Packet.inventory_operation(ItemData.get_tab(item.id), changed))
	session.send_to_client(Packet.stat_changed(session.character.get_stat_values(["meso"])))
	return Packet.SHOP_OK


## Refills the stars or bullets in Use slot [param slot] to a full stack, at ceil(missing × the item's unit price);
## only for items the shop sells.
static func _recharge(session: ClientSession, slot: int) -> int:
	var inventory: Inventory = session.character.inventory
	var held: Array = inventory.tabs.get(ItemData.Tab.USE, { }).get(slot, [])
	if held.is_empty() or not ItemData.is_rechargeable(int(held[0])):
		return Packet.SHOP_UNKNOWN_ERROR
	var listed: bool = _get_rows(session.character.shop_npc).any(
		func(row: ShopItemData) -> bool:
			return row.item_id == int(held[0]),
	)
	var item: ItemData = Assets.item(int(held[0]))
	if not listed or item == null:
		return Packet.SHOP_UNKNOWN_ERROR
	var missing: int = item.get_slot_max() - int(held[1])
	if missing <= 0:
		return Packet.SHOP_UNKNOWN_ERROR
	var cost: int = ceili(missing * item.get_unit_price())
	var stats: CharacterStats = session.character.stats
	if cost > stats.meso:
		return Packet.SHOP_NO_MESOS
	stats.meso -= cost
	held[1] = item.get_slot_max()
	session.send_to_client(Packet.inventory_operation(ItemData.Tab.USE, { slot: held.duplicate() }))
	session.send_to_client(Packet.stat_changed(session.character.get_stat_values(["meso"])))
	return Packet.SHOP_OK
