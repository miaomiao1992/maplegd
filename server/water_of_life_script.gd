## The Water of Life 5180000 (pets.md "Summoning" 5; its spec: script "cash_5180000", NPC 317 Mar the Fairy): the
## script asks which doll to bring back and gives it the water's info "life" days again, using the water up. CW asks
## with its pet-pick dialog (script type 12: the cash pets, answered with the pet's serial); the clone has no such
## dialog yet and lists the dolls in a menu instead. The lines aren't CW's (TODO_DIALOG).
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
		if ServerPets.is_pet(int(entry[0])) and entry.size() > 2 and ServerPets.is_dead(entry[2]):
			dolls.append(pet_slot)
	dolls.sort()
	if dolls.is_empty():
		await say(todo("You don't have a pet that has turned back into a doll."))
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
	pet["expire"] = int(Time.get_unix_time_from_system() * 1000.0) + days * ServerPets.DAY_MS if days > 0 else 0
	session.character.inventory.take(ItemData.Tab.CASH, slot, 1)
	session.send_to_client(Packet.inventory_operation(ItemData.Tab.CASH,
			{slot: tab.get(slot, [ServerPets.WATER_OF_LIFE, 0]), dolls[picked]: tab[dolls[picked]]}))
	await say(todo("Your pet is full of life again!"))
