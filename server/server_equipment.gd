## The server's half of equipping (decomp/spec/items.md "Equipment"): equipping and unequipping are item moves
## between an Equip-tab slot and the item's negative position. Equipping checks the requirements on the
## character's stats without the item and without what it would displace, then moves: the item at the position
## swaps into the source slot, and a two-handed weapon pushes out the shield (and a shield a two-handed weapon), an
## overall the bottom (and a bottom an overall), each into a free Equip-tab slot. The client checks first and
## shows the messages; the server refuses silently.
class_name ServerEquipment
extends RefCounted


## Equips the item in [param tab] (Equip, or Deco for cash equipment) slot [param source] at [param destination]
## (its position: −slot, −(100 + slot) for cash). Returns the changed slots (empty when refused).
static func equip(character: ServerCharacter, tab: int, source: int, destination: int) -> Dictionary:
	var slots: Dictionary = character.inventory.tabs[tab]
	if source < 1 or not slots.has(source):
		return { }
	var item_id: int = int(slots[source][0])
	var item: ItemData = Assets.item(item_id)
	var cash: bool = tab == ItemData.Tab.DECO
	if item == null or EquipSlots.get_slot(item_id) == 0 or destination != EquipSlots.get_position(item_id, cash):
		return { }
	var displaced: Array[int] = EquipSlots.get_displaced(slots, item_id)
	var bonus: Dictionary = EquipSlots.get_bonus(character.inventory.tabs, [destination] + displaced)
	if EquipSlots.get_slot(item_id) == EquipSlots.PET_EQUIP:
		if not fits_pet(character, item_id):
			return { }
	elif not character.stats.meets_requirements(item.info, bonus, item_id):
		return { }
	# The item at the position goes to the source slot; the others need free slots.
	var free: Array[int] = []
	var taken: Array = [source]
	for position: int in displaced:
		var slot: int = character.inventory.get_free_slot(tab, taken)
		if slot == 0:
			return { }
		free.append(slot)
		taken.append(slot)
	var changed: Dictionary = { }
	var moving: Array = slots[source]
	if slots.has(destination):
		slots[source] = slots[destination]
		changed[source] = slots[source]
	else:
		slots.erase(source)
		changed[source] = [item_id, 0]
	# Worn once, a crate item can't be traded for Aurora Stamps any more (items.md 10).
	if moving.size() > 2 and (moving[2] as Dictionary).has(ServerCrates.EXCHANGEABLE_KEY):
		(moving[2] as Dictionary).erase(ServerCrates.EXCHANGEABLE_KEY)
	slots[destination] = moving
	changed[destination] = moving
	for index: int in displaced.size():
		slots[free[index]] = slots[displaced[index]]
		changed[free[index]] = slots[free[index]]
		changed[displaced[index]] = [int(slots[displaced[index]][0]), 0]
		slots.erase(displaced[index])
	return changed


## Whether pet equip [param item_id] can go on [param character]'s summoned pet (pets.md "Commands and food" 2a): it
## must list the pet, and its reqLevel is checked against the pet's level.
static func fits_pet(character: ServerCharacter, item_id: int) -> bool:
	var pet: Dictionary = ServerPets.get_pet(character)
	var pet_equip: PetEquipData = Assets.pet_equip(item_id)
	var item: ItemData = Assets.item(item_id)
	var required: int = int(item.info.get("reqLevel", 0)) if item != null else 0
	return (
		not pet.is_empty() and pet_equip != null and pet_equip.fits(ServerPets.get_pet_id(character))
		and int(pet.get("level", 1)) >= required
	)


## Unequips the item at position [param source] into the empty slot [param destination] of [param tab]. Returns
## the changed slots (empty when refused).
static func unequip(character: ServerCharacter, tab: int, source: int, destination: int) -> Dictionary:
	var slots: Dictionary = character.inventory.tabs[tab]
	if (
		source >= 0 or not slots.has(source) or destination < 1
		or destination > character.inventory.get_slot_count(tab) or slots.has(destination)
	):
		return { }
	slots[destination] = slots[source]
	slots.erase(source)
	return { source: [int(slots[destination][0]), 0], destination: slots[destination] }


## Gives [param character] a new instance of each of [param item_ids] already worn (a new character's outfit).
static func wear_new(character: ServerCharacter, item_ids: Array[int]) -> void:
	for item_id: int in item_ids:
		var item: ItemData = Assets.item(item_id)
		if item == null or EquipSlots.get_slot(item_id) == 0:
			continue
		character.inventory.tabs[ItemData.Tab.EQUIP][EquipSlots.get_position(item_id)] = [
			item_id,
			1,
			EquipSlots.make_stats(item.info),
		]
