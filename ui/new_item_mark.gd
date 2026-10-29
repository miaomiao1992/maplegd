## The inventory's one "new item" mark (ui-windows.md inventory rule 6; items.md 6): after each inventory change, an
## added or grown stack at a slot > 0 whose item's total held count went up is marked (the last such one in the
## change), replacing the old mark. The mark follows its item when moved, and goes when the item leaves, the stack at
## that slot shrinks, or the slot no longer holds that item; the inventory window's closing clears it too.
class_name NewItemMark
extends RefCounted

## The marked tab and slot (slot 0: no mark), its item and count.
var tab: int = 0
var slot: int = 0
var item_id: int = 0
var count: int = 0


func is_marked() -> bool:
	return slot > 0


func clear() -> void:
	tab = 0
	slot = 0
	item_id = 0
	count = 0


## Takes the change to [param changed_tab]: [param before] is the tab's slot → [item id, count, …] map before the
## change, [param after] after it, [param changed] the changed slots.
func note(changed_tab: int, before: Dictionary, after: Dictionary, changed: Array) -> void:
	var gained: int = 0
	for changed_slot: int in changed:
		var entry: Array = after.get(changed_slot, [])
		if changed_slot <= 0 or entry.is_empty() or int(entry[0]) == 0:
			continue
		var id: int = int(entry[0])
		var old: Array = before.get(changed_slot, [])
		var grew: bool = old.is_empty() or int(old[0]) != id or int(entry[1]) > int(old[1])
		if grew and _total(after, id) > _total(before, id):
			gained = changed_slot
	if gained != 0:
		tab = changed_tab
		slot = gained
		item_id = int(after[gained][0])
		count = int(after[gained][1])
		return
	if not is_marked() or tab != changed_tab or slot not in changed:
		return
	var here: Array = after.get(slot, [])
	if not here.is_empty() and int(here[0]) == item_id:
		if int(here[1]) < count:
			clear()
		else:
			count = int(here[1])
		return
	# Moved: a changed slot that now holds the item and didn't before.
	for changed_slot: int in changed:
		var entry: Array = after.get(changed_slot, [])
		var old: Array = before.get(changed_slot, [])
		if changed_slot > 0 and not entry.is_empty() and int(entry[0]) == item_id:
			if old.is_empty() or int(old[0]) != item_id:
				slot = changed_slot
				count = int(entry[1])
				return
	clear()


## How many of [param id] the tab holds, worn ones included: taking an equip off or swapping one gains nothing
## (the user, 2026-10-29).
static func _total(slots: Dictionary, id: int) -> int:
	var total: int = 0
	for at: int in slots:
		var entry: Array = slots[at]
		if not entry.is_empty() and int(entry[0]) == id:
			total += int(entry[1])
	return total
