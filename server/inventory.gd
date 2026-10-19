## A character's inventory on the server: six tabs of slots (Classic World adds Decoration), each holding an
## item id and a count.
class_name Inventory
extends RefCounted

## Slots per tab a new character starts with (Classic World, per the user; expanding to 150 isn't modeled, and
## the expansion step isn't in the spec).
const SLOTS_PER_TAB: int = 30

## Tab → slot index (1-based) → [item id, count]. Empty slots are absent.
var tabs: Dictionary[int, Dictionary] = {}


func _init() -> void:
	for tab: int in ItemData.Tab.values():
		tabs[tab] = {}


## Whether any slot holds item [param item_id].
func has(item_id: int) -> bool:
	for slot: Array in tabs[ItemData.get_tab(item_id)].values():
		if int(slot[0]) == item_id:
			return true
	return false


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
