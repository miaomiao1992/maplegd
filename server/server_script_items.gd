## Script items (decomp/spec/items.md "Special consumables" 5): Use items 2430000-2439999 with a "script" and the
## Cash coupons 5680000-5689999. The request names the slot; the item must be there, the character alive and not in
## a conversation; then [ScriptItemScript] runs its [ScriptItemTable] entry with the item's NPC. The Aurora Stamp items
## keep their own path ([ServerAurora]). Every refusal clears the client's exclusive request.
class_name ServerScriptItems
extends RefCounted

const USE_FIRST: int = 2430000
const USE_LAST: int = 2439999
const CASH_FIRST: int = 5680000
const CASH_LAST: int = 5689999


## Whether [param item] is a script item the clone runs.
static func is_script_item(item: ItemData) -> bool:
	if item == null or not ScriptItemTable.ITEMS.has(item.id):
		return false
	return (item.id >= USE_FIRST and item.id <= USE_LAST) or (item.id >= CASH_FIRST and item.id <= CASH_LAST)


## A script item use from [param session] ([constant Packet.SCRIPT_ITEM]: "tab", "slot", "item_id").
static func use(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var tab: int = int(message.get("tab", 0))
	var slot: int = int(message.get("slot", 0))
	var item_id: int = int(message.get("item_id", 0))
	var item: ItemData = Assets.item(item_id)
	var entry: Array = character.inventory.tabs.get(tab, { }).get(slot, [])
	session.send_to_client(Packet.stat_changed({ }, true))
	if (
		entry.is_empty() or int(entry[0]) != item_id or ItemData.get_tab(item_id) != tab
		or not is_script_item(item) or character.stats.hp <= 0 or character.conversation != null
	):
		return
	var script := ScriptItemScript.new()
	script.item_id = item_id
	script.tab = tab
	script.slot = slot
	script.entry = ScriptItemTable.ITEMS[item_id]
	var npc_id: int = int(item.spec.get("npc", ScriptItemTable.DEFAULT_NPC))
	if Assets.npc(npc_id) == null:
		npc_id = ScriptItemTable.DEFAULT_NPC
	ServerNpcs.run_script(server, session, script, npc_id)
