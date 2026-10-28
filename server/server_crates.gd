## Opening Mystery Fashion Crates (decomp/spec/items.md "Beauty, crates and stamps" 6): Draw 1 opens one crate, Draw
## All up to [constant MAX_DRAW] of the same crate (the clicked stack first, then the others in slot order). Each
## needs a free Deco slot (the client asks first, SP 1253). Every crate gives one item of the opener's gender, picked
## by Nexon's published rates ([method Crates.get_crates]); its tier (0 common, 1 advanced) is the server's
## choice: the clone marks the crate's lowest-rate items advanced (the RE's L rule). A won item is exchangeable for
## Aurora Stamps until it's worn ([constant Crates.EXCHANGEABLE_KEY] in its data). The result lists the items with their
## tiers and the crates left.
class_name ServerCrates
extends RefCounted

const MAX_DRAW: int = 5


## In the Cash Shop: opens [param count] crates of the kind of locker record [param serial] (that record first, then
## the others), the won items going into the locker (the shop's own storage; where CW puts them isn't pinned, M).
static func open_in_locker(server: GameServer, session: ClientSession, serial: int, count: int) -> void:
	var locker: Array = ServerCashShop.get_locker(session)
	var crate_id: int = 0
	for record: Variant in locker:
		if int((record as Dictionary).get("serial", 0)) == serial:
			crate_id = int(record["item_id"])
	count = clampi(count, 1, MAX_DRAW)
	var owned: int = _count_in_locker(locker, crate_id)
	if (
		not session.in_cash_shop or not Crates.is_crate(crate_id)
		or owned < count or locker.size() + count > ServerCashShop.LOCKER_SIZE
	):
		session.send_to_client(
			CashShopPackets.cash_shop_event(CashShopRules.Event.CRATE_FAILED, { "reason": Crates.NOT_A_CRATE })
		)
		return
	# The named record first, then the others in locker order.
	var order: Array = locker.filter(
		func(record: Dictionary) -> bool:
			return int(record.get("item_id", 0)) == crate_id,
	)
	order.sort_custom(
		func(a: Dictionary, _b: Dictionary) -> bool:
			return int(a.get("serial", 0)) == serial,
	)
	var left: int = count
	for record: Dictionary in order:
		if left <= 0:
			break
		var taken: int = mini(left, int(record.get("count", 1)))
		record["count"] = int(record.get("count", 1)) - taken
		left -= taken
		if int(record["count"]) <= 0:
			locker.erase(record)
	var won: Array = []
	for draw: int in count:
		var pick: Dictionary = pick_item(crate_id, session.character.stats.gender, server.random)
		var item: ItemData = Assets.item(int(pick.get("item_id", 0)))
		if item == null:
			continue
		var stats: Dictionary = EquipSlots.make_stats(item.info)
		stats[Crates.EXCHANGEABLE_KEY] = true
		# The Aurora crate's prizes carry the Aurora badge (the user, 2026-10-28: the others don't).
		if crate_id == Crates.AURORA_CRATE:
			stats[Crates.AURORA_KEY] = true
		locker.append(
			{
				"serial": GameServer.make_serial(server.random),
				"item_id": item.id,
				"sn": 0,
				"count": 1,
				"expire": 0,
				"data": stats,
			}
		)
		won.append([item.id, int(pick.get("tier", 0))])
	ServerCashShop.save_account(server, session)
	session.send_to_client(
		CashShopPackets.cash_shop_event(CashShopRules.Event.LOCKER, { "records": locker.duplicate(true) })
	)
	session.send_to_client(
		CashShopPackets.cash_shop_event(
			CashShopRules.Event.CRATE_RESULT,
			{ "crate_id": crate_id, "items": won, "left": _count_in_locker(locker, crate_id) },
		)
	)


static func _count_in_locker(locker: Array, crate_id: int) -> int:
	var owned: int = 0
	for record: Variant in locker:
		if int((record as Dictionary).get("item_id", 0)) == crate_id:
			owned += int(record.get("count", 1))
	return owned


## Opens [param count] crates of the kind in Cash slot [param slot].
static func open(server: GameServer, session: ClientSession, slot: int, count: int) -> void:
	var character: ServerCharacter = session.character
	var inventory: Inventory = character.inventory
	var cash: Dictionary = inventory.tabs[ItemData.Tab.CASH]
	var crate_id: int = int((cash.get(slot, [0]) as Array)[0])
	count = clampi(count, 1, MAX_DRAW)
	if session.in_cash_shop or slot < 1 or not Crates.is_crate(crate_id) or inventory.count_item(crate_id) < count:
		session.send_to_client(
			CashShopPackets.cash_shop_event(CashShopRules.Event.CRATE_FAILED, { "reason": Crates.NOT_A_CRATE })
		)
		return
	var free: int = 0
	for deco_slot: int in range(1, inventory.get_slot_count(ItemData.Tab.DECO) + 1):
		if not inventory.tabs[ItemData.Tab.DECO].has(deco_slot):
			free += 1
	if free < count:
		session.send_to_client(
			CashShopPackets.cash_shop_event(
				CashShopRules.Event.CRATE_FAILED,
				{ "reason": Crates.NO_ROOM, "count": count },
			)
		)
		return
	# The crates: the clicked stack first, then the others (take() keeps each stack's expiry).
	var stacks: Array = [slot]
	var others: Array = cash.keys().filter(
		func(other: Variant) -> bool:
			return int(other) > 0 and int(other) != slot and int((cash[other] as Array)[0]) == crate_id,
	)
	others.sort()
	stacks.append_array(others)
	var left: int = count
	var changed_cash: Dictionary = { }
	for stack: Variant in stacks:
		if left <= 0:
			break
		var taken: Array = inventory.take(ItemData.Tab.CASH, int(stack), left)
		left -= int(taken[1])
		changed_cash[int(stack)] = cash.get(int(stack), [crate_id, 0])
	session.send_to_client(InventoryPackets.inventory_operation(ItemData.Tab.CASH, changed_cash))
	var won: Array = []
	var changed_deco: Dictionary = { }
	for draw: int in count:
		var pick: Dictionary = pick_item(crate_id, character.stats.gender, server.random)
		var item_id: int = int(pick.get("item_id", 0))
		var item: ItemData = Assets.item(item_id)
		if item == null:
			continue
		var stats: Dictionary = EquipSlots.make_stats(item.info)
		stats[Crates.EXCHANGEABLE_KEY] = true
		# The Aurora crate's prizes carry the Aurora badge (the user, 2026-10-28: the others don't).
		if crate_id == Crates.AURORA_CRATE:
			stats[Crates.AURORA_KEY] = true
		var added: Dictionary = inventory.add(item_id, 1, 1, stats)
		changed_deco.merge(added, true)
		won.append([item_id, int(pick.get("tier", 0))])
	session.send_to_client(InventoryPackets.inventory_operation(ItemData.Tab.DECO, changed_deco))
	server.save_character(session)
	session.send_to_client(
		CashShopPackets.cash_shop_event(
			CashShopRules.Event.CRATE_RESULT,
			{ "crate_id": crate_id, "items": won, "left": inventory.count_item(crate_id) },
		)
	)


## One item of [param crate_id] for [param gender] (0 male, 1 female), weighted by its rate: {"item_id", "tier"}.
static func pick_item(crate_id: int, gender: int, random: RandomNumberGenerator = null) -> Dictionary:
	var entries: Array = Crates.get_crates().get(crate_id, [])
	var lowest: float = INF
	var total: float = 0.0
	var fitting: Array = []
	for entry: Variant in entries:
		var rate: float = float((entry as Dictionary).get("rate", 0.0))
		lowest = minf(lowest, rate)
		var entry_gender: int = int(entry.get("gender", 2))
		if entry_gender == 2 or entry_gender == gender:
			fitting.append(entry)
			total += rate
	if fitting.is_empty():
		return { }
	var roll: float = (random.randf() if random != null else randf()) * total
	var chosen: Dictionary = fitting[-1]
	for entry: Dictionary in fitting:
		roll -= float(entry.get("rate", 0.0))
		if roll < 0.0:
			chosen = entry
			break
	return { "item_id": int(chosen["item_id"]), "tier": 1 if float(chosen.get("rate", 0.0)) <= lowest else 0 }
