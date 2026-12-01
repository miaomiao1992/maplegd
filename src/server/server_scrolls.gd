## The server's half of scrolling (decomp/spec/items.md "Scrolling", "Scroll outcome"): it re-checks the request
## (a scroll in the Use slot, an equip at the position, the category, the equip level range and an upgrade slot
## left), takes the scroll, rolls success then, on a failure with "cursed", destruction, and answers with the
## inventory updates and the result to the whole map. Any result but "can't use" spends one upgrade slot; a success
## also adds the scroll's stats and counts one upgrade (the classic rule; the client never changes the item).
## An equip with no upgrade slot left gets no result at all: the request is only released, so nothing plays and
## nothing is said (live).
class_name ServerScrolls
extends RefCounted


## Handles [param session]'s scroll request ([param message]: "scroll_slot", "tab", "position") in [param field].
static func use(field: ServerField, session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var scroll_slot: int = int(message.get("scroll_slot", 0))
	var tab: int = int(message.get("tab", ItemData.Tab.EQUIP))
	var position: int = int(message.get("position", 0))
	var use_slots: Dictionary = character.inventory.tabs.get(ItemData.Tab.USE, { })
	var equips: Dictionary = character.inventory.tabs.get(tab, { })
	var scroll_entry: Array = use_slots.get(scroll_slot, [])
	var equip_entry: Array = equips.get(position, [])
	# A worn equip only (items.md "Scrolling" 0); a refusal goes to the requester alone.
	if position >= 0 or not _can_use(character, tab, scroll_entry, equip_entry):
		session.send_to_client(InventoryPackets.inventory_operation(ItemData.Tab.USE, { }, true))
		session.send_to_client(InventoryPackets.scroll_result(character.id, Scrolls.Result.CANNOT_USE, 0, 0))
		return
	if int((equip_entry[2] as Dictionary).get(EquipSlots.UPGRADE_SLOTS, 0)) <= 0:
		session.send_to_client(InventoryPackets.inventory_operation(ItemData.Tab.USE, { }, true))
		return
	var scroll_id: int = int(scroll_entry[0])
	var equip_id: int = int(equip_entry[0])
	var info: Dictionary = Assets.item(scroll_id).info
	GameServer.consume(session, ItemData.Tab.USE, scroll_slot)
	# An admin's sure scrolls always succeed.
	var result: Scrolls.Result = (
		Scrolls.Result.SUCCEEDED
		if character.dev.sure_scrolls
		else roll(int(info.get("success", 0)), int(info.get("cursed", 0)), field.get_random())
	)
	var stats: Dictionary = equip_entry[2]
	if result == Scrolls.Result.DESTROYED:
		equips.erase(position)
		session.send_to_client(InventoryPackets.inventory_operation(tab, { position: [equip_id, 0] }, true))
	else:
		stats[EquipSlots.UPGRADE_SLOTS] = int(stats.get(EquipSlots.UPGRADE_SLOTS, 0)) - 1
		if result == Scrolls.Result.SUCCEEDED:
			stats[EquipSlots.UPGRADES] = int(stats.get(EquipSlots.UPGRADES, 0)) + 1
			for key: String in EquipSlots.STAT_KEYS:
				if int(info.get(key, 0)) != 0:
					stats[key] = maxi(int(stats.get(key, 0)) + int(info[key]), 0)
		session.send_to_client(
			InventoryPackets.inventory_operation(tab, { position: equip_entry.duplicate(true) }, true)
		)
	field.broadcast_scroll_result(character.id, result, scroll_id, equip_id)


## The outcome of a scroll with [param success] % and [param cursed] % (items.md "Scroll outcome"): success when
## the first roll is under it, else destroyed when the second roll is under "cursed", else failed. The rolls come
## from [param random].
static func roll(success: int, cursed: int, random: RandomNumberGenerator) -> Scrolls.Result:
	if random.randi() % 100 < success:
		return Scrolls.Result.SUCCEEDED
	if cursed > 0 and random.randi() % 100 < cursed:
		return Scrolls.Result.DESTROYED
	return Scrolls.Result.FAILED


## The server's re-check: a scroll (204xxxx) and an equip with its stats, the category match ((scroll id % 10000)
## / 100 = (equip id / 10000) % 100) and the equip's reqLevel within the scroll's range.
static func _can_use(character: ServerCharacter, tab: int, scroll_entry: Array, equip_entry: Array) -> bool:
	if character.stats.hp <= 0 or not tab in [ItemData.Tab.EQUIP, ItemData.Tab.DECO]:
		return false
	if scroll_entry.is_empty() or equip_entry.size() < 3:
		return false
	var scroll_id: int = int(scroll_entry[0])
	var equip_id: int = int(equip_entry[0])
	var scroll: ItemData = Assets.item(scroll_id)
	var equip: ItemData = Assets.item(equip_id)
	@warning_ignore("integer_division")
	if scroll == null or equip == null or scroll_id / 10000 != Scrolls.SCROLL_PREFIX:
		return false
	@warning_ignore("integer_division")
	if (scroll_id % 10000) / 100 != (equip_id / 10000) % 100:
		return false
	var required: int = int(equip.info.get("reqLevel", 0))
	var low: int = int(scroll.info.get("reqEquipLevelMin", 0))
	var high: int = int(scroll.info.get("reqEquipLevelMax", 0))
	return not ((low > 0 and required < low) or (high > 0 and required > high))
