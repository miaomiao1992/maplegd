## Opening Mystery Fashion Crates (decomp/spec/items.md "Beauty, crates and stamps" 6): Draw 1 opens one crate, Draw
## All up to [constant MAX_DRAW] of the same crate (the clicked stack first, then the others in slot order). Each
## needs a free Deco slot (the client asks first, SP 1253). Every crate gives one item of the opener's gender, picked
## by Nexon's published rates ([method ServerCashShop.get_crates]); its tier (0 common, 1 advanced) is the server's
## choice: the clone marks the crate's lowest-rate items advanced (the RE's L rule). A won item is exchangeable for
## Aurora Stamps until it's worn ([constant EXCHANGEABLE_KEY] in its data). The result lists the items with their
## tiers and the crates left.
class_name ServerCrates
extends RefCounted

const MAX_DRAW: int = 5
## Failure reasons.
const NOT_A_CRATE: int = 1
const NO_ROOM: int = 2
## The won item's data flag: it can still be traded for Aurora Stamps (CW: the server's attribute bits 0x10 and
## 0x200, cleared when worn).
const EXCHANGEABLE_KEY: String = "exchangeable"


## Whether [param item_id] is a crate with known contents.
static func is_crate(item_id: int) -> bool:
	return ServerCashShop.get_crates().has(item_id)


## Opens [param count] crates of the kind in Cash slot [param slot].
static func open(server: GameServer, session: ClientSession, slot: int, count: int) -> void:
	var character: ServerCharacter = session.character
	var inventory: Inventory = character.inventory
	var cash: Dictionary = inventory.tabs[ItemData.Tab.CASH]
	var crate_id: int = int((cash.get(slot, [0]) as Array)[0])
	count = clampi(count, 1, MAX_DRAW)
	if session.in_cash_shop or slot < 1 or not is_crate(crate_id) or inventory.count_item(crate_id) < count:
		session.send_to_client(Packet.cash_shop_event(ServerCashShop.Event.CRATE_FAILED, {"reason": NOT_A_CRATE}))
		return
	var free: int = 0
	for deco_slot: int in range(1, Inventory.SLOTS_PER_TAB + 1):
		if not inventory.tabs[ItemData.Tab.DECO].has(deco_slot):
			free += 1
	if free < count:
		session.send_to_client(Packet.cash_shop_event(ServerCashShop.Event.CRATE_FAILED, {"reason": NO_ROOM,
				"count": count}))
		return
	# The crates: the clicked stack first, then the others (take() keeps each stack's expiry).
	var stacks: Array = [slot]
	var others: Array = cash.keys().filter(func(other: Variant) -> bool:
		return int(other) > 0 and int(other) != slot and int((cash[other] as Array)[0]) == crate_id)
	others.sort()
	stacks.append_array(others)
	var left: int = count
	var changed_cash: Dictionary = {}
	for stack: Variant in stacks:
		if left <= 0:
			break
		var taken: Array = inventory.take(ItemData.Tab.CASH, int(stack), left)
		left -= int(taken[1])
		changed_cash[int(stack)] = cash.get(int(stack), [crate_id, 0])
	session.send_to_client(Packet.inventory_operation(ItemData.Tab.CASH, changed_cash))
	var won: Array = []
	var changed_deco: Dictionary = {}
	for draw: int in count:
		var pick: Dictionary = pick_item(crate_id, character.stats.gender)
		var item_id: int = int(pick.get("item_id", 0))
		var item: ItemData = Assets.item(item_id)
		if item == null:
			continue
		var stats: Dictionary = EquipSlots.make_stats(item.info)
		stats[EXCHANGEABLE_KEY] = true
		var added: Dictionary = inventory.add(item_id, 1, 1, stats)
		changed_deco.merge(added, true)
		won.append([item_id, int(pick.get("tier", 0))])
	session.send_to_client(Packet.inventory_operation(ItemData.Tab.DECO, changed_deco))
	server.save_character(session)
	session.send_to_client(Packet.cash_shop_event(ServerCashShop.Event.CRATE_RESULT, {"crate_id": crate_id,
		"items": won, "left": inventory.count_item(crate_id)}))


## One item of [param crate_id] for [param gender] (0 male, 1 female), weighted by its rate: {"item_id", "tier"}.
static func pick_item(crate_id: int, gender: int, random: RandomNumberGenerator = null) -> Dictionary:
	var entries: Array = ServerCashShop.get_crates().get(crate_id, [])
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
		return {}
	var roll: float = (random.randf() if random != null else randf()) * total
	var chosen: Dictionary = fitting[-1]
	for entry: Dictionary in fitting:
		roll -= float(entry.get("rate", 0.0))
		if roll < 0.0:
			chosen = entry
			break
	return {"item_id": int(chosen["item_id"]), "tier": 1 if float(chosen.get("rate", 0.0)) <= lowest else 0}
