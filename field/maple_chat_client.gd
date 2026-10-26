## The client's side of MapleChat (social.md "MapleChat" 4-5d): opening a room (the MapleChat key, the Shortcut
## menu's Messenger, /mchat /chat /c), the window and its room log, the invite notice and its answer, the result
## notices, and leaving. Create, chat and invite wait 500 ms after the last of them (the exclusive request gap).
class_name MapleChatClient
extends RefCounted

## The result notices (String/StringTable.img SID_MAPLECHAT_*).
## The room's claim: the Report window on [param records], the room's chat (social.md "Report" 5).
signal report_wanted(records: Array[Dictionary])

const ALREADY_IN_ROOM: String = "That user is already in this chat room."
const ROOM_NOT_FOUND: String = "Cannot find the room, or the room no longer exists."
const ROOM_FULL: String = "The chat room is full."
const NO_TARGET: String = "Cannot find that user."
const UNKNOWN: String = "You cannot do that right now."
const USER_ENTERED: String = "%s has entered."
const USER_LEFT: String = "%s has left the room."
const DECLINED: String = "%s has declined the invitation."
const CONFIRM_EXIT: String = "Will you exit this chat room?"
## The invite notice's lines (SP 1086, then the inviter's name and a period) and its icon.
const INVITE_FROM: String = "Chat invite from"
const INVITE_NAME: String = "%s."
const INVITE_ICON: String = "FadeYesNo/icon2"
## The invite button's prompt (SP 4685) and the command help.
const INVITE_PROMPT: String = "Please enter a character name."
const HELP: String = "Start Maple Chat + Invite"
const COMMANDS: Array[String] = ["/mchat", "/chat", "/c"]
const REQUEST_GAP_MS: int = 500

## The room you are in, 0 for none.
var room_id: int = 0
## Whether a name is on the blacklist (its invites are declined without a notice, its lines dropped).
## The room's chat lines for a report ({"sender", "text", "kind"}), oldest first; a new room starts empty.
var chat_records: Array[Dictionary] = []
var is_blacklisted: Callable = func(_name_text: String) -> bool:
	return false
var _hud: Hud
## The room chat's throttle (ChatThrottle; social.md Trade 8, MapleChat 5c): refused lines show its notice.
var _throttle := ChatThrottle.new()
var _send: Callable
var _get_character_id: Callable
var _window: MapleChatWindow
## Whether the room's first member list has come (it adds no enter lines).
var _has_members: bool = false
var _last_request_ms: int = -REQUEST_GAP_MS


## [param hud] shows the window and notices; [param send] sends a message to the server; the getter gives the local
## character's id.
func _init(hud: Hud, send: Callable, get_character_id: Callable) -> void:
	_hud = hud
	_send = send
	_get_character_id = get_character_id


## The MapleChat key, the Messenger entry or a command: outside a room create one, inside switch the window's mode.
func open() -> void:
	if room_id == 0:
		if _window == null and _gate():
			_send.call(Packet.maple_chat(Packet.MAPLE_CHAT_CREATE))
		return
	if _window != null:
		_window.toggle_from_key()
		_hud.raise_window(_window)


## The user menu's MapleChat: in a room (or with the window open) invite [param name_text], otherwise create a room
## with them (social.md "MapleChat"; ui.md 30).
func invite_name(name_text: String) -> void:
	if room_id != 0 or _window != null:
		for member_name: String in _get_names(_window.members if _window != null else []):
			if member_name.nocasecmp_to(name_text) == 0:
				_hud.show_notice(ALREADY_IN_ROOM)
				return
		if _gate():
			_send.call(Packet.maple_chat(Packet.MAPLE_CHAT_INVITE, { "name": name_text }))
	elif _gate():
		_send.call(Packet.maple_chat(Packet.MAPLE_CHAT_CREATE, { "name": name_text }))


## Handles /mchat, /chat and /c (any text after them is ignored; "/?" shows the help). False for other lines.
func run_command(line: String) -> bool:
	var words: PackedStringArray = line.strip_edges().split(" ", false, 1)
	if words.is_empty() or not words[0].to_lower() in COMMANDS:
		return false
	if words.size() > 1 and words[1].strip_edges() == "/?":
		_hud.chat_log.add_line(HELP, ChatType.SYSTEM)
	else:
		open()
	return true


func register(router: MessageRouter) -> void:
	router.on(Packet.MAPLE_CHAT_EVENT, _on_maple_chat_event)


## A MapleChat event from the server.
func _on_maple_chat_event(message: Dictionary) -> void:
	var event_room: int = int(message.get("room_id", 0))
	match int(message.get("action", -1)):
		Packet.MAPLE_CHAT_EVENT_OPENED, Packet.MAPLE_CHAT_EVENT_JOIN_RESULT:
			var result: int = int(message.get("result", Packet.MAPLE_CHAT_OK))
			if result != Packet.MAPLE_CHAT_OK:
				_hud.show_notice(_get_error_text(result))
			elif room_id == 0:
				room_id = event_room
				_open_window()
		Packet.MAPLE_CHAT_EVENT_CLOSED:
			if event_room == room_id:
				_close()
		Packet.MAPLE_CHAT_EVENT_LINE:
			var sender: String = str(message.get("name", ""))
			if event_room == room_id and _window != null and not is_blacklisted.call(sender):
				chat_records.append({ "sender": sender, "text": str(message.get("text", "")), "kind": 0 })
				_window.add_member_line(sender, str(message.get("text", "")))
		Packet.MAPLE_CHAT_EVENT_MEMBERS:
			if event_room == room_id and _window != null:
				_set_members(message.get("members", []))
		Packet.MAPLE_CHAT_EVENT_INVITE:
			_show_invite(event_room, str(message.get("name", "")))
		Packet.MAPLE_CHAT_EVENT_DECLINED:
			if event_room == room_id and _window != null:
				_window.add_system_line(DECLINED % message.get("name", ""))


func _get_error_text(result: int) -> String:
	match result:
		Packet.MAPLE_CHAT_ALREADY_IN:
			return ALREADY_IN_ROOM
		Packet.MAPLE_CHAT_NOT_FOUND:
			return ROOM_NOT_FOUND
		Packet.MAPLE_CHAT_FULL:
			return ROOM_FULL
		Packet.MAPLE_CHAT_NO_USER, Packet.MAPLE_CHAT_NO_USER + 1:
			return NO_TARGET
	return UNKNOWN


func _open_window() -> void:
	_has_members = false
	_window = MapleChatWindow.create()
	chat_records = []
	_window.report_requested.connect(
		func() -> void:
			report_wanted.emit(chat_records),
	)
	_window.own_id = int(_get_character_id.call())
	_window.send_requested.connect(_send_chat)
	_window.invite_requested.connect(_ask_invite)
	_window.leave_requested.connect(_ask_leave)
	_hud.show_maple_chat(_window, _ask_leave)


## Enter / leave lines from the member list's changes, slot by slot (social.md "MapleChat" 5c; audit P56-10): an
## empty slot filled is an enter, a filled one emptied a leave (enters first), a member swapped for another nothing.
## The first list shows the character's own entry only (live, mc.c 0x14121802A).
func _set_members(records: Array) -> void:
	var before: Dictionary = _by_slot(_window.members)
	var after: Dictionary = _by_slot(records)
	_window.set_members(records)
	if not _has_members:
		for record: Dictionary in after.values():
			if int(record.get("character_id", 0)) == _window.own_id:
				_window.add_system_line(USER_ENTERED % str(record.get("name", "")))
		_has_members = true
		return
	for slot: int in after:
		if not before.has(slot):
			_window.add_system_line(USER_ENTERED % str((after[slot] as Dictionary).get("name", "")))
	for slot: int in before:
		if not after.has(slot):
			_window.add_system_line(USER_LEFT % str((before[slot] as Dictionary).get("name", "")))


## The occupied slots of [param records]: slot → record.
static func _by_slot(records: Array) -> Dictionary:
	var occupied: Dictionary = { }
	for record: Variant in records:
		if int((record as Dictionary).get("character_id", 0)) != 0:
			occupied[int((record as Dictionary).get("slot", 0))] = record
	return occupied


func _get_names(records: Array) -> Array[String]:
	var names: Array[String] = []
	for record: Variant in records:
		if int((record as Dictionary).get("character_id", 0)) != 0:
			names.append(str((record as Dictionary).get("name", "")))
	return names


## The invite button: asks for a name; one already in the room gets the notice, else the invite goes out.
func _ask_invite() -> void:
	_hud.ask_name(
		INVITE_PROMPT,
		func(name_text: String) -> void:
			if name_text.is_empty() or _window == null:
				return
			for member_name: String in _get_names(_window.members):
				if member_name.nocasecmp_to(name_text) == 0:
					_hud.show_notice(ALREADY_IN_ROOM)
					return
			if _gate():
				_send.call(Packet.maple_chat(Packet.MAPLE_CHAT_INVITE, { "name": name_text })),
	)


func _ask_leave() -> void:
	_hud.ask_yes_no(
		CONFIRM_EXIT,
		func() -> void:
			if room_id != 0:
				_send.call(Packet.maple_chat(Packet.MAPLE_CHAT_LEAVE))
			_close(),
	)


func _close() -> void:
	room_id = 0
	if is_instance_valid(_window):
		_window.queue_free()
	_window = null


## An invite to [param invite_room] from [param inviter]: a blacklisted inviter is declined at once; OK joins (unless
## already in a room), Cancel declines, expiry sends nothing.
func _show_invite(invite_room: int, inviter: String) -> void:
	var decline: Dictionary = Packet.maple_chat(Packet.MAPLE_CHAT_DECLINE, { "room_id": invite_room, "name": inviter })
	# Chat Invites off declines at once, as by hand (ui-windows.md 73b).
	if is_blacklisted.call(inviter) or not GameOptions.get_options().is_on(GameOptions.CHAT_INVITE):
		_send.call(decline)
		return
	# The only silent request notice (audio.md 11).
	var notice: RequestNotice = _hud.show_request_notice(
		INVITE_FROM,
		INVITE_NAME % inviter,
		INVITE_ICON,
		RequestNotice.BACKGROUND,
		true,
		true,
	)
	notice.answered.connect(
		func(accepted: bool) -> void:
			if not accepted:
				_send.call(decline)
			elif room_id == 0 and _window == null:
				_send.call(Packet.maple_chat(Packet.MAPLE_CHAT_ACCEPT, { "room_id": invite_room })),
	)


## The 500 ms gap between create, chat and invite requests.
func _gate() -> bool:
	var now: int = Time.get_ticks_msec()
	if now - _last_request_ms < REQUEST_GAP_MS:
		return false
	_last_request_ms = now
	return true


## Sends a room chat line through the throttle (a refusal shows its notice, a line in the lockout is dropped).
func _send_chat(text: String) -> void:
	match _throttle.check(text, Time.get_ticks_msec()):
		ChatThrottle.Verdict.REFUSED:
			_hud.show_notice(ChatThrottle.TOO_MUCH_CHATTING)
		ChatThrottle.Verdict.SEND:
			if _gate():
				_send.call(Packet.maple_chat(Packet.MAPLE_CHAT_CHAT, { "text": text }))
