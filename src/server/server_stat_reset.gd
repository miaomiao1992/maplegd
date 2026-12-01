## The AP Reset Scroll (cash 5050100) and the SP Reset Scroll (5051001) (decomp/spec/items.md "Special
## consumables" 3): each resets everything, with no stat picker. The item in the Cash tab slot, alive, and (AP) level
## 10 or more with something to give back, or (SP) a job skill learned; then the scroll is used up and the stats or
## skills sent. Every answer clears the client's exclusive request.
class_name ServerStatReset
extends RefCounted


## A reset scroll use from [param session] ([constant Packet.STAT_RESET]: "slot", "item_id").
static func use(session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var stats: CharacterStats = character.stats
	var slot: int = int(message.get("slot", 0))
	var item_id: int = int(message.get("item_id", 0))
	var entry: Array = character.inventory.tabs.get(ItemData.Tab.CASH, { }).get(slot, [])
	if (
		entry.is_empty() or int(entry[0]) != item_id or not StatReset.is_reset(item_id)
		or stats.hp <= 0 or not StatReset.can_use(stats, item_id)
	):
		GameServer.unlock(session)
		if StatReset.is_reset(item_id):
			session.send_to_client(InventoryPackets.stat_reset_result(item_id, false))
		return
	character.inventory.take(ItemData.Tab.CASH, slot, 1)
	var left: Array = character.inventory.tabs[ItemData.Tab.CASH].get(slot, [item_id, 0])
	session.send_to_client(InventoryPackets.inventory_operation(ItemData.Tab.CASH, { slot: [item_id, int(left[1])] }))
	if item_id == StatReset.AP_RESET:
		session.send_to_client(
			CharacterPackets.stat_changed(character.get_stat_values(CharacterGrowth.reset_ap(stats)), true)
		)
	else:
		var cleared: Dictionary = CharacterGrowth.reset_sp(stats)
		session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(["sp"])))
		session.send_to_client(SkillPackets.skill_changed(cleared, true))
	session.send_to_client(InventoryPackets.stat_reset_result(item_id, true))
