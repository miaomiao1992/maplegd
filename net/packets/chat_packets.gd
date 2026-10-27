## Chat's messages: map chat and its flags, chat log lines, whispers, group chat, megaphones, notices and slash
## commands (social.md "Whispers and find", "Group chat", "Megaphones and notices").
## The ops stay in [Packet], the op registry.
class_name ChatPackets
extends RefCounted

## Chat flags (decomp/notes/research_passes/social_chat.md): bit 0 logs the line, bit 1 shows the balloon. The
## client always sends both; the server sends both for normal chat.
const LOG: int = 1
const BALLOON: int = 2
## Group chat's "kind" ([constant Packet.GROUP_CHAT]): the buddies or the party.
const GROUP_BUDDY: int = 0
const GROUP_PARTY: int = 1


static func notice_line(text: String) -> Dictionary:
	return { "op": Packet.NOTICE_LINE, "text": text }


static func chat_line(text: String, type: int) -> Dictionary:
	return { "op": Packet.CHAT_LINE, "text": text, "type": type }


static func whisper(target: String, text: String) -> Dictionary:
	return { "op": Packet.WHISPER, "target": target, "text": text }


## [param blocked]: the target blacklisted the sender (or blocks whispers).
static func whisper_result(target: String, found: bool, blocked: bool = false) -> Dictionary:
	return { "op": Packet.WHISPER_RESULT, "target": target, "found": found, "blocked": blocked }


static func whisper_in(
	sender_name: String,
	channel: int,
	channel_name: String,
	same_channel: bool,
	text: String,
	from_gm: bool = false,
) -> Dictionary:
	return {
		"op": Packet.WHISPER_IN,
		"name": sender_name,
		"channel": channel,
		"channel_name": channel_name,
		"same_channel": same_channel,
		"text": text,
		"gm": from_gm,
	}


static func whisper_block(sender_name: String) -> Dictionary:
	return { "op": Packet.WHISPER_BLOCK, "name": sender_name }


static func megaphone_sent() -> Dictionary:
	return { "op": Packet.MEGAPHONE_SENT }


static func command(line: String) -> Dictionary:
	return { "op": Packet.COMMAND, "line": line }


static func notice_ticker(text: String) -> Dictionary:
	return { "op": Packet.NOTICE_TICKER, "text": text }


static func item_megaphone(
	slot: int,
	item_id: int,
	lines: PackedStringArray,
	links: Array,
	whisper_icon: bool,
) -> Dictionary:
	return {
		"op": Packet.MEGAPHONE,
		"slot": slot,
		"item_id": item_id,
		"text": lines[0] if not lines.is_empty() else "",
		"lines": Array(lines),
		"links": links,
		"whisper": whisper_icon,
	}


static func megaphone(slot: int, item_id: int, text: String, whisper_icon: bool) -> Dictionary:
	return { "op": Packet.MEGAPHONE, "slot": slot, "item_id": item_id, "text": text, "whisper": whisper_icon }


## An item megaphone's line(s): "lines" of {"text" ("Name : text"), "item" ({"item_id", "data"} or empty)}.
static func item_megaphone_line(double: bool, lines: Array[Dictionary], channel: int, whisper_icon: bool) -> Dictionary:
	return {
		"op": Packet.MEGAPHONE_LINE,
		"kind": Megaphones.KIND_ITEM,
		"double": double,
		"lines": lines,
		"channel": channel,
		"whisper": whisper_icon,
	}


static func megaphone_line(kind: int, text: String, channel: int, whisper_icon: bool) -> Dictionary:
	return { "op": Packet.MEGAPHONE_LINE, "kind": kind, "text": text, "channel": channel, "whisper": whisper_icon }


static func group_chat(kind: int, recipients: Array, text: String) -> Dictionary:
	return { "op": Packet.GROUP_CHAT, "kind": kind, "recipients": recipients, "text": text }


static func group_chat_line(kind: int, character_id: int, sender_name: String, text: String) -> Dictionary:
	return {
		"op": Packet.GROUP_CHAT_LINE,
		"kind": kind,
		"character_id": character_id,
		"name": sender_name,
		"text": text,
	}


static func chat(text: String) -> Dictionary:
	return { "op": Packet.CHAT, "text": text, "flags": LOG | BALLOON }


## [param name] (character [param character_id]) said [param text] on the map.
static func user_chat(character_id: int, name: String, admin: bool, text: String, flags: int) -> Dictionary:
	return {
		"op": Packet.USER_CHAT,
		"character_id": character_id,
		"name": name,
		"admin": admin,
		"text": text,
		"flags": flags,
	}
