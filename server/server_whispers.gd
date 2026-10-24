## Whispers and find across the world (social.md "Whispers and find"): a whisper reaches the named character on any
## channel; the sender learns whether it arrived; find tells where a character is.
class_name ServerWhispers
extends RefCounted


## A whisper from [param session] ([constant Packet.WHISPER]: "target", "text"): delivered with the sender's channel,
## and the sender told whether it found the target (never itself; not while either is hidden).
static func whisper(world: WorldServer, session: ClientSession, message: Dictionary) -> void:
	var target_name: String = str(message.get("target", ""))
	var text: String = TextFilter.keep_typable(str(message.get("text", ""))).left(ServerParties.CHAT_LIMIT)
	var target: ClientSession = world.find_session_by_name(target_name) if world != null else null
	if target == null or target == session or text.is_empty():
		session.send_to_client(Packet.whisper_result(target_name, false))
		return
	target.send_to_client(Packet.whisper_in(session.character.stats.character_name, session.channel,
			world.get_channel_name(session.channel), target.channel == session.channel, text))
	session.send_to_client(Packet.whisper_result(target.character.stats.character_name, true))


## A find request ([constant Packet.FIND]: "target"): the map when the target is on this channel, another channel, or
## not found.
static func find(world: WorldServer, session: ClientSession, message: Dictionary) -> void:
	var target_name: String = str(message.get("target", ""))
	var target: ClientSession = world.find_session_by_name(target_name) if world != null else null
	if target == null:
		session.send_to_client(Packet.find_result(target_name, Packet.FIND_NOT_FOUND))
	elif target.channel != session.channel:
		session.send_to_client(Packet.find_result(target.character.stats.character_name, Packet.FIND_OTHER_CHANNEL,
				0, target.channel))
	else:
		var map_id: int = target.field.map_id if target.field != null else target.character.map_id
		session.send_to_client(Packet.find_result(target.character.stats.character_name, Packet.FIND_MAP, map_id,
				target.channel))
