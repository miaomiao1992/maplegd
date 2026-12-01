## The world's parties (social.md "Party"; drops.md 20a-20g): creating, inviting (the invitee's answer, or the invite
## timing out after [constant INVITE_TIMEOUT_MS]), leaving (the leader's leave disbands), expelling, passing the
## lead (a disconnected leader hands it to the next online member), Pick-Up Rights (the leader picks one of three
## modes, never while a member on its map is in combat), the party data every member gets on each change, login,
## channel change and map change, and each member's HP for the others on the same map. Parties live in memory only.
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


## A party request from [param session] ([constant Packet.PARTY_REQUEST]).
func handle_request(session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var party: ServerParty = get_party(character.id)
	match int(message.get("action", -1)):
		PartyPackets.CREATE:
			if party != null:
				session.send_to_client(PartyPackets.party_result(PartyPackets.RESULT_ALREADY_IN))
				return
			party = _create(session)
			session.send_to_client(PartyPackets.party_result(PartyPackets.RESULT_CREATED))
		PartyPackets.INVITE_PLAYER:
			_invite(session, party, str(message.get("name", "")))
		PartyPackets.LEAVE:
			if party == null:
				session.send_to_client(PartyPackets.party_result(PartyPackets.RESULT_NOT_IN))
				return
			if party.leader_id == character.id:
				_disband(party)
			else:
				_remove(party, character.id, PartyPackets.RESULT_LEFT)
		PartyPackets.EXPEL:
			var target: int = int(message.get("character_id", 0))
			if (
				party == null or party.leader_id != character.id
				or target == character.id or not party.has_member(target)
			):
				session.send_to_client(PartyPackets.party_result(PartyPackets.RESULT_NOT_LEADER))
				return
			_remove(party, target, PartyPackets.RESULT_EXPELLED)
		PartyPackets.CHANGE_LEADER:
			var target: int = int(message.get("character_id", 0))
			if (
				party == null or party.leader_id != character.id
				or target == character.id or not party.is_online(target)
			):
				session.send_to_client(PartyPackets.party_result(PartyPackets.RESULT_CANNOT_CHANGE_LEADER))
				return
			# Refused silently on maps with the "no leader change" field limit (social.md "Party" 7).
			if (
				session.field != null and session.field.data.info != null
				and session.field.data.info.field_limit & NO_LEADER_CHANGE_LIMIT
			):
				return
			_set_leader(party, target, false)
		PartyPackets.SET_LOOT:
			_set_loot(session, party, int(message.get("loot_mode", -1)))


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
	var inviter: ClientSession = _world.find_session_by_id(int(invite["inviter_id"]))
	var answer: int = int(message.get("answer", PartyPackets.INVITE_DECLINED))
	if answer != PartyPackets.INVITE_ACCEPTED:
		if inviter != null:
			var result: int = {
				PartyPackets.INVITE_BUSY: PartyPackets.RESULT_BUSY,
				PartyPackets.INVITE_BLOCKED: PartyPackets.RESULT_BLOCKED,
			}.get(answer, PartyPackets.RESULT_DECLINED)
			inviter.send_to_client(PartyPackets.party_result(result, character.stats.character_name))
		return
	var party: ServerParty = _parties.get(int(invite["party_id"]))
	if get_party(character.id) != null:
		session.send_to_client(PartyPackets.party_result(PartyPackets.RESULT_ALREADY_IN))
		return
	if party == null:
		session.send_to_client(PartyPackets.party_result(PartyPackets.RESULT_NOT_FOUND))
		return
	if party.is_full():
		session.send_to_client(PartyPackets.party_result(PartyPackets.RESULT_FULL))
		return
	party.set_member(character, session.channel, _get_map(session))
	_party_of[character.id] = party
	_send_to_party(
		party,
		PartyPackets.party_result(
			PartyPackets.RESULT_JOINED,
			character.stats.character_name,
			character.id,
			false,
			party.loot_mode,
		),
	)
	_send_party_data(party)
	_exchange_hp(session)


## A party chat line from [param session]: to each listed recipient that is online and in the sender's party, and
## back to the sender, whose client logs its own line only from this (social.md "Group chat"). The text is cut to
## the chat limit.
func relay_chat(session: ClientSession, message: Dictionary) -> void:
	var party: ServerParty = get_party(session.character.id)
	if party == null:
		return
	var text: String = str(message.get("text", "")).left(CHAT_LIMIT)
	var line: Dictionary = ChatPackets.group_chat_line(
		ChatPackets.GROUP_PARTY,
		session.character.id,
		session.character.stats.character_name,
		text,
	)
	session.send_to_client(line)
	for recipient_id: Variant in message.get("recipients", []):
		var recipient: ClientSession = _world.find_session_by_id(int(recipient_id))
		if recipient != null and recipient != session and party.has_member(recipient.character.id):
			recipient.send_to_client(line.duplicate())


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
	party.set_member(character, Parties.OFFLINE, 0)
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
			var session: ClientSession = _world.find_session_by_id(member_id)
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


## The leader's Pick-Up Rights request (social.md "Party" 8): [param loot_mode] becomes the party's mode and every
## member hears it. Refused silently from anyone but the leader, and with the in-combat line while the leader or a
## member on its map is in combat ([method ServerField.is_in_combat]). The drops on the ground keep the mode they
## fell with.
func _set_loot(session: ClientSession, party: ServerParty, loot_mode: int) -> void:
	if (
		party == null or party.leader_id != session.character.id
		or not Parties.is_loot_mode(loot_mode) or loot_mode == party.loot_mode
	):
		return
	if session.field != null:
		var here: Array[ClientSession] = [session]
		here.append_array(get_members_in_field(session))
		for member: ClientSession in here:
			if session.field.is_in_combat(member.character):
				session.send_to_client(PartyPackets.party_result(PartyPackets.RESULT_LOOT_IN_COMBAT))
				return
	party.loot_mode = loot_mode
	_send_to_party(party, PartyPackets.party_result(PartyPackets.RESULT_LOOT_CHANGED, "", 0, false, loot_mode))
	_send_party_data(party)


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
		session.send_to_client(PartyPackets.party_result(PartyPackets.RESULT_NOT_LEADER))
		return
	if party != null and party.is_full():
		session.send_to_client(PartyPackets.party_result(PartyPackets.RESULT_FULL))
		return
	var target: ClientSession = _world.find_session_by_name(target_name)
	if target == null:
		session.send_to_client(PartyPackets.party_result(PartyPackets.RESULT_NOT_FOUND, target_name))
		return
	if target == session:
		session.send_to_client(PartyPackets.party_result(PartyPackets.RESULT_INVITED_SELF))
		return
	if get_party(target.character.id) != null:
		session.send_to_client(
			PartyPackets.party_result(PartyPackets.RESULT_INVITEE_IN_PARTY, target.character.stats.character_name)
		)
		return
	# The same invite still pending: the inviter hears so (SP 285; social.md "Party" 4).
	var waiting: Dictionary = _invites.get_or_add(target.character.id, { })
	if waiting.has(character.id):
		session.send_to_client(
			PartyPackets.party_result(PartyPackets.RESULT_ALREADY_INVITED, target.character.stats.character_name)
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
		PartyPackets.party_invite(
			character.id,
			character.stats.character_name,
			character.stats.level,
			character.stats.job,
		)
	)
	session.send_to_client(
		PartyPackets.party_result(PartyPackets.RESULT_INVITE_SENT, target.character.stats.character_name)
	)


## Takes [param character_id] out of [param party] ([param result]: left or expelled), telling everyone (it too).
func _remove(party: ServerParty, character_id: int, result: int) -> void:
	var record: Dictionary = party.members.get(character_id, { })
	_send_to_party(party, PartyPackets.party_result(result, str(record.get("name", "")), character_id))
	party.remove_member(character_id)
	_party_of.erase(character_id)
	_hp_sent.erase(character_id)
	var gone: ClientSession = _world.find_session_by_id(character_id)
	if gone != null:
		gone.send_to_client(PartyPackets.party_data({ }))
		# Its pick-up priority on the party's drops ends with its membership.
		if gone.field != null:
			gone.field.end_loot_priority_of(character_id)
	_send_party_data(party)


## The leader left: the party ends for everyone (social.md "Party" 5).
func _disband(party: ServerParty) -> void:
	_send_to_party(party, PartyPackets.party_result(PartyPackets.RESULT_DISBANDED))
	for member_id: int in party.member_ids:
		_party_of.erase(member_id)
		_hp_sent.erase(member_id)
		var member: ClientSession = _world.find_session_by_id(member_id)
		if member != null:
			member.send_to_client(PartyPackets.party_data({ }))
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
		PartyPackets.party_result(
			PartyPackets.RESULT_LEADER_CHANGED,
			str(party.members[character_id]["name"]),
			character_id,
			by_disconnect,
		),
	)
	_send_party_data(party)


func _send_party_data(party: ServerParty) -> void:
	_send_to_party(party, PartyPackets.party_data(party.describe()))


func _send_to_party(party: ServerParty, message: Dictionary) -> void:
	for member_id: int in party.member_ids:
		var member: ClientSession = _world.find_session_by_id(member_id)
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
			PartyPackets.party_hp(other.character.id, other.character.stats.hp, other.character.get_max_hp())
		)


func _send_hp(session: ClientSession, hp: Array) -> void:
	for other: ClientSession in get_members_in_field(session):
		other.send_to_client(PartyPackets.party_hp(session.character.id, int(hp[0]), int(hp[1])))


static func _get_map(session: ClientSession) -> int:
	return session.field.map_id if session.field != null else session.character.map_id
