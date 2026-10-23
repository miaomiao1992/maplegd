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


## Whether NPC [param npc_id] runs a shop.
static func has_shop(npc_id: int) -> bool:
	return get_table() != null and get_table().has_shop(npc_id)


## Opens [param npc_id]'s shop for the character: the rows it may see (citizenship-gated rows stay hidden: there is
## no citizenship yet) with each item's bundle, unit price and stack size.
static func open(session: ClientSession, npc_id: int) -> void:
	var rows: Array = _get_rows(npc_id)
	var goods: Array = []
	for row: ShopItemData in rows:
		var item: ItemData = Assets.item(row.item_id)
		var rechargeable: bool = ItemData.is_rechargeable(row.item_id)
		goods.append({"item_id": row.item_id, "price": row.price, "quantity": 1,
				"unit_price": item.get_unit_price() if item != null and rechargeable else 0.0,
				"max_per_slot": item.get_slot_max() if item != null else 1, "level_limit": 0})
	session.character.shop_npc = npc_id
	var buy_back: Array = get_buy_back(session.character).map(func(sold: Dictionary) -> Dictionary:
		return {"item_id": int(sold["entry"][0]), "count": int(sold["entry"][1]), "price": int(sold["price"])})
	session.send_to_client(Packet.shop_open(npc_id, goods, buy_back))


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
		if row.citizen_grade == 0 and Assets.item(row.item_id) != null:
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
	if row.item_id != int(message.get("item_id", 0)) or item == null:
		return Packet.SHOP_UNKNOWN_ERROR
	var rechargeable: bool = ItemData.is_rechargeable(row.item_id)
	var quantity: int = 1 if rechargeable or ItemData.get_tab(row.item_id) == ItemData.Tab.EQUIP \
			else clampi(int(message.get("quantity", 1)), 1, item.get_slot_max())
	var count: int = item.get_slot_max() if rechargeable else quantity
	var cost: int = row.price * quantity
	var stats: CharacterStats = session.character.stats
	# The cost must lie in 1 .. 499,999,999,999 (npcs.md Shops 5).
	if cost < 1 or cost > MESO_CAP:
		return Packet.SHOP_UNKNOWN_ERROR
	if cost > stats.meso:
		return Packet.SHOP_NO_MESOS
	var item_stats: Dictionary = EquipSlots.make_stats(item.info) if EquipSlots.get_slot(row.item_id) != 0 else {}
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
	var held: Array = inventory.tabs.get(tab, {}).get(slot, [])
	if slot <= 0 or held.is_empty() or int(held[0]) != int(message.get("item_id", 0)):
		return Packet.SHOP_UNKNOWN_ERROR
	var item: ItemData = Assets.item(int(held[0]))
	if item == null or not ItemData.is_sellable(item.id):
		return Packet.SHOP_UNKNOWN_ERROR
	var quantity: int = int(held[1]) if ItemData.is_rechargeable(item.id) \
			else clampi(int(message.get("quantity", 1)), 1, int(held[1]))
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
		get_buy_back(session.character).append({"entry": sold, "price": gain})
	stats.meso += gain
	var left: Array = inventory.tabs.get(tab, {}).get(slot, [])
	session.send_to_client(Packet.inventory_operation(tab, {slot: left if not left.is_empty() else [int(held[0]), 0]}))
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
	var changed: Dictionary = session.character.inventory.add(item.id, int(entry[1]), item.get_slot_max(),
			entry[2] if entry.size() > 2 else {})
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
	var held: Array = inventory.tabs.get(ItemData.Tab.USE, {}).get(slot, [])
	if held.is_empty() or not ItemData.is_rechargeable(int(held[0])):
		return Packet.SHOP_UNKNOWN_ERROR
	var listed: bool = _get_rows(session.character.shop_npc).any(
			func(row: ShopItemData) -> bool: return row.item_id == int(held[0]))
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
	session.send_to_client(Packet.inventory_operation(ItemData.Tab.USE, {slot: held.duplicate()}))
	session.send_to_client(Packet.stat_changed(session.character.get_stat_values(["meso"])))
	return Packet.SHOP_OK
