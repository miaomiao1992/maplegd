## The world's buddy lists and blacklists (social.md "Buddy list", "Group chat"; ui-windows.md 52), kept in each
## character's [member ServerCharacter.social]: requests (to a character online, or saved for one offline and shown at
## its next login), accepting (both lists gain the other) and declining, deleting (from your own list), memos, groups
## (move, rename, delete into "Default Group", order), appearing offline, buddy location, buddy chat and the
## blacklist. A buddy counts as online to you when it is in the game, not appearing offline, and has you listed too.
class_name ServerBuddies
extends RefCounted

## Aliases of [Buddies] kept for the tests and files being edited elsewhere.
const DEFAULT_GROUP: String = Buddies.DEFAULT_GROUP
const BLACKLIST_CAPACITY: int = Buddies.BLACKLIST_CAPACITY
const GROUP_NAME_MAX: int = Buddies.GROUP_NAME_MAX

## Job branches (job % 1000 / 100) that are GMs ([method CharacterStats.is_gm]).
const GM_BRANCHES: Array[int] = [8, 9]
## The most Mr. Goldstein expands a list to (M: v83's cap; CW's is server-side).
const MAX_CAPACITY: int = 100
const MEMO_MAX: int = 200
const CHAT_LIMIT: int = 70

var _world: WorldServer


func _init(world: WorldServer) -> void:
	_world = world


## A buddy request from [param session] ([constant Packet.BUDDY_REQUEST]).
func handle(session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var social: Dictionary = get_social(character)
	match int(message.get("action", -1)):
		BuddyPackets.ADD:
			_add(
				session,
				str(message.get("name", "")),
				str(message.get("group", Buddies.DEFAULT_GROUP)),
				str(message.get("memo", "")),
			)
		BuddyPackets.REPLY:
			_reply(
				session,
				int(message.get("character_id", 0)),
				bool(message.get("accept", false)),
				bool(message.get("auto", false)),
			)
		BuddyPackets.DELETE:
			_remove_entry(social["buddies"], int(message.get("character_id", 0)))
			send_list(session)
		BuddyPackets.MEMO:
			var entry: Dictionary = _find_entry(social["buddies"], int(message.get("character_id", 0)))
			if not entry.is_empty():
				entry["memo"] = str(message.get("memo", "")).left(MEMO_MAX)
			send_list(session)
		BuddyPackets.MOVE:
			var group: String = _clean_group(str(message.get("group", "")))
			if group.is_empty():
				return
			for character_id: Variant in message.get("character_ids", []):
				var entry: Dictionary = _find_entry(social["buddies"], int(character_id))
				if not entry.is_empty():
					entry["group"] = group
			_add_group(social, group)
			send_list(session)
		BuddyPackets.RENAME_GROUP:
			var old_name: String = str(message.get("group", ""))
			var new_name: String = _clean_group(str(message.get("new_name", "")))
			if old_name == Buddies.DEFAULT_GROUP or new_name.is_empty() or new_name == Buddies.DEFAULT_GROUP:
				return
			for entry: Dictionary in social["buddies"]:
				if entry["group"] == old_name:
					entry["group"] = new_name
			var order: Array = social["groups"]
			if old_name in order:
				order[order.find(old_name)] = new_name
			send_list(session)
		BuddyPackets.DELETE_GROUP:
			var group: String = str(message.get("group", ""))
			if group == Buddies.DEFAULT_GROUP:
				return
			for entry: Dictionary in social["buddies"]:
				if entry["group"] == group:
					entry["group"] = Buddies.DEFAULT_GROUP
			(social["groups"] as Array).erase(group)
			send_list(session)
		BuddyPackets.ORDER:
			var order: Array = []
			for group: Variant in message.get("groups", []):
				if str(group) in social["groups"] and not str(group) in order:
					order.append(str(group))
			if order.size() == (social["groups"] as Array).size():
				social["groups"] = order
			send_list(session)
		BuddyPackets.INVISIBLE:
			social["invisible"] = bool(message.get("on", false))
			send_list(session)
			_refresh_buddies_of(character)
		BuddyPackets.FIND:
			_find(session, int(message.get("character_id", 0)))
		BuddyPackets.BLACKLIST_ADD:
			_blacklist_add(session, str(message.get("name", "")), str(message.get("memo", "")))
		BuddyPackets.BLACKLIST_DELETE:
			var blacklist: Array = social["blacklist"]
			for index: int in range(blacklist.size() - 1, -1, -1):
				if str(blacklist[index]["name"]).nocasecmp_to(str(message.get("name", ""))) == 0:
					blacklist.remove_at(index)
			send_list(session)
		BuddyPackets.BLACKLIST_MEMO:
			for entry: Dictionary in social["blacklist"]:
				if str(entry["name"]).nocasecmp_to(str(message.get("name", ""))) == 0:
					entry["memo"] = str(message.get("memo", "")).left(MEMO_MAX)
			send_list(session)


## [param character]'s social data, with its defaults filled in.
static func get_social(character: ServerCharacter) -> Dictionary:
	var social: Dictionary = character.social
	social.get_or_add("buddies", [])
	social.get_or_add("incoming", [])
	social.get_or_add("capacity", Buddies.DEFAULT_CAPACITY)
	social.get_or_add("groups", [])
	social.get_or_add("blacklist", [])
	social.get_or_add("invisible", false)
	return social


## [param session]'s character came into the game (login, or a channel change: [param migrating]): its list, the
## requests that waited for it, and its buddies told (with the login notice for those it newly reached).
func on_enter_game(session: ClientSession, previous_channel: int) -> void:
	send_list(session)
	var social: Dictionary = get_social(session.character)
	for request: Dictionary in social["incoming"]:
		session.send_to_client(BuddyPackets.buddy_invite(int(request["id"]), str(request["name"])))
	if social["invisible"]:
		return
	for other: ClientSession in _get_online_buddies_of(session.character):
		# The login notice: offline → online, or an online buddy moving into your channel (social.md Buddy 5).
		if previous_channel < 0 or (other.channel == session.channel and previous_channel != session.channel):
			other.send_to_client(BuddyPackets.buddy_login(session.character.stats.character_name))
		send_list(other)


## [param session]'s character is leaving the game: its buddies see it offline (unless it only changes channels).
func on_leave_game(session: ClientSession, migrating: bool) -> void:
	if not migrating:
		_refresh_buddies_of(session.character, session)


## Whether [param character]'s buddy list can take [param slots] more without passing [constant MAX_CAPACITY].
static func can_expand(character: ServerCharacter, slots: int) -> bool:
	return int(get_social(character)["capacity"]) + slots <= MAX_CAPACITY


## Adds [param slots] to [param session]'s buddy list capacity (Mr. Goldstein) and sends the list.
func expand(session: ClientSession, slots: int) -> void:
	var social: Dictionary = get_social(session.character)
	social["capacity"] = mini(int(social["capacity"]) + slots, MAX_CAPACITY)
	send_list(session)


## Sends [param session] its buddy list and blacklist.
func send_list(session: ClientSession) -> void:
	var social: Dictionary = get_social(session.character)
	var entries: Array = []
	for entry: Dictionary in social["buddies"]:
		var record: Dictionary = entry.duplicate()
		var other: ClientSession = _world.find_session_by_id(int(entry["id"]))
		var stored: Dictionary = { }
		if other == null and _world.store != null:
			stored = _world.store.get_character(int(entry["id"]))
		record["job"] = other.character.stats.job if other != null else int(stored.get("job", 0))
		record["level"] = other.character.stats.level if other != null else int(stored.get("level", 1))
		record["channel"] = (
			other.channel if other != null and _is_online_to(other.character, session.character.id) else Buddies.OFFLINE
		)
		entries.append(record)
	session.send_to_client(
		BuddyPackets.buddy_list(
			int(social["capacity"]),
			social["groups"],
			entries,
			bool(social["invisible"]),
			social["blacklist"],
		)
	)


## A buddy chat line from [param session]: to each listed recipient online that has it listed, and back to the
## sender, whose client logs its own line only from this (social.md "Group chat").
func relay_chat(session: ClientSession, message: Dictionary) -> void:
	var text: String = TextFilter.keep_typable(str(message.get("text", ""))).left(CHAT_LIMIT)
	var social: Dictionary = get_social(session.character)
	var line: Dictionary = ChatPackets.group_chat_line(
		ChatPackets.GROUP_BUDDY,
		session.character.id,
		session.character.stats.character_name,
		text,
	)
	session.send_to_client(line)
	for recipient_id: Variant in message.get("recipients", []):
		if _find_entry(social["buddies"], int(recipient_id)).is_empty():
			continue
		var other: ClientSession = _world.find_session_by_id(int(recipient_id))
		if (
			other != null and other != session
			and not _find_entry(get_social(other.character)["buddies"], session.character.id).is_empty()
		):
			other.send_to_client(line.duplicate())


## Whether [param name_text] is on [param character]'s blacklist.
static func is_blacklisted(character: ServerCharacter, name_text: String) -> bool:
	for entry: Dictionary in get_social(character)["blacklist"]:
		if str(entry["name"]).nocasecmp_to(name_text) == 0:
			return true
	return false


## A request to add [param name_text] (social.md Buddy 3, 7a): refused when it's you, not a character, a GM, already
## listed or requested, blacklisted, or either list is full; else the target is asked (now, or at its next login).
func _add(session: ClientSession, name_text: String, group: String, memo: String) -> void:
	var character: ServerCharacter = session.character
	var social: Dictionary = get_social(character)
	group = _clean_group(group)
	if group.is_empty():
		group = Buddies.DEFAULT_GROUP
	if name_text.nocasecmp_to(character.stats.character_name) == 0:
		session.send_to_client(BuddyPackets.buddy_result(BuddyPackets.RESULT_SELF))
		return
	var target: ClientSession = _world.find_session_by_name(name_text)
	var stored: Dictionary = _find_stored(name_text) if target == null else { }
	if target == null and stored.is_empty():
		session.send_to_client(BuddyPackets.buddy_result(BuddyPackets.RESULT_NOT_REGISTERED))
		return
	var target_id: int = target.character.id if target != null else int(stored["id"])
	var target_name: String = target.character.stats.character_name if target != null else str(stored["name"])
	var existing: Dictionary = _find_entry(social["buddies"], target_id)
	if not existing.is_empty():
		session.send_to_client(
			BuddyPackets.buddy_result(
				(
					BuddyPackets.RESULT_ALREADY_WAITING
					if existing.get("requested", false)
					else BuddyPackets.RESULT_ALREADY_BUDDY
				),
				target_name,
			)
		)
		return
	if is_blacklisted(character, target_name):
		session.send_to_client(BuddyPackets.buddy_result(BuddyPackets.RESULT_BLACKLISTED, target_name))
		return
	var target_social: Dictionary = (
		get_social(target.character)
		if target != null
		else ((stored.get("data", { }) as Dictionary).get("social", { }) as Dictionary)
	)
	@warning_ignore("integer_division")
	var target_gm: bool = (
		target.character.stats.is_gm() if target != null else int(stored.get("job", 0)) % 1000 / 100 in GM_BRANCHES
	)
	if target_gm:
		session.send_to_client(BuddyPackets.buddy_result(BuddyPackets.RESULT_GM))
		return
	if (social["buddies"] as Array).size() >= int(social["capacity"]):
		session.send_to_client(BuddyPackets.buddy_result(BuddyPackets.RESULT_LIST_FULL))
		return
	if (target_social.get("buddies", []) as Array).size() >= int(
		target_social.get("capacity", Buddies.DEFAULT_CAPACITY)
	):
		session.send_to_client(BuddyPackets.buddy_result(BuddyPackets.RESULT_THEIR_LIST_FULL))
		return
	(
		social["buddies"] as Array
	).append({ "id": target_id, "name": target_name, "group": group, "memo": memo.left(MEMO_MAX), "requested": true })
	_add_group(social, group)
	var request: Dictionary = { "id": character.id, "name": character.stats.character_name }
	if target != null:
		var incoming: Array = get_social(target.character)["incoming"]
		if _find_entry(incoming, character.id).is_empty():
			incoming.append(request)
		target.send_to_client(BuddyPackets.buddy_invite(character.id, character.stats.character_name))
	else:
		_append_offline_request(target_id, request)
	session.send_to_client(BuddyPackets.buddy_result(BuddyPackets.RESULT_SENT, target_name))
	send_list(session)


## [param session]'s answer to [param requester_id]'s request: on accept both lists hold the other (the requester's
## entry stops waiting; the new one goes to "Default Group"); on decline the requester's entry goes.
func _reply(session: ClientSession, requester_id: int, accept: bool, automatic: bool = false) -> void:
	var social: Dictionary = get_social(session.character)
	var request: Dictionary = _find_entry(social["incoming"], requester_id)
	if request.is_empty():
		return
	_remove_entry(social["incoming"], requester_id)
	var requester: ClientSession = _world.find_session_by_id(requester_id)
	if not accept:
		if requester != null:
			_remove_entry(get_social(requester.character)["buddies"], session.character.id)
			# Declined by the target's client on its own (Friend Requests off) reads differently (SP 4675).
			requester.send_to_client(
				BuddyPackets.buddy_result(
					(BuddyPackets.RESULT_NOT_ACCEPTING
						if automatic
						else BuddyPackets.RESULT_DECLINED),
					session.character.stats.character_name,
				)
			)
			send_list(requester)
		else:
			_patch_offline_requester(requester_id, session.character.id, false)
		return
	if (social["buddies"] as Array).size() >= int(social["capacity"]):
		session.send_to_client(BuddyPackets.buddy_result(BuddyPackets.RESULT_LIST_FULL))
		return
	if _find_entry(social["buddies"], requester_id).is_empty():
		(
			social["buddies"] as Array
		).append(
			{
				"id": requester_id,
				"name": str(request["name"]),
				"group": Buddies.DEFAULT_GROUP,
				"memo": "",
				"requested": false,
			}
		)
	if requester != null:
		var entry: Dictionary = _find_entry(get_social(requester.character)["buddies"], session.character.id)
		if not entry.is_empty():
			entry["requested"] = false
		send_list(requester)
	else:
		_patch_offline_requester(requester_id, session.character.id, true)
	send_list(session)


func _find(session: ClientSession, character_id: int) -> void:
	var other: ClientSession = _world.find_session_by_id(character_id)
	if other == null or not _is_online_to(other.character, session.character.id):
		session.send_to_client(BuddyPackets.buddy_location(character_id, FindPackets.NOT_FOUND))
	elif other.in_cash_shop:
		# The footer's "name - Cash Shop" (social.md Whispers 6).
		session.send_to_client(BuddyPackets.buddy_location(character_id, FindPackets.CASH_SHOP))
	elif other.channel != session.channel:
		session.send_to_client(
			BuddyPackets.buddy_location(
				character_id,
				FindPackets.OTHER_CHANNEL,
				0,
				_world.get_channel_name(other.channel),
			)
		)
	else:
		var map_id: int = other.field.map_id if other.field != null else other.character.map_id
		session.send_to_client(BuddyPackets.buddy_location(character_id, FindPackets.MAP, map_id))


func _blacklist_add(session: ClientSession, name_text: String, memo: String) -> void:
	var social: Dictionary = get_social(session.character)
	var blacklist: Array = social["blacklist"]
	var exists: bool = (_world.find_session_by_name(name_text) != null or not _find_stored(name_text).is_empty())
	if not exists or name_text.nocasecmp_to(session.character.stats.character_name) == 0:
		session.send_to_client(BuddyPackets.buddy_result(BuddyPackets.RESULT_NOT_REGISTERED))
		return
	if is_blacklisted(session.character, name_text) or blacklist.size() >= Buddies.BLACKLIST_CAPACITY:
		return
	blacklist.append({ "name": name_text, "memo": memo.left(MEMO_MAX) })
	send_list(session)


## Whether [param character] counts as online to [param viewer_id]: not appearing offline, and listing the viewer.
func _is_online_to(character: ServerCharacter, viewer_id: int) -> bool:
	var social: Dictionary = get_social(character)
	if social["invisible"]:
		return false
	var entry: Dictionary = _find_entry(social["buddies"], viewer_id)
	return not entry.is_empty() and not entry.get("requested", false)


## The online characters that list [param character] as an accepted buddy.
func _get_online_buddies_of(character: ServerCharacter) -> Array[ClientSession]:
	var found: Array[ClientSession] = []
	for entry: Dictionary in get_social(character)["buddies"]:
		var other: ClientSession = _world.find_session_by_id(int(entry["id"]))
		if other != null:
			var back: Dictionary = _find_entry(get_social(other.character)["buddies"], character.id)
			if not back.is_empty() and not back.get("requested", false):
				found.append(other)
	return found


## Resends the lists of [param character]'s online buddies (its status changed), leaving out [param leaving].
func _refresh_buddies_of(character: ServerCharacter, leaving: ClientSession = null) -> void:
	for other: ClientSession in _get_online_buddies_of(character):
		if other != leaving:
			send_list(other)


## An answer to offline [param requester_id]'s request from [param target_id], saved into its stored record (audit
## P56-03): accepted, its waiting entry becomes a buddy; declined, the entry goes.
func _patch_offline_requester(requester_id: int, target_id: int, accept: bool) -> void:
	if _world.store == null:
		return
	var record: Dictionary = _world.store.get_character(requester_id)
	if record.is_empty():
		return
	var data: Dictionary = record.get("data", { })
	var buddies: Array = (data.get_or_add("social", { }) as Dictionary).get_or_add("buddies", [])
	if accept:
		var entry: Dictionary = _find_entry(buddies, target_id)
		if entry.is_empty():
			return
		entry["requested"] = false
	else:
		_remove_entry(buddies, target_id)
	_world.store.save_character(requester_id, data)


## Saves [param request] in offline character [param target_id]'s waiting requests.
func _append_offline_request(target_id: int, request: Dictionary) -> void:
	if _world.store == null:
		return
	var record: Dictionary = _world.store.get_character(target_id)
	var data: Dictionary = record.get("data", { })
	var social: Dictionary = data.get_or_add("social", { })
	var incoming: Array = social.get_or_add("incoming", [])
	if _find_entry(incoming, int(request["id"])).is_empty():
		incoming.append(request)
		_world.store.save_character(target_id, data)


static func _find_entry(entries: Array, character_id: int) -> Dictionary:
	for entry: Dictionary in entries:
		if int(entry["id"]) == character_id:
			return entry
	return { }


static func _remove_entry(entries: Array, character_id: int) -> void:
	for index: int in range(entries.size() - 1, -1, -1):
		if int(entries[index]["id"]) == character_id:
			entries.remove_at(index)


static func _clean_group(group: String) -> String:
	return TextFilter.keep_typable(group).strip_edges().left(Buddies.GROUP_NAME_MAX)


static func _add_group(social: Dictionary, group: String) -> void:
	if group != Buddies.DEFAULT_GROUP and not group in social["groups"]:
		(social["groups"] as Array).append(group)


## The stored character named [param name_text] of this world (another world's characters can't be reached), or an
## empty dictionary.
func _find_stored(name_text: String) -> Dictionary:
	if _world.store == null:
		return { }
	var stored: Dictionary = _world.store.find_character(name_text)
	return stored if not stored.is_empty() and int(stored.get("world", _world.id)) == _world.id else { }
