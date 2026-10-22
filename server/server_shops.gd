## The server's half of NPC shops (decomp/spec/npcs.md "Shops"): talking to a shop NPC (one without a script that
## [ShopTableData] lists) opens its shop; buy, sell and recharge requests are checked here and answered with a result
## code, the meso and inventory changes going out as usual. The client's own checks are repeated: the server decides
## every outcome.
class_name ServerShops
extends RefCounted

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
	session.send_to_client(Packet.shop_open(npc_id, goods))


## A shop request: buy, sell, recharge or close.
static func handle(session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	if character.shop_npc == 0:
		return
	match int(message.get("type", -1)):
		Packet.SHOP_BUY:
			session.send_to_client(Packet.shop_result(_buy(session, message)))
		Packet.SHOP_SELL:
			session.send_to_client(Packet.shop_result(_sell(session, message)))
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
	if item == null:
		return Packet.SHOP_UNKNOWN_ERROR
	var quantity: int = int(held[1]) if ItemData.is_rechargeable(item.id) \
			else clampi(int(message.get("quantity", 1)), 1, int(held[1]))
	var gain: int = item.get_sell_price(quantity)
	var stats: CharacterStats = session.character.stats
	if stats.meso + gain > MESO_CAP:
		return Packet.SHOP_TOO_MANY_MESOS
	var taken: Array = inventory.take(tab, slot, quantity)
	if taken.is_empty():
		return Packet.SHOP_UNKNOWN_ERROR
	stats.meso += gain
	var left: Array = inventory.tabs.get(tab, {}).get(slot, [])
	session.send_to_client(Packet.inventory_operation(tab, {slot: left if not left.is_empty() else [int(held[0]), 0]}))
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
