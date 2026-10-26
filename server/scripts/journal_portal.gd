## A hidden script portal on the Adventurer's Journal trail (pt_600005-pt_600010, type 11): with its quest started,
## using it completes the quest there and gives the next page (the reward summary's item). CW's scripts are
## server-side: a stand-in (M). Otherwise nothing happens.
class_name JournalPortal
extends PortalScript

var quest_id: int = 0
var reward: int = 0
## The line shown when the page is found.
var found: String = ""


func enter() -> void:
	var quest: QuestData = Assets.quest(quest_id)
	if quest == null or session.character.quests.get_state(quest_id) != QuestRecords.State.STARTED:
		refuse("")
		return
	if not ServerQuests.complete(server, session, quest, { }, false, true):
		refuse("")
		return
	var item: ItemData = Assets.item(reward)
	var changed: Dictionary = session.character.inventory.add(reward, 1, item.get_slot_max() if item != null else 1)
	if not changed.is_empty():
		session.send_to_client(InventoryPackets.inventory_operation(ItemData.get_tab(reward), changed))
		session.send_to_client(UserEffectPackets.quest_items_effect([[reward, 1]]))
	refuse(found)
