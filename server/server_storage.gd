## The server's half of storage (decomp/spec/npcs.md "Storage"): talking to a storage keeper (an NPC with
## "trunkPut" in its data and no script) opens the character's storage; get, put, sort and meso requests are checked
## here and answered with the storage's contents or an error code. Storage belongs to the account in CW; the clone has
## no accounts yet, so each character keeps its own ([member ServerCharacter.storage]).
class_name ServerStorage
extends RefCounted

## Slots a new storage has (docs/roadmap/cw-systems.md 13: 50 per the Mr. Lee page; the 5-slot coupons up to 150
## aren't modeled).
const DEFAULT_SLOTS: int = 50
const MESO_CAP: int = ServerShops.MESO_CAP


## A new, empty storage: {"slots", "mesos", "items": tab → Array of [item id, count] or [item id, 1, stats]}.
static func make_storage() -> Dictionary:
	return { "slots": DEFAULT_SLOTS, "mesos": 0, "items": { } }


## Portable Storage (cash 5450000, "unlimited for 30 days": never used up; items.md "Portable Storage"): the
## storage window from its NPC 9090000 (no fee). Its 1-hour "useCooldown" starts when the window closes (M, per SP
## 6263) and is kept in real time on the character, so a relog doesn't reset it.
const PORTABLE_STORAGE: int = 5450000
const PORTABLE_STORAGE_NPC: int = 9090000


## Opens Portable Storage for the item in Cash [param slot]: refused (and the exclusive request freed) without the
## item, while dead or talking, or before its cooldown ends.
static func open_portable(session: ClientSession, slot: int) -> void:
	var character: ServerCharacter = session.character
	var entry: Array = character.inventory.tabs[ItemData.Tab.CASH].get(slot, [])
	var item: ItemData = Assets.item(PORTABLE_STORAGE)
	var now: int = int(Time.get_unix_time_from_system() * 1000.0)
	session.send_to_client(Packet.stat_changed({ }, true))
	if (
		entry.is_empty() or int(entry[0]) != PORTABLE_STORAGE or item == null
		or character.stats.hp <= 0 or character.conversation != null or now < character.portable_storage_ready
		or character.stats.level < int(item.info.get("reqLevel", 0))
	):
		return
	open(session, int(item.info.get("npc", PORTABLE_STORAGE_NPC)))


## Portable Storage closed: its cooldown starts.
static func start_portable_cooldown(session: ClientSession) -> void:
	var item: ItemData = Assets.item(PORTABLE_STORAGE)
	var seconds: int = int(item.info.get("useCooldown", 0)) if item != null else 0
	session.character.portable_storage_ready = int(Time.get_unix_time_from_system() * 1000.0) + seconds * 1000
	session.send_to_client(Packet.item_cooldown(PORTABLE_STORAGE, false, seconds * 1000))


## Whether NPC [param npc_id] keeps storage.
static func is_keeper(npc_id: int) -> bool:
	var npc: NpcData = Assets.npc(npc_id)
	return npc != null and npc.info.has("trunkPut")


## Opens storage at keeper [param npc_id].
static func open(session: ClientSession, npc_id: int) -> void:
	session.character.storage_npc = npc_id
	session.send_to_client(Packet.storage_result(Packet.STORAGE_OPENED, get_contents(session)))


## What the client shows: the keeper, the slot count, the mesos and the items per tab.
static func get_contents(session: ClientSession) -> Dictionary:
	var storage: Dictionary = session.character.storage
	return {
		"npc_id": session.character.storage_npc,
		"slots": int(storage["slots"]),
		"mesos": int(storage["mesos"]),
		"items": (storage["items"] as Dictionary).duplicate(true),
	}


## A storage request: get, put, sort, mesos or close.
static func handle(session: ClientSession, message: Dictionary) -> void:
	if session.character.storage_npc == 0:
		return
	var code: int
	match int(message.get("type", -1)):
		Packet.STORAGE_GET:
			code = _withdraw_item(session, message)
		Packet.STORAGE_PUT:
			code = _store_item(session, message)
		Packet.STORAGE_SORT:
			code = _sort(session)
		Packet.STORAGE_MESOS:
			code = _move_mesos(session, int(message.get("amount", 0)))
		Packet.STORAGE_CLOSE:
			close(session)
			return
		_:
			return
	var with_contents: bool = code in [
		Packet.STORAGE_GOT,
		Packet.STORAGE_PUT_DONE,
		Packet.STORAGE_SORTED,
		Packet.STORAGE_MESOS_DONE,
	]
	var contents: Dictionary = get_contents(session) if with_contents else { }
	if code == Packet.STORAGE_NO_FEE:
		contents = { "fee": _get_fee(session, "trunkPut") }
	session.send_to_client(Packet.storage_result(code, contents))


## Closes the character's storage (a map change, a disconnect).
static func close(session: ClientSession) -> void:
	if session.character.storage_npc == PORTABLE_STORAGE_NPC:
		start_portable_cooldown(session)
	session.character.storage_npc = 0


## The keeper's fee [param key] ("trunkPut" / "trunkGet"), once per request; a keeper of the character's active
## citizenship town ("citizenshipTown") takes 5 % per grade off the put fee (characters.md "Citizenship" 7).
static func _get_fee(session: ClientSession, key: String) -> int:
	var npc: NpcData = Assets.npc(session.character.storage_npc)
	if npc == null:
		return 0
	var fee: int = int(npc.info.get(key, 0))
	return (
		Citizenship.apply_discount(fee, get_citizen_discount(npc, ServerCitizenship.get_text(session.character)))
		if key == "trunkPut"
		else fee
	)


## The put discount (percent) keeper [param npc] gives a character with citizenship record [param citizenship].
static func get_citizen_discount(npc: NpcData, citizenship: String) -> int:
	var town: int = int(npc.info.get("citizenshipTown", 0))
	if town == 0 or Citizenship.get_active_town(citizenship) != town:
		return 0
	return Citizenship.get_storage_discount(Citizenship.get_active_grade(citizenship))


static func _count_items(storage: Dictionary) -> int:
	var count: int = 0
	for entries: Array in (storage["items"] as Dictionary).values():
		count += entries.size()
	return count


## Takes stored item [code]index[/code] of [code]tab[/code] ([code]quantity[/code] of a stack) into the inventory,
## for the keeper's get fee.
static func _withdraw_item(session: ClientSession, message: Dictionary) -> int:
	var storage: Dictionary = session.character.storage
	var tab: int = int(message.get("tab", 0))
	var entries: Array = (storage["items"] as Dictionary).get(tab, [])
	var index: int = int(message.get("index", -1))
	if index < 0 or index >= entries.size():
		return Packet.STORAGE_UNKNOWN_ERROR
	var entry: Array = entries[index]
	var item: ItemData = Assets.item(int(entry[0]))
	if item == null:
		return Packet.STORAGE_UNKNOWN_ERROR
	var quantity: int = clampi(int(message.get("quantity", 1)), 1, int(entry[1]))
	if int(item.info.get("only", 0)) != 0 and session.character.inventory.has(item.id):
		return Packet.STORAGE_ONE_OF_A_KIND
	var fee: int = _get_fee(session, "trunkGet")
	var stats: CharacterStats = session.character.stats
	if fee > stats.meso:
		return Packet.STORAGE_NO_MESOS
	var item_stats: Dictionary = entry[2] if entry.size() > 2 else { }
	var changed: Dictionary = session.character.inventory.add(item.id, quantity, item.get_slot_max(), item_stats)
	if changed.is_empty():
		return Packet.STORAGE_INVENTORY_FULL
	if quantity < int(entry[1]):
		entry[1] = int(entry[1]) - quantity
	else:
		entries.remove_at(index)
	if entries.is_empty():
		(storage["items"] as Dictionary).erase(tab)
	stats.meso -= fee
	session.send_to_client(Packet.inventory_operation(ItemData.get_tab(item.id), changed))
	if fee > 0:
		session.send_to_client(Packet.stat_changed(session.character.get_stat_values(["meso"])))
	return Packet.STORAGE_GOT


## Stores [code]quantity[/code] from an inventory slot (a rechargeable stack goes whole), for the keeper's put fee.
static func _store_item(session: ClientSession, message: Dictionary) -> int:
	var storage: Dictionary = session.character.storage
	var inventory: Inventory = session.character.inventory
	var tab: int = int(message.get("tab", 0))
	var slot: int = int(message.get("slot", 0))
	var held: Array = inventory.tabs.get(tab, { }).get(slot, [])
	if slot <= 0 or held.is_empty() or int(held[0]) != int(message.get("item_id", 0)):
		return Packet.STORAGE_UNKNOWN_ERROR
	var item: ItemData = Assets.item(int(held[0]))
	if item == null or _is_unstorable(item):
		return Packet.STORAGE_UNKNOWN_ERROR
	if _count_items(storage) >= int(storage["slots"]):
		return Packet.STORAGE_FULL
	var fee: int = _get_fee(session, "trunkPut")
	var stats: CharacterStats = session.character.stats
	if fee > stats.meso:
		return Packet.STORAGE_NO_FEE
	var quantity: int = (
		int(held[1])
		if ItemData.is_rechargeable(item.id)
		else clampi(int(message.get("quantity", 1)), 1, int(held[1]))
	)
	var entry: Array = [item.id, quantity]
	if held.size() > 2:
		entry.append((held[2] as Dictionary).duplicate(true))
	inventory.take(tab, slot, quantity)
	var items: Dictionary = storage["items"]
	if not items.has(tab):
		items[tab] = []
	(items[tab] as Array).append(entry)
	stats.meso -= fee
	var left: Array = inventory.tabs.get(tab, { }).get(slot, [])
	session.send_to_client(Packet.inventory_operation(tab, { slot: left if not left.is_empty() else [item.id, 0] }))
	if fee > 0:
		session.send_to_client(Packet.stat_changed(session.character.get_stat_values(["meso"])))
	return Packet.STORAGE_PUT_DONE


## Items the client marks as unstorable (npcs.md "Storage" 4): trade-blocked, storage-blocked and quest items.
static func _is_unstorable(item: ItemData) -> bool:
	return int(item.info.get("tradeBlock", 0)) != 0 or int(item.info.get("quest", 0)) != 0


## Sorts every stored tab by item id.
static func _sort(session: ClientSession) -> int:
	for entries: Array in (session.character.storage["items"] as Dictionary).values():
		entries.sort_custom(
			func(a: Array, b: Array) -> bool:
				return int(a[0]) < int(b[0]),
		)
	return Packet.STORAGE_SORTED


## Withdraws [param amount] mesos (> 0) or deposits −amount (< 0), neither side past the cap (npcs.md "Storage" 8).
static func _move_mesos(session: ClientSession, amount: int) -> int:
	var storage: Dictionary = session.character.storage
	var stats: CharacterStats = session.character.stats
	var stored: int = int(storage["mesos"])
	if amount == 0:
		return Packet.STORAGE_UNKNOWN_ERROR
	if amount > 0:
		if amount > stored:
			return Packet.STORAGE_UNKNOWN_ERROR
		if stats.meso + amount > MESO_CAP:
			return Packet.STORAGE_MESO_LIMIT
	else:
		if -amount > stats.meso:
			return Packet.STORAGE_NO_MESOS
		if stored - amount > MESO_CAP:
			return Packet.STORAGE_CANT_STORE_MESOS
	storage["mesos"] = stored - amount
	stats.meso += amount
	session.send_to_client(Packet.stat_changed(session.character.get_stat_values(["meso"])))
	return Packet.STORAGE_MESOS_DONE
