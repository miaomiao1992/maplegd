## The bizarre cave entrance in the Tree Tunnel north of Ellinia (CW script "pt_10002071_down", type 8): with Beyond
## the Unknown (500001) started it gives the Glowing Mushroom once. CW's script is server-side and the cave beyond
## isn't released (Forgotten Hollow): a stand-in (M). Its lines are TODO_DIALOG.
extends PortalScript

const QUEST: int = 500001
const GLOWING_MUSHROOM: int = 4031081


func enter() -> void:
	var character: ServerCharacter = session.character
	if character.quests.get_state(QUEST) != QuestRecords.State.STARTED or character.inventory.count_item(
			GLOWING_MUSHROOM
		) > 0:
		refuse(NpcScript.todo("The entrance is sealed by a strange force."))
		return
	var item: ItemData = Assets.item(GLOWING_MUSHROOM)
	var changed: Dictionary = character.inventory.add(GLOWING_MUSHROOM, 1, item.get_slot_max() if item != null else 1)
	if changed.is_empty():
		refuse(NpcScript.todo("Your Etc. inventory is full."))
		return
	session.send_to_client(InventoryPackets.inventory_operation(ItemData.get_tab(GLOWING_MUSHROOM), changed))
	session.send_to_client(UserEffectPackets.quest_items_effect([[GLOWING_MUSHROOM, 1]]))
	refuse(NpcScript.todo("You found a glowing mushroom near the sealed entrance."))
