## The world's MapleChat rooms (social.md "MapleChat" 1-5a): up to [constant ROOM_SIZE] members across channels. A
## character creates a room (optionally inviting someone at once), accepts an invite, leaves, chats (every member
## gets the line, the sender too: the client doesn't echo its own), invites by name (remembered until answered) and
## declines an invite (the inviter hears it). A member who leaves the game leaves its room (a channel change keeps
## it); an empty room closes. Every member list change sends all members the six slots.
class_name ServerMapleChat
extends RefCounted

const ROOM_SIZE: int = 6
## The longest line kept (the client's input holds the chat bar's 70; assumed).
const TEXT_LIMIT: int = 70

var _world: WorldServer
## room id → member character ids by slot (0 = empty).
var _rooms: Dictionary[int, Array] = { }
## character id → its room.
var _room_of: Dictionary[int, int] = { }
## invitee id → the rooms it was invited to.
var _invites: Dictionary[int, Array] = { }
var _next_room_id: int = 1


func _init(world: WorldServer) -> void:
	_world = world


## A MapleChat request from [param session] ([constant Packet.MAPLE_CHAT]).
func handle(session: ClientSession, message: Dictionary) -> void:
	match int(message.get("action", -1)):
		MapleChatPackets.CREATE:
			_create(session, str(message.get("name", "")))
		MapleChatPackets.LEAVE:
			leave(session)
		MapleChatPackets.CHAT:
			_chat(session, str(message.get("text", "")))
		MapleChatPackets.INVITE:
			_invite(session, str(message.get("name", "")))
		MapleChatPackets.ACCEPT:
			_accept(session, int(message.get("room_id", 0)))
		MapleChatPackets.DECLINE:
			_decline(session, int(message.get("room_id", 0)), str(message.get("name", "")))


## The room [param character_id] is in, 0 for none.
func get_room(character_id: int) -> int:
	return _room_of.get(character_id, 0)


## [param session]'s character is back after a channel change: its room sees it again.
func on_enter_game(session: ClientSession) -> void:
	var room_id: int = _room_of.get(session.character.id, 0)
	if room_id != 0:
		_send_members(room_id)


## [param session]'s character leaves its room (also when it leaves the game): it gets the close, the others the
## new member list.
func leave(session: ClientSession) -> void:
	var character_id: int = session.character.id
	_invites.erase(character_id)
	var room_id: int = _room_of.get(character_id, 0)
	if room_id == 0:
		return
	_room_of.erase(character_id)
	var slots: Array = _rooms[room_id]
	slots[slots.find(character_id)] = 0
	session.send_to_client(MapleChatPackets.maple_chat_event(room_id, MapleChatPackets.EVENT_CLOSED))
	if slots.all(
		func(member: Variant) -> bool:
			return int(member) == 0,
	):
		_rooms.erase(room_id)
		return
	_send_members(room_id)


func _create(session: ClientSession, target_name: String) -> void:
	var character_id: int = session.character.id
	if _room_of.has(character_id):
		_send_result(session, MapleChatPackets.EVENT_OPENED, _room_of[character_id], MapleChatPackets.ALREADY_IN)
		return
	var room_id: int = _next_room_id
	_next_room_id += 1
	var slots: Array = []
	slots.resize(ROOM_SIZE)
	slots.fill(0)
	slots[0] = character_id
	_rooms[room_id] = slots
	_room_of[character_id] = room_id
	_send_result(session, MapleChatPackets.EVENT_OPENED, room_id, MapleChatPackets.OK)
	_send_members(room_id)
	if not target_name.is_empty():
		_invite(session, target_name)


## Joins room [param room_id] it was invited to: refused while in a room, for a missing room or a full one.
func _accept(session: ClientSession, room_id: int) -> void:
	var character_id: int = session.character.id
	var invited: Array = _invites.get(character_id, [])
	if _room_of.has(character_id):
		_send_result(session, MapleChatPackets.EVENT_JOIN_RESULT, room_id, MapleChatPackets.ALREADY_IN)
		return
	if not _rooms.has(room_id) or not room_id in invited:
		_send_result(session, MapleChatPackets.EVENT_JOIN_RESULT, room_id, MapleChatPackets.NOT_FOUND)
		return
	var slots: Array = _rooms[room_id]
	var slot: int = slots.find(0)
	if slot < 0:
		_send_result(session, MapleChatPackets.EVENT_JOIN_RESULT, room_id, MapleChatPackets.FULL)
		return
	invited.erase(room_id)
	slots[slot] = character_id
	_room_of[character_id] = room_id
	_send_result(session, MapleChatPackets.EVENT_JOIN_RESULT, room_id, MapleChatPackets.OK)
	_send_members(room_id)


func _chat(session: ClientSession, raw_text: String) -> void:
	var room_id: int = _room_of.get(session.character.id, 0)
	var text: String = TextFilter.keep_typable(raw_text).left(TEXT_LIMIT)
	if room_id == 0 or text.is_empty():
		return
	for member: ClientSession in _get_members(room_id):
		member.send_to_client(
			MapleChatPackets.maple_chat_event(
				room_id,
				MapleChatPackets.EVENT_LINE,
				{ "name": session.character.stats.character_name, "text": text },
			)
		)


## Invites [param name_text] to the inviter's room: an unknown name is "no such user", a full room is refused. An
## invitee who blacklisted the inviter gets the invite too: its client declines at once (social.md 5b).
func _invite(session: ClientSession, name_text: String) -> void:
	var room_id: int = _room_of.get(session.character.id, 0)
	if room_id == 0:
		return
	var target: ClientSession = _world.find_session_by_name(name_text)
	if target == null or target == session:
		_send_result(session, MapleChatPackets.EVENT_JOIN_RESULT, room_id, MapleChatPackets.NO_USER)
		return
	if _room_of.get(target.character.id, 0) == room_id:
		_send_result(session, MapleChatPackets.EVENT_JOIN_RESULT, room_id, MapleChatPackets.ALREADY_IN)
		return
	if not (_rooms[room_id] as Array).has(0):
		_send_result(session, MapleChatPackets.EVENT_JOIN_RESULT, room_id, MapleChatPackets.FULL)
		return
	var invited: Array = _invites.get_or_add(target.character.id, [])
	if not room_id in invited:
		invited.append(room_id)
	target.send_to_client(
		MapleChatPackets.maple_chat_event(
			room_id,
			MapleChatPackets.EVENT_INVITE,
			{ "name": session.character.stats.character_name },
		)
	)


## The invitee turned down room [param room_id]'s invite from [param inviter_name], who hears it if still there.
func _decline(session: ClientSession, room_id: int, inviter_name: String) -> void:
	var invited: Array = _invites.get(session.character.id, [])
	if not room_id in invited:
		return
	invited.erase(room_id)
	var inviter: ClientSession = _world.find_session_by_name(inviter_name)
	if inviter != null and _room_of.get(inviter.character.id, 0) == room_id:
		inviter.send_to_client(
			MapleChatPackets.maple_chat_event(
				room_id,
				MapleChatPackets.EVENT_DECLINED,
				{ "name": session.character.stats.character_name },
			)
		)


func _send_result(session: ClientSession, action: int, room_id: int, result: int) -> void:
	session.send_to_client(MapleChatPackets.maple_chat_event(room_id, action, { "result": result }))


## The online members of room [param room_id].
func _get_members(room_id: int) -> Array[ClientSession]:
	var members: Array[ClientSession] = []
	for member_id: Variant in _rooms.get(room_id, []):
		var member: ClientSession = _world.find_session_by_id(int(member_id))
		if member != null and member.character != null:
			members.append(member)
	return members


## Every member gets the room's six slots: {"slot", "character_id", "name", "look"} (character id 0: empty).
func _send_members(room_id: int) -> void:
	var records: Array = []
	var slots: Array = _rooms[room_id]
	for slot: int in slots.size():
		var member: ClientSession = _world.find_session_by_id(int(slots[slot]))
		if member != null and member.character != null:
			records.append(
				{
					"slot": slot,
					"character_id": member.character.id,
					"name": member.character.stats.character_name,
					"look": member.character.get_look(),
				}
			)
		else:
			records.append({ "slot": slot, "character_id": 0 })
	for member: ClientSession in _get_members(room_id):
		member.send_to_client(
			MapleChatPackets.maple_chat_event(room_id, MapleChatPackets.EVENT_MEMBERS, { "members": records })
		)
