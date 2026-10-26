## The client's side of parties (social.md "Party", "Party messages", "Group chat"): the party data the server sends,
## its result lines, the invite notice and its answer, the client's own refusals before a request goes out, the
## party slash commands and party chat.
class_name PartyClient
extends RefCounted

## The party's data changed (joined, left, a member moved...).
signal changed
## A party member's HP for the overhead bar: character id, hp, max hp.
signal hp_changed(character_id: int, hp: int, max_hp: int)

## Every party line goes to the chat log as a system line (type 11) unless noted (social.md "Party messages").
const CREATED: String = "You have created a new party."
const JOINED: String = "You have joined the party."
const LOOT_LINE: String = "The party's current item pick-up rights is %s."
const LOOT_LEADER: String = "Party Leader"
const LOOT_ALL: String = "All"
const SOMEONE_JOINED: String = "'%s' has joined the party."
const YOU_EXPELLED: String = "You have been expelled from the party."
const YOU_LEFT: String = "You have left the party."
const SOMEONE_EXPELLED: String = "'%s' have been expelled from the party."
const SOMEONE_LEFT: String = "'%s' have left the party."
const LEADER_DISBANDED: String = "You have quit as the leader of the party. The party has been disbanded."
const DISBANDED: String = "You have left the party since the party leader quit."
const LEADER_CHANGED: String = "%s has become the leader of the party."
const LEADER_BY_DISCONNECT: String = "Due to the party leader disconnecting from the game, %s has been assigned as the new leader."
const LOOT_CHANGED: String = "The party's item pick-up rights changed to %s."
## A modal notice.
const INVITE_SENT: String = "You have invited '%s' to your party."
const BLOCKED: String = "%s is currently blocking any party invitations."
const BUSY: String = "'%s' is taking care of another invitation."
const ALREADY_INVITED: String = "You have already invited '%s' to your party."
const DECLINED: String = "%s has denied the party request."
const NOT_FOUND: String = "'%s' could not be found\r\n in the current server."
const FULL: String = "The party you're trying to join is already in full capacity."
## CW's text, missing its opening quote.
const ALREADY_IN_PARTY: String = "%s' is already in a party."
const UNKNOWN_ERROR: String = "Due to an unknown error, your party request failed."
## Client refusals: 287 and 292 are modal notices, the rest chat lines.
const ALREADY_JOINED: String = "Already have joined a party."
const NOT_MASTER: String = "You are not the master of the party."
const INVITED_SELF: String = "You may not invite yourself to the party."
const CANNOT_INVITE: String = "It is impossible to invite someone to the party."
const NOT_IN_PARTY: String = "You have yet to join a party."
const NOT_A_MEMBER: String = "'%s'is not a member of your party."
const PASS_LEADER: String = "Do you wish to pass the leader position to \r\n%s?"
const NO_MEMBER_ONLINE: String = "Either the party doesn't exist or no member of your party is logged on."
## The invite notice's lines (SP 1085, then the inviter's name and a period).
const INVITE_FROM: String = "Party invite from"
const INVITE_NAME: String = "%s."
## Party chat lines: "%s : %s" in the party color.
const CHAT_LINE: String = "%s : %s"
const MAX_MEMBERS: int = 6
## The invite name prompt (SP 1103) and its check (SP 1105; names are 4-12 letters or digits).
const INVITE_PROMPT: String = "Please enter the name of the player you want to invite."
const INCORRECT_ID: String = "Incorrect ID."
const NAME_MIN: int = 4
const NAME_MAX: int = 12

## The party ([method ServerParty.describe]'s data), empty for none.
var party: Dictionary = { }
var _hud: Hud
var _send: Callable
var _get_character_id: Callable
var _get_character_name: Callable
## The invite notice showing, or null.
var _invite_notice: RequestNotice
## Whether a name is on the blacklist (its invites are declined without a notice).
var is_blacklisted: Callable = func(_name_text: String) -> bool:
	return false


## [param hud] shows the lines and notices; [param send] sends a message to the server; the two getters give the
## local character's id and name.
func _init(hud: Hud, send: Callable, get_character_id: Callable, get_character_name: Callable) -> void:
	_hud = hud
	_send = send
	_get_character_id = get_character_id
	_get_character_name = get_character_name


func is_in_party() -> bool:
	return not party.is_empty()


func is_leader() -> bool:
	return is_in_party() and int(party["leader_id"]) == _get_character_id.call()


## The member records in order (each with "character_id", "name", "job", "level", "channel", "map_id").
func get_members() -> Array:
	return party.get("members", [])


## The party member named [param member_name] (any case), or an empty record.
func find_member(member_name: String) -> Dictionary:
	for member: Dictionary in get_members():
		if str(member["name"]).nocasecmp_to(member_name) == 0:
			return member
	return { }


## The party messages from the server.
func register(router: MessageRouter) -> void:
	router.on(Packet.PARTY_DATA, _on_party_data)
	router.on(Packet.PARTY_RESULT, _show_result)
	router.on(Packet.PARTY_INVITE, _show_invite)
	router.on(Packet.PARTY_HP, _on_party_hp)


func _on_party_data(message: Dictionary) -> void:
	party = message["party"]
	changed.emit()


func _on_party_hp(message: Dictionary) -> void:
	hp_changed.emit(int(message["character_id"]), int(message["hp"]), int(message["max_hp"]))


## Runs a party slash command (social.md "Slash commands"); false when [param line] isn't one.
func run_command(line: String) -> bool:
	var words: PackedStringArray = line.strip_edges().split(" ", false, 1)
	var argument: String = words[1].strip_edges() if words.size() > 1 else ""
	match words[0].to_lower():
		"/makeparty":
			create()
		"/leaveparty":
			leave()
		"/partyinvite", "/invite":
			# Without a name it opens the User List on its Party tab (social.md "Party messages", Commands).
			if not argument.is_empty():
				invite(argument)
			elif not (
				is_instance_valid(_hud.user_list_window) and _hud.user_list_window.visible
				and _hud.user_list_window.tab == UserListWindow.Tab.PARTY
			):
				_hud.toggle_user_list(UserListWindow.Tab.PARTY)
		"/partyexpel":
			if not argument.is_empty():
				expel_by_name(argument)
		_:
			return false
	return true


func create() -> void:
	if is_in_party():
		_hud.show_notice(ALREADY_JOINED)
		return
	_send.call(Packet.party_request(Packet.PARTY_CREATE))


## Invites [param target_name], after the client's checks in CW's order: not yourself, the leader of a party with
## room (or no party: the server makes one).
func invite(target_name: String) -> void:
	target_name = target_name.strip_edges()
	if target_name.nocasecmp_to(str(_get_character_name.call())) == 0:
		_system_line(INVITED_SELF)
		return
	if is_in_party() and not is_leader():
		_system_line(NOT_MASTER)
		return
	if get_members().size() >= MAX_MEMBERS:
		_system_line(CANNOT_INVITE)
		return
	_send.call(Packet.party_request(Packet.PARTY_INVITE_PLAYER, { "name": target_name }))


## The invite button: the name prompt (SP 1103), then the name checks (4-12 letters or digits, else "Incorrect ID.";
## not your own: CW shows its whisper text 1106 there, the clone the party's 293) and the invite.
func invite_with_prompt() -> void:
	_hud.ask_name(
		INVITE_PROMPT,
		func(entered: String) -> void:
			var valid: bool = entered.length() >= NAME_MIN and entered.length() <= NAME_MAX
			for character: String in entered:
				valid = (
					valid
					and (
						character.unicode_at(0) < 128
						and (character.is_valid_int() or character.to_lower() != character.to_upper())
					)
				)
			if not valid:
				_hud.show_notice(INCORRECT_ID)
				return
			invite(entered),
	)


## Leaves the party (no confirmation); a leader's leave disbands it.
func leave() -> void:
	if not is_in_party():
		_system_line(NOT_IN_PARTY)
		return
	_send.call(Packet.party_request(Packet.PARTY_LEAVE))


func expel_by_name(member_name: String) -> void:
	if not is_leader():
		_system_line(NOT_MASTER)
		return
	var member: Dictionary = find_member(member_name)
	if member.is_empty():
		_system_line(NOT_A_MEMBER % member_name)
		return
	_send.call(Packet.party_request(Packet.PARTY_EXPEL, { "character_id": int(member["character_id"]) }))


## Passes the lead to [param character_id] after a Yes / No (SP 2782).
func change_leader(character_id: int) -> void:
	if not is_leader():
		_system_line(NOT_MASTER)
		return
	for member: Dictionary in get_members():
		if int(member["character_id"]) == character_id:
			_hud.ask_yes_no(
				PASS_LEADER % member["name"],
				func() -> void:
					_send.call(Packet.party_request(Packet.PARTY_CHANGE_LEADER, { "character_id": character_id })),
			)
			return


## Toggles Pick-Up Rights (the leader's pickup button).
func toggle_loot() -> void:
	if not is_leader():
		_hud.show_notice(NOT_MASTER)
		return
	_send.call(Packet.party_request(Packet.PARTY_SET_LOOT, { "leader_loot": not bool(party["leader_loot"]) }))


## Sends a party chat line to the online members other than the character, and logs it at once (social.md "Group
## chat"); with none online, the system line instead. Returns whether it went out.
func send_chat(text: String) -> bool:
	var recipients: Array = []
	for member: Dictionary in get_members():
		if int(member["character_id"]) != _get_character_id.call() and int(member["channel"]) != Parties.OFFLINE:
			recipients.append(int(member["character_id"]))
	if recipients.is_empty():
		_system_line(NO_MEMBER_ONLINE)
		return false
	_send.call(Packet.group_chat(Packet.GROUP_PARTY, recipients, text))
	_hud.chat_log.add_chat_line(
		CHAT_LINE % [_get_character_name.call(), text],
		ChatType.PARTY,
		_get_character_name.call(),
		text,
	)
	return true


func _show_result(message: Dictionary) -> void:
	var name: String = str(message.get("name", ""))
	var own: bool = int(message.get("character_id", 0)) == _get_character_id.call()
	var loot: String = LOOT_LEADER if bool(message.get("flag", false)) else LOOT_ALL
	match int(message["result"]):
		Packet.PARTY_RESULT_CREATED:
			_system_line(CREATED)
		Packet.PARTY_RESULT_ALREADY_IN:
			_hud.show_notice(ALREADY_JOINED)
		Packet.PARTY_RESULT_NOT_IN:
			_system_line(NOT_IN_PARTY)
		Packet.PARTY_RESULT_NOT_LEADER:
			_system_line(NOT_MASTER)
		Packet.PARTY_RESULT_FULL:
			_system_line(FULL)
		Packet.PARTY_RESULT_NOT_FOUND:
			_system_line(NOT_FOUND % name)
		Packet.PARTY_RESULT_INVITEE_IN_PARTY:
			_system_line(ALREADY_IN_PARTY % name)
		Packet.PARTY_RESULT_INVITED_SELF:
			_system_line(INVITED_SELF)
		Packet.PARTY_RESULT_INVITE_SENT:
			_hud.show_notice(INVITE_SENT % name)
		Packet.PARTY_RESULT_DECLINED:
			_system_line(DECLINED % name)
		Packet.PARTY_RESULT_BUSY:
			_system_line(BUSY % name)
		Packet.PARTY_RESULT_ALREADY_INVITED:
			_system_line(ALREADY_INVITED % name)
		Packet.PARTY_RESULT_BLOCKED:
			_system_line(BLOCKED % name)
		Packet.PARTY_RESULT_JOINED:
			if own:
				# Only your own join adds the Pick-Up Rights line.
				_system_line(JOINED)
				_system_line(LOOT_LINE % loot)
			else:
				_system_line(SOMEONE_JOINED % name)
		Packet.PARTY_RESULT_LEFT:
			_system_line(YOU_LEFT if own else SOMEONE_LEFT % name)
		Packet.PARTY_RESULT_EXPELLED:
			_system_line(YOU_EXPELLED if own else SOMEONE_EXPELLED % name)
		Packet.PARTY_RESULT_DISBANDED:
			_system_line(LEADER_DISBANDED if is_leader() else DISBANDED)
		Packet.PARTY_RESULT_LEADER_CHANGED:
			_system_line((LEADER_BY_DISCONNECT if bool(message.get("flag", false)) else LEADER_CHANGED) % name)
		Packet.PARTY_RESULT_LOOT_CHANGED:
			_system_line(LOOT_CHANGED % loot)
		Packet.PARTY_RESULT_CANNOT_CHANGE_LEADER:
			_system_line(UNKNOWN_ERROR)


## An invite (social.md "Party" 4): auto-declined (busy) while another invite notice shows, else the fade notice,
## whose OK accepts and Cancel declines; letting it expire answers nothing.
func _show_invite(message: Dictionary) -> void:
	var inviter_id: int = int(message["inviter_id"])
	if is_blacklisted.call(str(message["name"])) or not GameOptions.get_options().is_on(GameOptions.PARTY_INVITE):
		_send.call(Packet.party_reply(inviter_id, Packet.INVITE_BLOCKED))
		return
	if is_instance_valid(_invite_notice):
		_send.call(Packet.party_reply(inviter_id, Packet.INVITE_BUSY))
		return
	_invite_notice = _hud.show_request_notice(INVITE_FROM, INVITE_NAME % message["name"], RequestNotice.PARTY_ICON)
	_invite_notice.answered.connect(
		func(accepted: bool) -> void:
			# OK accepts only while the "accept party invites" option is still on (social.md Party 4); else nothing goes.
			if accepted and not GameOptions.get_options().is_on(GameOptions.PARTY_INVITE):
				return
			_send.call(Packet.party_reply(inviter_id, Packet.INVITE_ACCEPTED if accepted else Packet.INVITE_DECLINED)),
	)


func _system_line(text: String) -> void:
	_hud.chat_log.add_line(text, ChatType.SYSTEM)
