## Megaphones (social.md "Megaphones and notices"): the item in the Cash tab slot, its reqLevel, the event-map rule,
## then the line to the channel (megaphone) or the world (super megaphone, with the sender's channel and whisper
## icon), sent as "Name : text"; the item is used up unless "noRemove". Every answer clears the client's exclusive
## request.
class_name ServerMegaphones
extends RefCounted

## itemId % 10: 0 megaphone, 1 super megaphone (6 item megaphone, not built yet).
const KIND_MEGAPHONE: int = 0
const KIND_SUPER: int = 1
const MAX_LENGTH: int = 60
## Super and item megaphones are silently refused here for non-GMs.
const EVENT_MAP_FIRST: int = 90000000
const EVENT_MAP_LAST: int = 99999999
const MEGAPHONE_FAMILY: int = 507


## A megaphone request from [param session] ([constant Packet.MEGAPHONE]: "slot", "item_id", "text", "whisper").
static func use(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var slot: int = int(message.get("slot", 0))
	var item_id: int = int(message.get("item_id", 0))
	var entry: Array = character.inventory.tabs.get(ItemData.Tab.CASH, {}).get(slot, [])
	var item: ItemData = Assets.item(item_id)
	var text: String = TextFilter.keep_typable(str(message.get("text", ""))).strip_edges()
	@warning_ignore("integer_division")
	var kind: int = item_id % 10
	var map_id: int = session.field.map_id if session.field != null else 0
	@warning_ignore("integer_division")
	var refused: bool = entry.is_empty() or int(entry[0]) != item_id or item == null \
			or item_id / 10000 != MEGAPHONE_FAMILY or not kind in [KIND_MEGAPHONE, KIND_SUPER] \
			or text.is_empty() or text.length() > MAX_LENGTH \
			or character.stats.level < int(item.info.get("reqLevel", 0)) or character.stats.hp <= 0 \
			or (kind == KIND_SUPER and not character.stats.is_gm() and map_id >= EVENT_MAP_FIRST
				and map_id <= EVENT_MAP_LAST)
	if refused:
		session.send_to_client(Packet.stat_changed({}, true))
		return
	if int(item.info.get("noRemove", 0)) == 0:
		character.inventory.take(ItemData.Tab.CASH, slot, 1)
		var left: Array = character.inventory.tabs[ItemData.Tab.CASH].get(slot, [item_id, 0])
		session.send_to_client(Packet.inventory_operation(ItemData.Tab.CASH, {slot: [item_id, int(left[1])]}, true))
	else:
		session.send_to_client(Packet.stat_changed({}, true))
	var line: String = "%s : %s" % [character.stats.character_name, text]
	if kind == KIND_MEGAPHONE:
		for other: ClientSession in server.sessions:
			if other.character != null:
				other.send_to_client(Packet.megaphone_line(KIND_MEGAPHONE, line, session.channel, false))
		return
	var whisper: bool = bool(message.get("whisper", true))
	var channels: Array[GameServer] = server.world.channels if server.world != null else [server]
	for channel: GameServer in channels:
		for other: ClientSession in channel.sessions:
			if other.character != null:
				other.send_to_client(Packet.megaphone_line(KIND_SUPER, line, session.channel, whisper))
