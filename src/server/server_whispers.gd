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
		session.send_to_client(ChatPackets.whisper_result(target_name, false))
		return
	# A target that blacklisted the sender auto-replies like the Whispers option (social.md Whispers 5): the sender
	# gets the usual echo, then "disabled whispers" (SP 139); GMs bypass it.
	if (
		ServerBuddies.is_blacklisted(target.character, session.character.stats.character_name)
		and not session.character.stats.is_gm()
	):
		session.send_to_client(ChatPackets.whisper_result(target.character.stats.character_name, true))
		session.send_to_client(ChatPackets.whisper_result(target.character.stats.character_name, false, true))
		return
	# Appearing offline hides the target from whispers.
	if bool(ServerBuddies.get_social(target.character)["invisible"]):
		session.send_to_client(ChatPackets.whisper_result(target_name, false))
		return
	target.send_to_client(
		ChatPackets.whisper_in(
			session.character.stats.character_name,
			session.channel,
			world.get_channel_name(session.channel),
			target.channel == session.channel,
			text,
			session.character.stats.is_gm(),
		)
	)
	session.send_to_client(ChatPackets.whisper_result(target.character.stats.character_name, true))


## [param session]'s client dropped a whisper from "name" (its Whispers option is off): the sender hears it's
## disabled (SP 139).
static func block(world: WorldServer, session: ClientSession, message: Dictionary) -> void:
	var sender: ClientSession = world.find_session_by_name(str(message.get("name", ""))) if world != null else null
	if sender != null and sender != session:
		sender.send_to_client(ChatPackets.whisper_result(session.character.stats.character_name, false, true))


## A find request ([constant Packet.FIND]: "target"): the Cash Shop (SP 135), the map when the target is on this
## channel, another channel, or not found (social.md Whispers 6).
static func find(world: WorldServer, session: ClientSession, message: Dictionary) -> void:
	var target_name: String = str(message.get("target", ""))
	var target: ClientSession = world.find_session_by_name(target_name) if world != null else null
	if target == null:
		session.send_to_client(FindPackets.find_result(target_name, FindPackets.NOT_FOUND))
	elif target.in_cash_shop:
		session.send_to_client(
			FindPackets.find_result(target.character.stats.character_name, FindPackets.CASH_SHOP, 0, target.channel)
		)
	elif target.channel != session.channel:
		session.send_to_client(
			FindPackets.find_result(target.character.stats.character_name, FindPackets.OTHER_CHANNEL, 0, target.channel)
		)
	else:
		var map_id: int = target.field.map_id if target.field != null else target.character.map_id
		session.send_to_client(
			FindPackets.find_result(target.character.stats.character_name, FindPackets.MAP, map_id, target.channel)
		)
