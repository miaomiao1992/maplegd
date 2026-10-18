## A character's inventory on the server: five tabs of slots, each holding an item id and a count.
class_name Inventory
extends RefCounted

## Slots per tab. Classic World's base count isn't published (its tabs expand by 5 up to 150); v83's 24 is
## assumed.
const SLOTS_PER_TAB: int = 24

## Tab → slot index (1-based) → [item id, count]. Empty slots are absent.
var tabs: Dictionary[int, Dictionary] = {}


func _init() -> void:
	for tab: int in ItemData.Tab.values():
		tabs[tab] = {}


## Adds [param count] of item [param item_id], each slot holding at most [param slot_max]: into its partly
## filled stacks first, then free slots, lowest first. Returns the slots it changed (slot → [item id, count]),
## or an empty dictionary (and adds nothing) when it doesn't fit.
func add(item_id: int, count: int, slot_max: int) -> Dictionary:
	var slots: Dictionary = tabs[ItemData.get_tab(item_id)]
	var room: int = 0
	for slot: int in range(1, SLOTS_PER_TAB + 1):
		if not slots.has(slot):
			room += slot_max
		elif int(slots[slot][0]) == item_id:
			room += maxi(slot_max - int(slots[slot][1]), 0)
	if room < count:
		return {}
	var changed: Dictionary = {}
	var left: int = count
	for slot: int in range(1, SLOTS_PER_TAB + 1):
		if left <= 0:
			break
		if slots.has(slot) and int(slots[slot][0]) == item_id and int(slots[slot][1]) < slot_max:
			var added: int = mini(slot_max - int(slots[slot][1]), left)
			slots[slot] = [item_id, int(slots[slot][1]) + added]
			changed[slot] = slots[slot]
			left -= added
	for slot: int in range(1, SLOTS_PER_TAB + 1):
		if left <= 0:
			break
		if not slots.has(slot):
			var added: int = mini(slot_max, left)
			slots[slot] = [item_id, added]
			changed[slot] = slots[slot]
			left -= added
	return changed
