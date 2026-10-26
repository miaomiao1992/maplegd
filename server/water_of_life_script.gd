## The Water of Life 5180000 (pets.md "Summoning" 5; its spec: script "cash_5180000", NPC 317 Mar the Fairy): the
## script asks which pet: a living one's date dead moves the water's info "life" days (30) later, a doll comes back
## with that many days; noRevive pets (5000011) and never-expiring ones aren't offered (pets.md 5; audit P56-13).
## The water is used up. CW asks with its pet-pick dialog (script type 12: the cash pets, answered with the pet's
## serial); the clone has no such dialog yet and lists the pets in a menu instead. The lines aren't CW's
## (TODO_DIALOG).
class_name WaterOfLifeScript
extends NpcScript

const NPC: int = 317

## The Cash slot of the Water of Life used.
var slot: int = 0


func talk() -> void:
	var tab: Dictionary = session.character.inventory.tabs[ItemData.Tab.CASH]
	var dolls: Array[int] = []
	for pet_slot: int in tab:
		var entry: Array = tab[pet_slot]
		if not ServerPets.is_pet(int(entry[0])) or entry.size() <= 2:
			continue
		var data: PetData = Assets.pet(int(entry[0]))
		if (
			(data != null and int(data.info.get("noRevive", 0)) != 0)
			or int((entry[2] as Dictionary).get("expire", 0)) == 0
		):
			continue
		dolls.append(pet_slot)
	dolls.sort()
	if dolls.is_empty():
		await say(todo("You don't have a pet that can use the Water of Life."))
		return
	var text: String = todo("Which pet would you like to pour the Water of Life on?")
	for index: int in dolls.size():
		text += "\r\n#L%d#%s#l" % [index, str((tab[dolls[index]][2] as Dictionary).get("name", ""))]
	var picked: int = await ask_menu(text)
	if picked < 0 or picked >= dolls.size():
		return
	var water: Array = tab.get(slot, [])
	if water.is_empty() or int(water[0]) != ServerPets.WATER_OF_LIFE:
		return
	var item: ItemData = Assets.item(ServerPets.WATER_OF_LIFE)
	var days: int = int(item.info.get("life", 0)) if item != null else 0
	var pet: Dictionary = tab[dolls[picked]][2]
	var now_ms: int = int(Time.get_unix_time_from_system() * 1000.0)
	# A living pet's date moves later; a doll's starts again from now.
	pet["expire"] = maxi(int(pet.get("expire", 0)), now_ms) + days * ServerPets.DAY_MS
	session.character.inventory.take(ItemData.Tab.CASH, slot, 1)
	session.send_to_client(
		Packet.inventory_operation(
			ItemData.Tab.CASH,
			{ slot: tab.get(slot, [ServerPets.WATER_OF_LIFE, 0]), dolls[picked]: tab[dolls[picked]] },
		)
	)
	await say(todo("Your pet is full of life again!"))
