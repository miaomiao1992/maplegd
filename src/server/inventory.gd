## A character's inventory on the server: six tabs of slots (Classic World adds Decoration), each holding an
## item id and a count, and for equipment its own stats ([item id, 1, stats]; [method EquipSlots.make_stats]).
## Worn equipment sits in the Equip tab at negative positions (−slot; decomp/spec/items.md "Equipment" 1).
class_name Inventory
extends RefCounted

## Slots per tab a new character starts with (Classic World); the Selective 5-slot Coupon adds 5 to Equip, Use, Set-up
## or Etc, up to [constant MAX_SLOTS] (items.md "Special consumables" 5).
const SLOTS_PER_TAB: int = 30
const MAX_SLOTS: int = 150
## The Cash and Deco tabs start with every slot (live, 2026-10-28).
const FULL_TABS: Array[int] = [ItemData.Tab.CASH, ItemData.Tab.DECO]

## Tab → slot index (1-based; negative for worn equipment) → [item id, count] or [item id, 1, stats]. Empty slots
## are absent.
var tabs: Dictionary[int, Dictionary] = { }
## Tabs with more than [constant SLOTS_PER_TAB] slots: tab → slots.
var slot_counts: Dictionary[int, int] = { }


func _init() -> void:
	for tab: int in ItemData.Tab.values():
		tabs[tab] = { }


## How many slots [param tab] has.
func get_slot_count(tab: int) -> int:
	return int(slot_counts.get(tab, get_default_slot_count(tab)))


## How many slots [param tab] starts with: [constant MAX_SLOTS] for the Cash and Deco tabs, else
## [constant SLOTS_PER_TAB].
static func get_default_slot_count(tab: int) -> int:
	return MAX_SLOTS if tab in FULL_TABS else SLOTS_PER_TAB


## Whether any slot holds item [param item_id].
func has(item_id: int) -> bool:
	for slot: Array in tabs[ItemData.get_tab(item_id)].values():
		if int(slot[0]) == item_id:
			return true
	return false


## How many of item [param item_id] the inventory holds (worn equipment not counted).
func count_item(item_id: int) -> int:
	return count_in(tabs, item_id)


## How many of item [param item_id] the inventory [param inventory_tabs] ([member tabs]' form) holds in the item's
## tab; worn equipment (negative positions) counts only with [param worn].
static func count_in(inventory_tabs: Dictionary, item_id: int, worn: bool = false) -> int:
	var total: int = 0
	var slots: Dictionary = inventory_tabs.get(ItemData.get_tab(item_id), { })
	for slot: Variant in slots:
		if (worn or int(slot) > 0) and int(slots[slot][0]) == item_id:
			total += int(slots[slot][1])
	return total


## A new item's own data: an equip's stats ([method EquipSlots.make_stats], no variance), none for other items.
static func make_item_stats(item: ItemData) -> Dictionary:
	return EquipSlots.make_stats(item.info) if EquipSlots.get_slot(item.id) != 0 else { }


## Moves the stack in [param tab] slot [param source] to [param destination] (decomp/spec/items.md 7: the server
## swaps or merges): onto an empty slot it moves, onto the same item it merges up to [param slot_max] (the rest stays),
## onto another item they swap. Returns the changed slots (slot → [item id, count], count 0 for emptied ones), or
## an empty dictionary when nothing moves.
func move(tab: int, source: int, destination: int, slot_max: int) -> Dictionary:
	var slots: Dictionary = tabs.get(tab, { })
	if source == destination or not slots.has(source) or destination < 1 or destination > get_slot_count(tab):
		return { }
	var moving: Array = slots[source]
	var changed: Dictionary = { }
	if not slots.has(destination):
		slots[destination] = moving
		slots.erase(source)
		changed[source] = []
	# Stacks merge only when neither carries data of its own (a bought item's expiry, an equip's stats); stars never
	# merge (each stack is recharged on its own; classic servers).
	elif (
		int(slots[destination][0]) == int(moving[0]) and slot_max > 1 and moving.size() == 2
		and (slots[destination] as Array).size() == 2 and not ItemData.is_rechargeable(int(moving[0]))
	):
		var room: int = maxi(slot_max - int(slots[destination][1]), 0)
		var added: int = mini(room, int(moving[1]))
		if added == 0:
			return { }
		slots[destination] = [int(moving[0]), int(slots[destination][1]) + added]
		var left: int = int(moving[1]) - added
		if left > 0:
			slots[source] = [int(moving[0]), left]
		else:
			slots.erase(source)
		changed[source] = [int(moving[0]), left] if left > 0 else []
	else:
		slots[source] = slots[destination]
		slots[destination] = moving
		changed[source] = slots[source]
	changed[destination] = slots[destination]
	return changed


## Rearranges [param tab] (decomp/spec/items.md 11; the server's rules aren't in the client, these are the classic
## ones): stacks of the same item merge up to [param get_slot_max] (item id → stack size) and everything moves to
## the lowest slots, in slot order ([param sorted] false: Gather) or by item id ([param sorted] true: Sort). Worn
## equipment stays; equipment keeps its stats. Returns every slot that changed (count 0 for emptied ones).
func arrange(tab: int, sorted: bool, get_slot_max: Callable) -> Dictionary:
	var slots: Dictionary = tabs.get(tab, { })
	var order: Array = slots.keys().filter(
		func(slot: int) -> bool:
			return slot > 0,
	)
	order.sort()
	# Merge into the first stack of each item, in slot order.
	var stacks: Array[Array] = []
	for slot: int in order:
		var item_id: int = int(slots[slot][0])
		var count: int = int(slots[slot][1])
		if slots[slot].size() > 2 or ItemData.is_rechargeable(item_id):
			stacks.append(slots[slot])
			continue
		var slot_max: int = get_slot_max.call(item_id)
		for stack: Array in stacks:
			if count <= 0:
				break
			if stack.size() == 2 and stack[0] == item_id and stack[1] < slot_max:
				var moved: int = mini(slot_max - stack[1], count)
				stack[1] += moved
				count -= moved
		if count > 0:
			stacks.append([item_id, count])
	if sorted:
		# sort_custom isn't stable: ties (same item id) keep their slot order through the original index.
		var indices: Array = range(stacks.size())
		indices.sort_custom(
			func(a: int, b: int) -> bool:
				if stacks[a][0] != stacks[b][0]:
					return stacks[a][0] < stacks[b][0]
				return a < b,
		)
		var by_id: Array[Array] = []
		for index: int in indices:
			by_id.append(stacks[index])
		stacks = by_id
	var changed: Dictionary = { }
	for slot: int in order:
		changed[slot] = []
		slots.erase(slot)
	for index: int in stacks.size():
		slots[index + 1] = stacks[index]
		changed[index + 1] = stacks[index]
	return changed


## Takes [param count] of the stack in [param tab] slot [param slot] (all of it when larger). Returns the taken
## [item id, count], empty when the slot is empty.
## [br][param keep_empty] holds an emptied rechargeable (throwing stars, bullets) in its slot at count 0 instead of
## clearing it: firing the last star leaves the stack behind for a shop to recharge (items.md "Ammo" 4). Taking one
## away for good (a sale, a drop, a trade) leaves it out, and the slot clears like any other.
func take(tab: int, slot: int, count: int, keep_empty: bool = false) -> Array:
	var slots: Dictionary = tabs.get(tab, { })
	if not slots.has(slot):
		return []
	var item_id: int = int(slots[slot][0])
	var taken: int = clampi(count, 1, int(slots[slot][1]))
	var left: int = int(slots[slot][1]) - taken
	if left > 0 or (keep_empty and ItemData.is_rechargeable(item_id)):
		# What is left keeps its data (a bought item's expiry).
		slots[slot] = [item_id, left] + ((slots[slot] as Array).slice(2) if (slots[slot] as Array).size() > 2 else [])
	else:
		slots.erase(slot)
	return [item_id, taken]


## The first free slot of [param tab] (0 when it's full), skipping [param taken].
func get_free_slot(tab: int, taken: Array = []) -> int:
	for slot: int in range(1, get_slot_count(tab) + 1):
		if not tabs[tab].has(slot) and slot not in taken:
			return slot
	return 0


## The worn equipment: position (negative) → [item id, 1, stats].
func get_equipped() -> Dictionary:
	var equipped: Dictionary = { }
	for tab: int in [ItemData.Tab.EQUIP, ItemData.Tab.DECO]:
		for slot: int in tabs[tab]:
			if slot < 0:
				equipped[slot] = tabs[tab][slot]
	return equipped


## Takes [param count] of item [param item_id] from its tab, lowest slots first. Returns the slots it changed
## (slot → [item id, count left], 0 for emptied), or an empty dictionary (and takes nothing) when there are fewer.
func take_item(item_id: int, count: int) -> Dictionary:
	var slots: Dictionary = tabs.get(ItemData.get_tab(item_id), { })
	var held: int = 0
	var found: Array = []
	for slot: int in slots:
		if int(slots[slot][0]) == item_id:
			held += int(slots[slot][1])
			found.append(slot)
	if held < count or count <= 0:
		return { }
	found.sort()
	var changed: Dictionary = { }
	for slot: int in found:
		if count <= 0:
			break
		var taken: int = mini(count, int(slots[slot][1]))
		count -= taken
		var left: int = int(slots[slot][1]) - taken
		if left > 0:
			# What is left keeps its data (a bought item's expiry), as with [method take].
			slots[slot] = [item_id, left] + (slots[slot] as Array).slice(2)
			changed[slot] = slots[slot]
		else:
			slots.erase(slot)
			changed[slot] = []
	return changed


## Adds [param count] of item [param item_id], each slot holding at most [param slot_max]: into its partly
## filled stacks first, then free slots, lowest first. Returns the slots it changed (slot → [item id, count]),
## or an empty dictionary (and adds nothing) when it doesn't fit.
## Equipment ([param stats] not empty) takes one slot each with its own stats.
func add(item_id: int, count: int, slot_max: int, stats: Dictionary = { }) -> Dictionary:
	var slots: Dictionary = tabs[ItemData.get_tab(item_id)]
	var slot_count: int = get_slot_count(ItemData.get_tab(item_id))
	# A new pet gets its own record (pets.md "The pet item").
	if Pets.is_pet(item_id) and stats.is_empty():
		stats = ServerPets.make_pet(item_id)
	if not stats.is_empty():
		slot_max = 1
	# Stars go into free slots only, never onto another stack.
	var merges: bool = not ItemData.is_rechargeable(item_id)
	var room: int = 0
	for slot: int in range(1, slot_count + 1):
		if not slots.has(slot):
			room += slot_max
		elif merges and int(slots[slot][0]) == item_id:
			room += maxi(slot_max - int(slots[slot][1]), 0)
	if room < count:
		return { }
	var changed: Dictionary = { }
	var left: int = count
	for slot: int in range(1, slot_count + 1):
		if left <= 0:
			break
		if merges and slots.has(slot) and int(slots[slot][0]) == item_id and int(slots[slot][1]) < slot_max:
			var added: int = mini(slot_max - int(slots[slot][1]), left)
			slots[slot] = [item_id, int(slots[slot][1]) + added]
			changed[slot] = slots[slot]
			left -= added
	for slot: int in range(1, slot_count + 1):
		if left <= 0:
			break
		if not slots.has(slot):
			var added: int = mini(slot_max, left)
			slots[slot] = [item_id, added, stats.duplicate(true)] if not stats.is_empty() else [item_id, added]
			changed[slot] = slots[slot]
			left -= added
	return changed
