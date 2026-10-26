## The world's parties (social.md "Party"; drops.md 17-20): creating, inviting (the invitee's answer, or the invite
## timing out after [constant INVITE_TIMEOUT_MS]), leaving (the leader's leave disbands), expelling, passing the
## lead (a disconnected leader hands it to the next online member), Pick-Up Rights, the party data every member gets
## on each change, login, channel change and map change, and each member's HP for the others on the same map.
class_name ServerParties
extends RefCounted

## An unanswered invite lapses after the notice's 180 s (social.md "Party" 4; expiry sends nothing).
const INVITE_TIMEOUT_MS: int = 180000
## The longest chat line the server passes on (the chat box's limit).
const CHAT_LIMIT: int = 70

var _world: WorldServer
var _parties: Dictionary[int, ServerParty] = { }
## character id → its party.
var _party_of: Dictionary[int, ServerParty] = { }
## Invitee id → inviter id → its pending invite ({"inviter_id", "party_id", "expires_ms"}): several inviters may wait
## on one invitee (a busy auto-reply to a second one leaves the first; audit P56-09).
var _invites: Dictionary[int, Dictionary] = { }
## character id → [hp, max hp] last sent to the party.
var _hp_sent: Dictionary[int, Array] = { }
var _next_party_id: int = 1
var _now_ms: int = 0


func _init(world: WorldServer) -> void:
	_world = world


## [param character_id]'s party, or null.
func get_party(character_id: int) -> ServerParty:
	return _party_of.get(character_id)


## The online session of [param character_id] in any channel, or null.
func find_session(character_id: int) -> ClientSession:
	for channel: GameServer in _world.channels:
		for session: ClientSession in channel.sessions:
			if session.character != null and session.character.id == character_id:
				return session
	return null


## The online session of the character named [param character_name] (any case) in any channel, or null.
func find_session_by_name(character_name: String) -> ClientSession:
	return _world.find_session_by_name(character_name)


## A party request from [param session] ([constant Packet.PARTY_REQUEST]).
func handle_request(session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var party: ServerParty = get_party(character.id)
	match int(message.get("action", -1)):
		Packet.PARTY_CREATE:
			if party != null:
				session.send_to_client(Packet.party_result(Packet.PARTY_RESULT_ALREADY_IN))
				return
			party = _create(session)
			session.send_to_client(Packet.party_result(Packet.PARTY_RESULT_CREATED))
		Packet.PARTY_INVITE_PLAYER:
			_invite(session, party, str(message.get("name", "")))
		Packet.PARTY_LEAVE:
			if party == null:
				session.send_to_client(Packet.party_result(Packet.PARTY_RESULT_NOT_IN))
				return
			if party.leader_id == character.id:
				_disband(party)
			else:
				_remove(party, character.id, Packet.PARTY_RESULT_LEFT)
		Packet.PARTY_EXPEL:
			var target: int = int(message.get("character_id", 0))
			if (
				party == null or party.leader_id != character.id
				or target == character.id or not party.has_member(target)
			):
				session.send_to_client(Packet.party_result(Packet.PARTY_RESULT_NOT_LEADER))
				return
			_remove(party, target, Packet.PARTY_RESULT_EXPELLED)
		Packet.PARTY_CHANGE_LEADER:
			var target: int = int(message.get("character_id", 0))
			if (
				party == null or party.leader_id != character.id
				or target == character.id or not party.is_online(target)
			):
				session.send_to_client(Packet.party_result(Packet.PARTY_RESULT_CANNOT_CHANGE_LEADER))
				return
			# Refused silently on maps with the "no leader change" field limit (social.md "Party" 7).
			if (
				session.field != null and session.field.data.info != null
				and session.field.data.info.field_limit & NO_LEADER_CHANGE_LIMIT
			):
				return
			_set_leader(party, target, false)
		Packet.PARTY_SET_LOOT:
			if party == null or party.leader_id != character.id:
				return
			party.leader_loot = bool(message.get("leader_loot", false))
			_send_to_party(party, Packet.party_result(Packet.PARTY_RESULT_LOOT_CHANGED, "", 0, party.leader_loot))
			_send_party_data(party)


## The "no leader change" field limit (social.md "Party" 7; v83's bit, assumed for CW).
const NO_LEADER_CHANGE_LIMIT: int = 0x800000


## [param session]'s answer to an invite ([constant Packet.PARTY_REPLY]).
func handle_reply(session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var waiting: Dictionary = _invites.get(character.id, { })
	var invite: Dictionary = waiting.get(int(message.get("inviter_id", 0)), { })
	if invite.is_empty():
		return
	waiting.erase(int(invite["inviter_id"]))
	if waiting.is_empty():
		_invites.erase(character.id)
	var inviter: ClientSession = find_session(int(invite["inviter_id"]))
	var answer: int = int(message.get("answer", Packet.INVITE_DECLINED))
	if answer != Packet.INVITE_ACCEPTED:
		if inviter != null:
			var result: int = {
				Packet.INVITE_BUSY: Packet.PARTY_RESULT_BUSY,
				Packet.INVITE_BLOCKED: Packet.PARTY_RESULT_BLOCKED,
			}.get(answer, Packet.PARTY_RESULT_DECLINED)
			inviter.send_to_client(Packet.party_result(result, character.stats.character_name))
		return
	var party: ServerParty = _parties.get(int(invite["party_id"]))
	if get_party(character.id) != null:
		session.send_to_client(Packet.party_result(Packet.PARTY_RESULT_ALREADY_IN))
		return
	if party == null:
		session.send_to_client(Packet.party_result(Packet.PARTY_RESULT_NOT_FOUND))
		return
	if party.is_full():
		session.send_to_client(Packet.party_result(Packet.PARTY_RESULT_FULL))
		return
	party.set_member(character, session.channel, _get_map(session))
	_party_of[character.id] = party
	_send_to_party(
		party,
		Packet.party_result(Packet.PARTY_RESULT_JOINED, character.stats.character_name, character.id, party.leader_loot),
	)
	_send_party_data(party)
	_exchange_hp(session)


## A party chat line from [param session]: to each listed recipient that is online and in the sender's party (not
## back to the sender, whose client logged it already). The text is cut to the chat limit.
func relay_chat(session: ClientSession, message: Dictionary) -> void:
	var party: ServerParty = get_party(session.character.id)
	if party == null:
		return
	var text: String = str(message.get("text", "")).left(CHAT_LIMIT)
	for recipient_id: Variant in message.get("recipients", []):
		var recipient: ClientSession = find_session(int(recipient_id))
		if recipient != null and recipient != session and party.has_member(recipient.character.id):
			recipient.send_to_client(
				Packet.group_chat_line(
					Packet.GROUP_PARTY,
					session.character.id,
					session.character.stats.character_name,
					text,
				)
			)


## [param session]'s character came online on a channel (login or channel change): its record and the party data.
func on_enter_game(session: ClientSession) -> void:
	var party: ServerParty = get_party(session.character.id)
	if party == null:
		return
	party.set_member(session.character, session.channel, _get_map(session))
	_send_party_data(party)


## [param session]'s character left the game. A channel change ([param migrating]) changes nothing; a disconnect
## marks it offline, and a leader's passes the lead to the first online member.
func on_leave_game(session: ClientSession, migrating: bool) -> void:
	var character: ServerCharacter = session.character
	_invites.erase(character.id)
	_hp_sent.erase(character.id)
	var party: ServerParty = get_party(character.id)
	if party == null or migrating:
		return
	party.set_member(character, ServerParty.OFFLINE, 0)
	if party.leader_id == character.id:
		for member_id: int in party.member_ids:
			if party.is_online(member_id):
				_set_leader(party, member_id, true)
				return
	_send_party_data(party)


## [param session] entered a field: the party learns its map, and it and the members there see each other's HP.
func on_field_entered(session: ClientSession) -> void:
	var party: ServerParty = get_party(session.character.id)
	if party == null:
		return
	party.set_member(session.character, session.channel, _get_map(session))
	_send_party_data(party)
	_exchange_hp(session)


## [param session]'s level or job changed (the party tab shows both).
func on_growth(session: ClientSession) -> void:
	var party: ServerParty = get_party(session.character.id)
	if party != null:
		party.set_member(session.character, session.channel, _get_map(session))
		_send_party_data(party)


## Runs the invite timeouts and sends changed HP to the members on the same map.
func tick(elapsed_ms: int) -> void:
	_now_ms += elapsed_ms
	for invitee_id: int in _invites.keys():
		var waiting: Dictionary = _invites[invitee_id]
		for inviter_id: int in waiting.keys():
			if _now_ms - int(waiting[inviter_id]["expires_ms"]) >= 0:
				waiting.erase(inviter_id)
		if waiting.is_empty():
			_invites.erase(invitee_id)
	for party: ServerParty in _parties.values():
		for member_id: int in party.member_ids:
			if not party.is_online(member_id):
				continue
			var session: ClientSession = find_session(member_id)
			if session == null or session.field == null:
				continue
			var hp: Array = [session.character.stats.hp, session.character.get_max_hp()]
			if _hp_sent.get(member_id, []) != hp:
				_hp_sent[member_id] = hp
				_send_hp(session, hp)


## The party members [param session] shares a map with (itself excluded).
func get_members_in_field(session: ClientSession) -> Array[ClientSession]:
	var found: Array[ClientSession] = []
	var party: ServerParty = get_party(session.character.id)
	if party == null or session.field == null:
		return found
	for other: ClientSession in session.field.sessions:
		if other != session and party.has_member(other.character.id):
			found.append(other)
	return found


func _create(session: ClientSession) -> ServerParty:
	var party := ServerParty.new(_next_party_id)
	_next_party_id += 1
	party.leader_id = session.character.id
	party.set_member(session.character, session.channel, _get_map(session))
	_parties[party.id] = party
	_party_of[session.character.id] = party
	_send_party_data(party)
	return party


## An invite from [param session] (social.md "Party" 3): a character without a party gets one first; only the
## leader of a party with room may invite, never itself, nor someone already in a party.
func _invite(session: ClientSession, party: ServerParty, target_name: String) -> void:
	var character: ServerCharacter = session.character
	if party != null and party.leader_id != character.id:
		session.send_to_client(Packet.party_result(Packet.PARTY_RESULT_NOT_LEADER))
		return
	if party != null and party.is_full():
		session.send_to_client(Packet.party_result(Packet.PARTY_RESULT_FULL))
		return
	var target: ClientSession = find_session_by_name(target_name)
	if target == null:
		session.send_to_client(Packet.party_result(Packet.PARTY_RESULT_NOT_FOUND, target_name))
		return
	if target == session:
		session.send_to_client(Packet.party_result(Packet.PARTY_RESULT_INVITED_SELF))
		return
	if get_party(target.character.id) != null:
		session.send_to_client(
			Packet.party_result(Packet.PARTY_RESULT_INVITEE_IN_PARTY, target.character.stats.character_name)
		)
		return
	# The same invite still pending: the inviter hears so (SP 285; social.md "Party" 4).
	var waiting: Dictionary = _invites.get_or_add(target.character.id, { })
	if waiting.has(character.id):
		session.send_to_client(
			Packet.party_result(Packet.PARTY_RESULT_ALREADY_INVITED, target.character.stats.character_name)
		)
		return
	if party == null:
		party = _create(session)
	waiting[character.id] = {
		"inviter_id": character.id,
		"party_id": party.id,
		"expires_ms": _now_ms + INVITE_TIMEOUT_MS,
	}
	target.send_to_client(
		Packet.party_invite(character.id, character.stats.character_name, character.stats.level, character.stats.job)
	)
	session.send_to_client(Packet.party_result(Packet.PARTY_RESULT_INVITE_SENT, target.character.stats.character_name))


## Takes [param character_id] out of [param party] ([param result]: left or expelled), telling everyone (it too).
func _remove(party: ServerParty, character_id: int, result: int) -> void:
	var record: Dictionary = party.members.get(character_id, { })
	_send_to_party(party, Packet.party_result(result, str(record.get("name", "")), character_id))
	party.remove_member(character_id)
	_party_of.erase(character_id)
	_hp_sent.erase(character_id)
	var gone: ClientSession = find_session(character_id)
	if gone != null:
		gone.send_to_client(Packet.party_data({ }))
	_send_party_data(party)


## The leader left: the party ends for everyone (social.md "Party" 5).
func _disband(party: ServerParty) -> void:
	_send_to_party(party, Packet.party_result(Packet.PARTY_RESULT_DISBANDED))
	for member_id: int in party.member_ids:
		_party_of.erase(member_id)
		_hp_sent.erase(member_id)
		var member: ClientSession = find_session(member_id)
		if member != null:
			member.send_to_client(Packet.party_data({ }))
	_parties.erase(party.id)
	for invitee_id: int in _invites.keys():
		var waiting: Dictionary = _invites[invitee_id]
		for inviter_id: int in waiting.keys():
			if int(waiting[inviter_id]["party_id"]) == party.id:
				waiting.erase(inviter_id)
		if waiting.is_empty():
			_invites.erase(invitee_id)


func _set_leader(party: ServerParty, character_id: int, by_disconnect: bool) -> void:
	party.leader_id = character_id
	_send_to_party(
		party,
		Packet.party_result(
			Packet.PARTY_RESULT_LEADER_CHANGED,
			str(party.members[character_id]["name"]),
			character_id,
			by_disconnect,
		),
	)
	_send_party_data(party)


func _send_party_data(party: ServerParty) -> void:
	_send_to_party(party, Packet.party_data(party.describe()))


func _send_to_party(party: ServerParty, message: Dictionary) -> void:
	for member_id: int in party.member_ids:
		var member: ClientSession = find_session(member_id)
		if member != null:
			member.send_to_client(message)


## [param session]'s HP to the members on its map, and theirs to it.
func _exchange_hp(session: ClientSession) -> void:
	var party: ServerParty = get_party(session.character.id)
	if party == null:
		return
	var hp: Array = [session.character.stats.hp, session.character.get_max_hp()]
	_hp_sent[session.character.id] = hp
	_send_hp(session, hp)
	for other: ClientSession in get_members_in_field(session):
		session.send_to_client(
			Packet.party_hp(other.character.id, other.character.stats.hp, other.character.get_max_hp())
		)


func _send_hp(session: ClientSession, hp: Array) -> void:
	for other: ClientSession in get_members_in_field(session):
		other.send_to_client(Packet.party_hp(session.character.id, int(hp[0]), int(hp[1])))


static func _get_map(session: ClientSession) -> int:
	return session.field.map_id if session.field != null else session.character.map_id
