## The Cash Shop on the server (decomp/spec/login-and-channels.md "Cash Shop", "The Cash Shop window"): entering takes
## the character out of its field into the shop and leaving sends it back to its map. The only currency is Maple
## Points (CW's Leaf Points; no NX, no gifting), kept with the account like the cash locker (the account-wide cash
## storage): both live in the account's data ([member ClientSession.account_data]; a direct connect without an
## account keeps them for the session only). Points are granted by editing the account.
##
## Buying takes the commodity's price per unit and puts the bought item (its "Count") in the locker; a package puts
## every commodity it holds there. Locker items move to the inventory and back (Cash and Deco tabs only) and can be
## deleted. A commodity's "Period" (days; 0 permanent) sets the item's expiry, carried in its entry's data as "expire"
## (unix ms; a pet keeps its own life instead); when it passes the item is deleted, from the inventory (the owner sees
## SP 2043 in the field) or the locker (SP 1982 in the shop; login-and-channels.md 7).
class_name ServerCashShop
extends RefCounted

## Client → server actions ([constant Packet.CASH_SHOP]).
enum Action {
	ENTER = 0,
	LEAVE = 1,
	BALANCE = 2,
	BUY = 3,
	TO_INVENTORY = 4,
	TO_LOCKER = 5,
	DELETE = 6,
	## Opening Mystery Fashion Crates in the field ([ServerCrates]).
	OPEN_CRATE = 7,
	## Aurora Stamps ([ServerAurora]): a Deco item traded for a stamp; a stamp / coupon script item used.
	EXCHANGE_STAMP = 8,
	USE_STAMP_ITEM = 9,
	## A palette on a Deco item ([ServerPalettes]).
	USE_PALETTE = 10,
	## The account's bought count of a limited commodity ("sn").
	BOUGHT_COUNT = 11,
}

## Server → client events ([constant Packet.CASH_SHOP_EVENT]).
enum Event {
	STAGE = 0,
	BALANCE = 1,
	LOCKER = 2,
	BOUGHT = 3,
	BUY_FAILED = 4,
	TO_INVENTORY = 5,
	TO_LOCKER = 6,
	DELETED = 7,
	REFUSED = 8,
	MOVE_FAILED = 9,
	EXPIRED = 10,
	CRATE_RESULT = 11,
	CRATE_FAILED = 12,
	PALETTE_RESULT = 13,
	PALETTE_FAILED = 14,
	## A limited commodity's bought count for the account ("sn", "bought").
	BOUGHT_COUNT = 15,
}

## Buy failure reasons (the spec's reply codes).
const NOT_ENOUGH: int = 3
const LOCKER_FULL: int = 10
const NOT_SOLD: int = 56
## The account data keys.
const POINTS_KEY: String = "maple_points"
const LOCKER_KEY: String = "cash_locker"
## The account's purchase counts of limited commodities (SN → count; login-and-channels.md 7 "Purchase limits").
const BOUGHT_KEY: String = "cash_bought"
## A commodity "Limit" of 3: at most "LimitMax" per account.
const LIMIT_PER_ACCOUNT: int = 3
const LIMIT_EXCEEDED: int = 101
const NOT_NOW: int = 75
## The QuestEx key a cooldown commodity keeps its last purchase in (Unix seconds; the format is M).
const LAST_BUY_KEY: String = "lastBuy"
## The locker holds at most this many records (the clone's; CW's "too many cash items" limit isn't settled).
const LOCKER_SIZE: int = 300
const CATALOG_PATH: String = "%s/etc/cash_shop.tres"
## The data key an expiring item keeps its end in (unix ms).
const EXPIRE_KEY: String = "expire"
## Expiry is checked this often (server ms).
const EXPIRY_CHECK_MS: int = 1000
const DAY_MS: int = 86400000
## The Mystery Fashion Crates' contents and rates (CW's are server data; tools/crate_lists.py).
const CRATES_PATH: String = "res://server/data/crates.json"

static var _catalog: CashShopData
static var _crates: Dictionary = { }


## The converted catalog (cached).
static func get_catalog() -> CashShopData:
	if _catalog == null:
		_catalog = load(CATALOG_PATH % Assets.root) as CashShopData
	return _catalog


## The crates' contents: crate item id → [{"item_id", "rate" (percent), "gender" (0 male, 1 female, 2 both)}] in
## the published order (cached).
static func get_crates() -> Dictionary:
	if _crates.is_empty():
		var file := FileAccess.open(CRATES_PATH, FileAccess.READ)
		if file == null:
			push_warning("Missing crate lists: " + CRATES_PATH)
			return _crates
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			for key: Variant in parsed:
				_crates[int(key)] = parsed[key]
	return _crates


## The stage's crate lists (spec 7: per crate the male and the female items, in order): crate id → {"male": [ids],
## "female": [ids]}.
static func get_crate_lists() -> Dictionary:
	var lists: Dictionary = { }
	var crates: Dictionary = get_crates()
	for crate_id: Variant in crates:
		var male: Array[int] = []
		var female: Array[int] = []
		for entry: Variant in crates[crate_id]:
			var gender: int = int((entry as Dictionary).get("gender", 2))
			if gender != 1:
				male.append(int(entry["item_id"]))
			if gender != 0:
				female.append(int(entry["item_id"]))
		lists[int(crate_id)] = { "male": male, "female": female }
	return lists


## The Beauty Hairstyles / Faces coupons' style pools (login-and-channels.md 7 "Style pools": CW's server sends them
## with the shop; the clone's are [Beauty]'s): coupon id → {"male": [ids], "female": [ids]}.
static func get_style_pools() -> Dictionary:
	var pools: Dictionary = { }
	for coupon_id: int in Beauty.COUPONS:
		var kind: String = Beauty.get_kind(coupon_id)
		if kind != Beauty.HAIR and kind != Beauty.FACE:
			continue
		pools[coupon_id] = {
			"male": Beauty.get_pool(kind, Beauty.is_random(coupon_id), 0),
			"female": Beauty.get_pool(kind, Beauty.is_random(coupon_id), 1),
		}
	return pools


static func handle(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	match int(message.get("action", -1)):
		Action.ENTER:
			_enter(server, session)
		Action.LEAVE:
			_leave(server, session)
		Action.BALANCE:
			send_balance(session)
		Action.BUY:
			_buy(server, session, int(message.get("sn", 0)))
		Action.TO_INVENTORY:
			_to_inventory(server, session, int(message.get("serial", 0)), int(message.get("slot", 0)))
		Action.BOUGHT_COUNT:
			var asked: int = int(message.get("sn", 0))
			var catalog: CashShopData = get_catalog()
			var left: int = get_buy_left(session, asked, catalog.commodities.get(asked, { })) if catalog != null else -1
			var limit: int = (
				int((catalog.commodities.get(asked, { }) as Dictionary).get("LimitMax", 1)) if catalog != null else 1
			)
			session.send_to_client(
				Packet.cash_shop_event(Event.BOUGHT_COUNT, { "sn": asked, "bought": limit - left if left >= 0 else 0 })
			)
		Action.TO_LOCKER:
			_to_locker(server, session, int(message.get("tab", 0)), int(message.get("slot", 0)))
		Action.DELETE:
			_delete(server, session, int(message.get("serial", 0)))
		Action.OPEN_CRATE:
			if message.has("serial"):
				ServerCrates.open_in_locker(server, session, int(message["serial"]), int(message.get("count", 1)))
			else:
				ServerCrates.open(server, session, int(message.get("slot", 0)), int(message.get("count", 1)))
		Action.EXCHANGE_STAMP:
			if not session.in_cash_shop:
				ServerAurora.exchange(server, session, int(message.get("slot", 0)))
		Action.USE_STAMP_ITEM:
			if not session.in_cash_shop:
				ServerAurora.use(server, session, int(message.get("slot", 0)))
		Action.USE_PALETTE:
			ServerPalettes.use(server, session, int(message.get("palette_slot", 0)), int(message.get("deco_slot", 0)))


## The account's Maple Points.
static func get_points(session: ClientSession) -> int:
	return int(session.account_data.get(POINTS_KEY, 0))


## Sets the account's Maple Points (the clone's grant: editing the account) and saves the account.
static func set_points(server: GameServer, session: ClientSession, points: int) -> void:
	session.account_data[POINTS_KEY] = maxi(points, 0)
	save_account(server, session)


## The account's cash locker records: {"serial", "item_id", "sn", "count", "expire" (unix ms, 0 for none), "data"
## (a pet's record or an equip's stats)}.
static func get_locker(session: ClientSession) -> Array:
	if not session.account_data.has(LOCKER_KEY):
		session.account_data[LOCKER_KEY] = []
	return session.account_data[LOCKER_KEY]


static func send_balance(session: ClientSession) -> void:
	session.send_to_client(Packet.cash_shop_event(Event.BALANCE, { "points": get_points(session) }))


## Into the shop (spec "Cash Shop" 2-4): refused while dead, with unspent AP or on a map that forbids migration
## (channel-change reason 2); else the character leaves its field and gets the stage, the balance and the locker.
static func _enter(server: GameServer, session: ClientSession) -> void:
	var character: ServerCharacter = session.character
	var info: MapInfoData = session.field.data.info if session.field != null else null
	if (
		session.in_cash_shop or character.stats.hp <= 0 or character.stats.ap > 0
		or (info != null and info.field_limit & WorldServer.NO_MIGRATE_LIMIT)
	):
		session.send_to_client(Packet.cash_shop_event(Event.REFUSED, { "reason": 2 }))
		return
	server.leave_field(session)
	session.in_cash_shop = true
	session.send_to_client(
		Packet.cash_shop_event(
			Event.STAGE,
			{
				"stats": character.stats.to_data(),
				"appearance": character.appearance.duplicate(),
				"crates": get_crate_lists(),
				"style_pools": get_style_pools(),
			},
		)
	)
	send_balance(session)
	session.send_to_client(Packet.cash_shop_event(Event.LOCKER, { "records": get_locker(session).duplicate(true) }))


## Back to the map the character came from (its spawn point).
static func _leave(server: GameServer, session: ClientSession) -> void:
	if not session.in_cash_shop:
		return
	session.in_cash_shop = false
	server.save_character(session)
	server.set_field(session, session.character.map_id)


## One unit of commodity [param sn] (spec 5): on sale, affordable and the locker not full; the points are taken and
## the item (or a package's commodities) goes in the locker. Every answer is followed by the balance.
static func _buy(server: GameServer, session: ClientSession, sn: int) -> void:
	var catalog: CashShopData = get_catalog()
	if not session.in_cash_shop or catalog == null or not catalog.is_on_sale(sn):
		_fail(session, NOT_SOLD)
		return
	var commodity: Dictionary = catalog.commodities[sn]
	var price: int = int(commodity.get("Price", 0))
	var item_id: int = int(commodity.get("ItemId", 0))
	var bought: Array[int] = [sn]
	if catalog.is_package(item_id):
		bought.assign(catalog.packages[item_id])
	var locker: Array = get_locker(session)
	if get_points(session) < price:
		_fail(session, NOT_ENOUGH)
		return
	if get_buy_left(session, sn, commodity) == 0:
		_fail(session, LIMIT_EXCEEDED)
		return
	if is_cooling_down(session.character.quests.ex, commodity, int(Time.get_unix_time_from_system())):
		_fail(session, NOT_NOW)
		return
	if locker.size() + bought.size() > LOCKER_SIZE:
		_fail(session, LOCKER_FULL)
		return
	session.account_data[POINTS_KEY] = get_points(session) - price
	var records: Array = []
	for bought_sn: int in bought:
		var record: Dictionary = make_record(catalog.commodities.get(bought_sn, { }), bought_sn, server.random)
		if not record.is_empty():
			locker.append(record)
			records.append(record.duplicate(true))
	if int(commodity.get("Limit", 0)) == LIMIT_PER_ACCOUNT:
		var counts: Dictionary = session.account_data.get_or_add(BOUGHT_KEY, { })
		counts[str(sn)] = int(counts.get(str(sn), 0)) + 1
	if int(commodity.get("cooldown", 0)) > 0:
		var quest_id: int = int(commodity.get("cooldownQuestID", 0))
		var values: Dictionary = Citizenship.parse(str(session.character.quests.ex.get(quest_id, "")))
		values[LAST_BUY_KEY] = str(int(Time.get_unix_time_from_system()))
		session.character.quests.ex[quest_id] = Citizenship.format(values)
		session.send_to_client(Packet.quest_ex(quest_id, session.character.quests.ex[quest_id]))
	save_account(server, session)
	session.send_to_client(Packet.cash_shop_event(Event.BOUGHT, { "sn": sn, "records": records }))
	send_balance(session)


## How many more of limited commodity [param sn] the account may buy, −1 when it has no limit.
static func get_buy_left(session: ClientSession, sn: int, commodity: Dictionary) -> int:
	if int(commodity.get("Limit", 0)) != LIMIT_PER_ACCOUNT:
		return -1
	var bought: int = int((session.account_data.get(BOUGHT_KEY, { }) as Dictionary).get(str(sn), 0))
	return maxi(int(commodity.get("LimitMax", 1)) - bought, 0)


## Whether a cooldown commodity was bought less than its "cooldown" hours ago (QuestEx [param ex]'s lastBuy).
static func is_cooling_down(ex: Dictionary, commodity: Dictionary, now: int) -> bool:
	var hours: int = int(commodity.get("cooldown", 0))
	if hours <= 0:
		return false
	var values: Dictionary = Citizenship.parse(str(ex.get(int(commodity.get("cooldownQuestID", 0)), "")))
	var last: String = str(values.get(LAST_BUY_KEY, ""))
	return not last.is_empty() and now - int(last) < hours * 3600


## A new locker record for [param commodity] (SN [param sn]): a new serial, its count, the expiry from its "Period"
## days (0: none) and a new pet's record or a new equip's stats (no variance: cash equips are fixed). The serials
## come from [param random] (the global generator when null).
static func make_record(commodity: Dictionary, sn: int, random: RandomNumberGenerator = null) -> Dictionary:
	var item_id: int = int(commodity.get("ItemId", 0))
	if item_id == 0:
		return { }
	var now: int = int(Time.get_unix_time_from_system() * 1000.0)
	var data: Dictionary = { }
	if ServerPets.is_pet(item_id):
		data = ServerPets.make_pet(item_id, now, random)
	elif EquipSlots.get_slot(item_id) != 0:
		var item: ItemData = Assets.item(item_id)
		data = EquipSlots.make_stats(item.info) if item != null else { }
	var days: int = int(commodity.get("Period", 0))
	return {
		"serial": GameServer.make_serial(random),
		"item_id": item_id,
		"sn": sn,
		"count": maxi(int(commodity.get("Count", 1)), 1),
		"expire": now + days * DAY_MS if days > 0 else 0,
		"data": data,
	}


static func _fail(session: ClientSession, reason: int) -> void:
	session.send_to_client(Packet.cash_shop_event(Event.BUY_FAILED, { "reason": reason }))
	send_balance(session)


## Locker record [param serial] to inventory slot [param slot] of its item's tab (spec 6): the slot must be free.
static func _to_inventory(server: GameServer, session: ClientSession, serial: int, slot: int) -> void:
	var locker: Array = get_locker(session)
	var index: int = _find(locker, serial)
	if not session.in_cash_shop or index < 0:
		session.send_to_client(Packet.cash_shop_event(Event.MOVE_FAILED, { }))
		return
	var record: Dictionary = locker[index]
	var item_id: int = int(record["item_id"])
	var tab: int = ItemData.get_tab(item_id)
	var slots: Dictionary = session.character.inventory.tabs[tab]
	if slot < 1 or slot > session.character.inventory.get_slot_count(tab) or slots.has(slot):
		session.send_to_client(Packet.cash_shop_event(Event.MOVE_FAILED, { }))
		return
	var data: Dictionary = (record.get("data", { }) as Dictionary).duplicate(true)
	if int(record.get("expire", 0)) > 0 and not ServerPets.is_pet(item_id):
		data[EXPIRE_KEY] = int(record["expire"])
	slots[slot] = [item_id, int(record["count"]), data] if not data.is_empty() else [item_id, int(record["count"])]
	locker.remove_at(index)
	save_account(server, session)
	server.save_character(session)
	session.send_to_client(Packet.inventory_operation(tab, { slot: slots[slot] }))
	session.send_to_client(Packet.cash_shop_event(Event.TO_INVENTORY, { "serial": serial, "tab": tab, "slot": slot }))


## Inventory [param tab] slot [param slot] (Cash or Deco only) back to the locker (spec 6): not worn, not the
## summoned pet, not a noMoveToLocker item.
static func _to_locker(server: GameServer, session: ClientSession, tab: int, slot: int) -> void:
	var character: ServerCharacter = session.character
	var slots: Dictionary = character.inventory.tabs.get(tab, { })
	var entry: Array = slots.get(slot, [])
	var item: ItemData = Assets.item(int(entry[0])) if not entry.is_empty() else null
	var refused: bool = (
		not session.in_cash_shop or entry.is_empty() or slot < 1 or tab not in [ItemData.Tab.CASH, ItemData.Tab.DECO]
		or get_locker(session).size() >= LOCKER_SIZE or (tab == ItemData.Tab.CASH and slot == character.pet_slot)
		or (item != null and int(item.info.get("noMoveToLocker", 0)) != 0)
	)
	if refused:
		session.send_to_client(Packet.cash_shop_event(Event.MOVE_FAILED, { }))
		return
	var data: Dictionary = (entry[2] as Dictionary).duplicate(true) if entry.size() > 2 else { }
	var expire: int = int(data.get(EXPIRE_KEY, 0))
	data.erase(EXPIRE_KEY)
	var record: Dictionary = {
		"serial": GameServer.make_serial(server.random),
		"item_id": int(entry[0]),
		"sn": 0,
		"count": int(entry[1]),
		"expire": expire,
		"data": data,
	}
	slots.erase(slot)
	get_locker(session).append(record)
	save_account(server, session)
	server.save_character(session)
	session.send_to_client(Packet.inventory_operation(tab, { slot: [int(entry[0]), 0] }))
	session.send_to_client(Packet.cash_shop_event(Event.TO_LOCKER, { "record": record.duplicate(true) }))


## Deletes locker record [param serial] (purchases aren't refunded).
static func _delete(server: GameServer, session: ClientSession, serial: int) -> void:
	var locker: Array = get_locker(session)
	var index: int = _find(locker, serial)
	if not session.in_cash_shop or index < 0:
		session.send_to_client(Packet.cash_shop_event(Event.MOVE_FAILED, { }))
		return
	locker.remove_at(index)
	save_account(server, session)
	session.send_to_client(Packet.cash_shop_event(Event.DELETED, { "serial": serial }))


## Deletes [param session]'s expired items (checked every [constant EXPIRY_CHECK_MS]): the inventory's (worn ones too)
## and the locker's; each is named to the client.
static func tick(server: GameServer, session: ClientSession) -> void:
	var character: ServerCharacter = session.character
	if character == null or server.now_ms < character.next_expiry_check_ms:
		return
	character.next_expiry_check_ms = server.now_ms + EXPIRY_CHECK_MS
	var now: int = int(Time.get_unix_time_from_system() * 1000.0)
	var look_changed: bool = false
	for tab: int in [
		ItemData.Tab.EQUIP,
		ItemData.Tab.USE,
		ItemData.Tab.SETUP,
		ItemData.Tab.ETC,
		ItemData.Tab.CASH,
		ItemData.Tab.DECO,
	]:
		var slots: Dictionary = character.inventory.tabs[tab]
		for slot: Variant in slots.keys():
			var entry: Array = slots[slot]
			var expire: int = int((entry[2] as Dictionary).get(EXPIRE_KEY, 0)) if entry.size() > 2 else 0
			if expire <= 0 or now < expire:
				continue
			slots.erase(slot)
			look_changed = look_changed or int(slot) < 0
			session.send_to_client(Packet.inventory_operation(tab, { slot: [int(entry[0]), 0] }))
			session.send_to_client(
				Packet.cash_shop_event(Event.EXPIRED, { "item_id": int(entry[0]), "in_shop": session.in_cash_shop })
			)
	if look_changed and session.field != null:
		session.field.broadcast_others(session, Packet.user_look(character.id, character.get_look()))
	var locker: Array = get_locker(session)
	for index: int in range(locker.size() - 1, -1, -1):
		var record: Dictionary = locker[index]
		var expire: int = int(record.get("expire", 0))
		if expire > 0 and now >= expire and not ServerPets.is_pet(int(record.get("item_id", 0))):
			locker.remove_at(index)
			session.send_to_client(
				Packet.cash_shop_event(
					Event.EXPIRED,
					{
						"item_id": int(record["item_id"]),
						"serial": int(record["serial"]),
						"in_shop": session.in_cash_shop,
					},
				)
			)
			save_account(server, session)


static func _find(locker: Array, serial: int) -> int:
	for index: int in locker.size():
		if int((locker[index] as Dictionary).get("serial", 0)) == serial:
			return index
	return -1


## Kept for server_commands.gd until it calls [method save_account].
static func _save_account(server: GameServer, session: ClientSession) -> void:
	save_account(server, session)


## Saves [param session]'s account data (its Maple Points, locker and the like) when there is a store.
static func save_account(server: GameServer, session: ClientSession) -> void:
	if session.account_id > 0 and server.store != null:
		server.store.save_account(session.account_id, session.account_data)
