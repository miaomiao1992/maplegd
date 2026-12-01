## Inventory and item use's messages (items.md): moves, drops, sorting, cooldowns, slots, scrolls and the special
## consumables (Portable Storage, effect, script, reset and weather items).
## The ops stay in [Packet], the op registry.
class_name InventoryPackets
extends RefCounted


static func scroll(scroll_slot: int, tab: int, position: int) -> Dictionary:
	return { "op": Packet.SCROLL, "scroll_slot": scroll_slot, "tab": tab, "position": position }


static func scroll_result(character_id: int, result: int, scroll_id: int, equip_id: int) -> Dictionary:
	return {
		"op": Packet.SCROLL_RESULT,
		"character_id": character_id,
		"result": result,
		"scroll_id": scroll_id,
		"equip_id": equip_id,
	}


## Item [param item_id]'s cooldown (or its shared group's) started, lasting [param duration_ms], or ended
## ([param removed]).
static func item_cooldown(item_id: int, removed: bool, duration_ms: int = 0) -> Dictionary:
	return { "op": Packet.ITEM_COOLDOWN, "item_id": item_id, "removed": removed, "duration_ms": duration_ms }


## Gathers ([param op] [constant Packet.GATHER_ITEMS]) or sorts ([constant Packet.SORT_ITEMS]) inventory [param tab].
static func arrange_items(op: int, tab: int) -> Dictionary:
	return { "op": op, "tab": tab }


static func portable_storage(slot: int) -> Dictionary:
	return { "op": Packet.PORTABLE_STORAGE, "slot": slot }


static func effect_item_use(item_id: int, slot: int) -> Dictionary:
	return { "op": Packet.EFFECT_ITEM_USE, "item_id": item_id, "slot": slot }


static func effect_item(character_id: int, item_id: int) -> Dictionary:
	return { "op": Packet.EFFECT_ITEM, "character_id": character_id, "item_id": item_id }


static func script_item(tab: int, slot: int, item_id: int) -> Dictionary:
	return { "op": Packet.SCRIPT_ITEM, "tab": tab, "slot": slot, "item_id": item_id }


static func inventory_slots(counts: Dictionary) -> Dictionary:
	return { "op": Packet.INVENTORY_SLOTS, "counts": counts.duplicate() }


static func stat_reset(slot: int, item_id: int) -> Dictionary:
	return { "op": Packet.STAT_RESET, "slot": slot, "item_id": item_id }


static func stat_reset_result(item_id: int, success: bool) -> Dictionary:
	return { "op": Packet.STAT_RESET_RESULT, "item_id": item_id, "success": success }


static func weather_use(slot: int, item_id: int, text: String) -> Dictionary:
	return { "op": Packet.WEATHER_USE, "slot": slot, "item_id": item_id, "text": text }


static func weather(item_id: int, character_name: String = "", text: String = "", seconds: int = 0) -> Dictionary:
	return { "op": Packet.WEATHER, "item_id": item_id, "name": character_name, "text": text, "seconds": seconds }


static func use_item(slot: int, item_id: int) -> Dictionary:
	return { "op": Packet.USE_ITEM, "slot": slot, "item_id": item_id }


## The character's inventory now holds [param slots] in [param tab] (slot index → [item id, count]);
## [param exclusive] clears the client's pending exclusive request, like the stat change's flag.
## [param on_enter] marks the whole tab sent on entering a map: it marks nothing new.
static func inventory_operation(
	tab: int,
	slots: Dictionary,
	exclusive: bool = false,
	on_enter: bool = false,
) -> Dictionary:
	var message: Dictionary = { "op": Packet.INVENTORY_OPERATION, "tab": tab, "slots": slots, "exclusive": exclusive }
	if on_enter:
		message["on_enter"] = true
	return message


## Moves the item in [param tab] slot [param source] to [param destination] (0 drops [param count] of it where the
## character stands at ([param x], [param y]); −1 moves the whole stack).
static func item_move(tab: int, source: int, destination: int, count: int, x: int = 0, y: int = 0) -> Dictionary:
	return {
		"op": Packet.ITEM_MOVE,
		"tab": tab,
		"source": source,
		"destination": destination,
		"count": count,
		"x": x,
		"y": y,
	}


static func meso_drop(amount: int, x: int, y: int) -> Dictionary:
	return { "op": Packet.MESO_DROP, "amount": amount, "x": x, "y": y }
