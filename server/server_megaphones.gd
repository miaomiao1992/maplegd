## Megaphones (social.md "Megaphones and notices"): the item in the Cash tab slot, its reqLevel, the event-map rule,
## then the line to the channel (megaphone) or the world (super and item megaphones, with the sender's channel and
## whisper icon), sent as "Name : text"; the item is used up unless "noRemove". An item megaphone links an item of
## the sender's inventory to its line (the Double Item Megaphone: two lines, an item each); the link carries the
## item's id and its own data (an equip's stats), for its name and tooltip. Every answer clears the client's
## exclusive request.
class_name ServerMegaphones
extends RefCounted

## itemId % 10: 0 megaphone, 1 super megaphone, 6 item megaphone.
const KIND_MEGAPHONE: int = 0
const KIND_SUPER: int = 1
const KIND_ITEM: int = 6
## The Double Item Megaphones: two lines, two links.
const DOUBLE_ITEM: Array[int] = [5070016, 5070116]
const MAX_LENGTH: int = 60
## Super and item megaphones are silently refused here for non-GMs.
const EVENT_MAP_FIRST: int = 90000000
const EVENT_MAP_LAST: int = 99999999
const MEGAPHONE_FAMILY: int = 507


## Whether [param item_id] is a megaphone the clone handles.
static func is_megaphone(item_id: int) -> bool:
	@warning_ignore("integer_division")
	return item_id / 10000 == MEGAPHONE_FAMILY and item_id % 10 in [KIND_MEGAPHONE, KIND_SUPER, KIND_ITEM]


## A megaphone request from [param session] ([constant Packet.MEGAPHONE]: "slot", "item_id", "text", "whisper"; an
## item megaphone's "lines" and "links", [tab, slot] each or empty).
static func use(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var slot: int = int(message.get("slot", 0))
	var item_id: int = int(message.get("item_id", 0))
	var entry: Array = character.inventory.tabs.get(ItemData.Tab.CASH, { }).get(slot, [])
	var item: ItemData = Assets.item(item_id)
	var text: String = TextFilter.keep_typable(str(message.get("text", ""))).strip_edges()
	@warning_ignore("integer_division")
	var kind: int = item_id % 10
	var map_id: int = session.field.map_id if session.field != null else 0
	var lines: PackedStringArray = PackedStringArray([text])
	if kind == KIND_ITEM:
		lines = PackedStringArray(
			(
				message.get("lines", []) as Array
			).map(
				func(entered: Variant) -> String:
					return TextFilter.keep_typable(str(entered)).strip_edges(),
			)
		)
		lines.resize(2 if item_id in DOUBLE_ITEM else 1)
		text = lines[0]
	var refused: bool = (
		entry.is_empty() or int(entry[0]) != item_id or item == null or not is_megaphone(item_id) or text.is_empty()
		or Array(lines).any(
			func(entered: String) -> bool:
				return entered.length() > MAX_LENGTH,
		)
		or character.stats.level < int(item.info.get("reqLevel", 0)) or character.stats.hp <= 0
		or (
			kind != KIND_MEGAPHONE and not character.stats.is_gm()
			and map_id >= EVENT_MAP_FIRST and map_id <= EVENT_MAP_LAST
		)
	)
	if refused:
		session.send_to_client(Packet.stat_changed({ }, true))
		return
	if int(item.info.get("noRemove", 0)) == 0:
		character.inventory.take(ItemData.Tab.CASH, slot, 1)
		var left: Array = character.inventory.tabs[ItemData.Tab.CASH].get(slot, [item_id, 0])
		session.send_to_client(Packet.inventory_operation(ItemData.Tab.CASH, { slot: [item_id, int(left[1])] }, true))
	else:
		session.send_to_client(Packet.stat_changed({ }, true))
	session.send_to_client(Packet.megaphone_sent())
	var line: String = "%s : %s" % [character.stats.character_name, text]
	if kind == KIND_MEGAPHONE:
		for other: ClientSession in server.sessions:
			if other.character != null:
				other.send_to_client(Packet.megaphone_line(KIND_MEGAPHONE, line, session.channel, false))
		return
	var whisper: bool = bool(message.get("whisper", true))
	var shown: Array[Dictionary] = []
	if kind == KIND_ITEM:
		var links: Array = message.get("links", [])
		for index: int in lines.size():
			# A second line left empty isn't sent.
			if index > 0 and lines[index].is_empty():
				continue
			shown.append(
				{
					"text": "%s : %s" % [character.stats.character_name, lines[index]],
					"item": _get_link(character, links[index] if index < links.size() else []),
				}
			)
	var channels: Array[GameServer] = server.world.channels if server.world != null else [server]
	for channel: GameServer in channels:
		for other: ClientSession in channel.sessions:
			if other.character == null:
				continue
			if kind == KIND_ITEM:
				other.send_to_client(
					Packet.item_megaphone_line(item_id in DOUBLE_ITEM, shown, session.channel, whisper)
				)
			else:
				other.send_to_client(Packet.megaphone_line(KIND_SUPER, line, session.channel, whisper))


## The item a link ([tab, slot]) names in [param character]'s inventory: {"item_id", "data"} (its own data, e.g. an
## equip's stats), empty for none.
static func _get_link(character: ServerCharacter, link: Variant) -> Dictionary:
	if not link is Array or (link as Array).size() < 2:
		return { }
	var entry: Array = character.inventory.tabs.get(int(link[0]), { }).get(int(link[1]), [])
	if entry.is_empty():
		return { }
	return { "item_id": int(entry[0]), "data": (entry[2] as Dictionary).duplicate(true) if entry.size() > 2 else { } }
