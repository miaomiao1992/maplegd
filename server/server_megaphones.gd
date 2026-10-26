## Megaphones (social.md "Megaphones and notices"): the item in the Cash tab slot, its reqLevel, the event-map rule,
## then the line to the channel (megaphone) or the world (super and item megaphones, with the sender's channel and
## whisper icon), sent as "Name : text"; the item is used up unless "noRemove". An item megaphone links an item of
## the sender's inventory to its line (the Double Item Megaphone: two lines, an item each); the link carries the
## item's id and its own data (an equip's stats), for its name and tooltip. Every answer clears the client's
## exclusive request.
class_name ServerMegaphones
extends RefCounted

## Aliases of [Megaphones] kept for the tests and files being edited elsewhere.
const KIND_MEGAPHONE: int = Megaphones.KIND_MEGAPHONE
const KIND_SUPER: int = Megaphones.KIND_SUPER
const KIND_ITEM: int = Megaphones.KIND_ITEM
const MAX_LENGTH: int = Megaphones.MAX_LENGTH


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
	if kind == Megaphones.KIND_ITEM:
		lines = PackedStringArray(
			(
				message.get("lines", []) as Array
			).map(
				func(entered: Variant) -> String:
					return TextFilter.keep_typable(str(entered)).strip_edges(),
			)
		)
		lines.resize(2 if item_id in Megaphones.DOUBLE_ITEM else 1)
		text = lines[0]
	var refused: bool = (
		entry.is_empty() or int(entry[0]) != item_id or item == null or not Megaphones.is_megaphone(item_id)
		or text.is_empty()
		or Array(lines).any(
			func(entered: String) -> bool:
				return entered.length() > Megaphones.MAX_LENGTH,
		)
		or character.stats.level < int(item.info.get("reqLevel", 0)) or character.stats.hp <= 0
		or (
			kind != Megaphones.KIND_MEGAPHONE and not character.stats.is_gm()
			and map_id >= Megaphones.EVENT_MAP_FIRST and map_id <= Megaphones.EVENT_MAP_LAST
		)
	)
	if refused:
		GameServer.unlock(session)
		return
	if int(item.info.get("noRemove", 0)) == 0:
		character.inventory.take(ItemData.Tab.CASH, slot, 1)
		var left: Array = character.inventory.tabs[ItemData.Tab.CASH].get(slot, [item_id, 0])
		session.send_to_client(Packet.inventory_operation(ItemData.Tab.CASH, { slot: [item_id, int(left[1])] }, true))
	else:
		GameServer.unlock(session)
	session.send_to_client(Packet.megaphone_sent())
	var line: String = "%s : %s" % [character.stats.character_name, text]
	if kind == Megaphones.KIND_MEGAPHONE:
		for other: ClientSession in server.sessions:
			if other.character != null:
				other.send_to_client(Packet.megaphone_line(Megaphones.KIND_MEGAPHONE, line, session.channel, false))
		return
	var whisper: bool = bool(message.get("whisper", true))
	var shown: Array[Dictionary] = []
	if kind == Megaphones.KIND_ITEM:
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
	for other: ClientSession in server.get_world_sessions():
		if other.character == null:
			continue
		if kind == Megaphones.KIND_ITEM:
			other.send_to_client(
				Packet.item_megaphone_line(item_id in Megaphones.DOUBLE_ITEM, shown, session.channel, whisper)
			)
		else:
			other.send_to_client(Packet.megaphone_line(Megaphones.KIND_SUPER, line, session.channel, whisper))


## The item a link ([tab, slot]) names in [param character]'s inventory: {"item_id", "data"} (its own data, e.g. an
## equip's stats), empty for none.
static func _get_link(character: ServerCharacter, link: Variant) -> Dictionary:
	if not link is Array or (link as Array).size() < 2:
		return { }
	var entry: Array = character.inventory.tabs.get(int(link[0]), { }).get(int(link[1]), [])
	if entry.is_empty():
		return { }
	return { "item_id": int(entry[0]), "data": (entry[2] as Dictionary).duplicate(true) if entry.size() > 2 else { } }


## Forwards to [Megaphones] for the tests and files being edited elsewhere.
static func is_megaphone(item_id: int) -> bool:
	return Megaphones.is_megaphone(item_id)
