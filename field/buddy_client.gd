## The client's buddies and blacklist (social.md "Buddy list", "Group chat"; ui-windows.md 52): the list the server
## sends, its result lines and notices, incoming requests (a fade notice; a blacklisted requester is declined without
## one), buddies' login notices, the add checks, buddy chat, the selected buddy's location and the blacklist checks
## other systems use.
class_name BuddyClient
extends RefCounted

## The list or blacklist changed.
signal changed
## A buddy's location arrived ("<name> - <where>").
signal location_found(character_id: int, text: String)

## Lines (StringPool ids in social.md): chat 11 unless noted; the modal ones go to a notice.
## SP 4675: the target's Friend Requests option is off.
const NOT_ACCEPTING: String = "%s is currently not accepting any friends."
const REQUEST_SENT: String = "Buddy request successfully sent to %s."
const DECLINED: String = "%s has declined the friend request."
const LIST_FULL: String = "Your buddy list is full."
const THEIR_LIST_FULL: String = "The user's buddy list is full"
const ALREADY_BUDDY: String = "That character is already registered as your buddy."
const ALREADY_WAITING: String = "That player is waiting to be added as a buddy."
const SELF: String = "You can't enter yourself as your buddy."
const GM: String = "Gamemaster is not available as a buddy."
const NOT_REGISTERED: String = "That character is not registered."
const UNKNOWN: String = "The request was denied due to an unknown error."
const BLACKLISTED: String = "%s is currently on your blacklist. Remove them from your blacklist and try again."
const INVALID_NAME: String = "You have entered an invalid character name."
const ALREADY_LISTED: String = "The buddy is already registered."
const ON_BUDDY_LIST: String = "%s is already on your friends list. Remove them and try again."
const NO_BUDDIES: String = "You have no buddies available for chat."
const REQUEST_FROM: String = "Friend request from"
const NAME_LINE: String = "%s."
const LOGGED_IN: String = "has logged in."
const LOGIN_LINE: String = "[Friend] %s has logged in."
const CHAT_LINE: String = "%s : %s"
const CASH_SHOP: String = "Cash Shop"
const EVENT_MAP: String = "Event Map"
const NAME_MIN: int = 4
const NAME_MAX: int = 12

var capacity: int = Buddies.DEFAULT_CAPACITY
var groups: Array = []
## [{"id", "name", "group", "memo", "requested", "job", "level", "channel"}].
var entries: Array = []
var invisible: bool = false
## [{"name", "memo"}].
var blacklist: Array = []
var _hud: Hud
var _send: Callable
var _get_character_name: Callable
var _get_channel: Callable


func _init(hud: Hud, send: Callable, get_character_name: Callable, get_channel: Callable) -> void:
	_hud = hud
	_send = send
	_get_character_name = get_character_name
	_get_channel = get_channel


func is_online(entry: Dictionary) -> bool:
	return int(entry.get("channel", Buddies.OFFLINE)) != Buddies.OFFLINE


## The groups the add dialog offers: "Default Group" first, then the list's own.
func get_group_names() -> Array[String]:
	var names: Array[String] = [Buddies.DEFAULT_GROUP]
	for group: Variant in groups:
		if not str(group) in names:
			names.append(str(group))
	for entry: Dictionary in entries:
		if not str(entry["group"]) in names:
			names.append(str(entry["group"]))
	return names


func is_blacklisted(name_text: String) -> bool:
	for entry: Dictionary in blacklist:
		if str(entry["name"]).nocasecmp_to(name_text) == 0:
			return true
	return false


func find_entry(name_text: String) -> Dictionary:
	for entry: Dictionary in entries:
		if str(entry["name"]).nocasecmp_to(name_text) == 0:
			return entry
	return { }


## The buddy messages from the server.
func register(router: MessageRouter) -> void:
	router.on(Packet.BUDDY_LIST, _on_buddy_list)
	router.on(Packet.BUDDY_RESULT, _on_buddy_result)
	router.on(Packet.BUDDY_INVITE, _on_buddy_invite)
	router.on(Packet.BUDDY_LOGIN, _on_buddy_login)
	router.on(Packet.BUDDY_LOCATION, _on_buddy_location)


func _on_buddy_list(message: Dictionary) -> void:
	capacity = int(message["capacity"])
	groups = message["groups"]
	entries = message["entries"]
	invisible = bool(message["invisible"])
	blacklist = message["blacklist"]
	changed.emit()


func _on_buddy_result(message: Dictionary) -> void:
	_show_result(int(message["result"]), str(message.get("name", "")))


func _on_buddy_invite(message: Dictionary) -> void:
	_show_invite(int(message["character_id"]), str(message["name"]))


func _on_buddy_login(message: Dictionary) -> void:
	# Friend Login off: no notice (ui-windows.md 73b).
	if not GameOptions.get_options().is_on(GameOptions.FRIEND_LOGIN):
		return
	var buddy: String = str(message["name"])
	_hud.show_request_notice(buddy, LOGGED_IN, RequestNotice.LOGIN_ICON, RequestNotice.FRIEND_BACKGROUND, false)
	_hud.chat_log.add_line(LOGIN_LINE % buddy, ChatType.SYSTEM)


func _on_buddy_location(message: Dictionary) -> void:
	location_found.emit(int(message["character_id"]), _describe_location(message))


## Asks to add [param name_text] to [param group] after the client's checks (social.md Buddy 7a, in order).
func add(name_text: String, group: String) -> void:
	name_text = name_text.strip_edges()
	if not WhisperClient._is_valid_name(name_text):
		_hud.show_notice(INVALID_NAME)
	elif find_entry(name_text).get("requested", false):
		_hud.show_notice(ALREADY_WAITING)
	elif not find_entry(name_text).is_empty():
		_hud.show_notice(ALREADY_LISTED)
	elif name_text.nocasecmp_to(str(_get_character_name.call())) == 0:
		_hud.show_notice(SELF)
	elif is_blacklisted(name_text):
		_hud.show_notice(BLACKLISTED % name_text)
	else:
		_send.call(Packet.buddy_request(Packet.BUDDY_ADD, { "name": name_text, "group": group, "memo": "" }))


## Sends a buddy chat line to the buddies online on any channel, logging it at once (no balloon); with none, the
## line SP 141 in the buddy color.
func send_chat(text: String) -> void:
	var recipients: Array = []
	for entry: Dictionary in entries:
		if is_online(entry):
			recipients.append(int(entry["id"]))
	if recipients.is_empty():
		_hud.chat_log.add_line(NO_BUDDIES, ChatType.BUDDY)
		return
	_send.call(Packet.group_chat(Packet.GROUP_BUDDY, recipients, text))
	_hud.chat_log.add_chat_line(
		CHAT_LINE % [_get_character_name.call(), text],
		ChatType.BUDDY,
		_get_character_name.call(),
		text,
	)


func request(action: int, extra: Dictionary = { }) -> void:
	_send.call(Packet.buddy_request(action, extra))


func _show_result(result: int, name_text: String) -> void:
	match result:
		Packet.BUDDY_RESULT_SENT:
			_hud.chat_log.add_line(REQUEST_SENT % name_text, ChatType.SYSTEM)
		Packet.BUDDY_RESULT_DECLINED:
			_hud.chat_log.add_line(DECLINED % name_text, ChatType.SYSTEM)
		Packet.BUDDY_RESULT_LIST_FULL:
			_hud.show_notice(LIST_FULL)
		Packet.BUDDY_RESULT_THEIR_LIST_FULL:
			_hud.show_notice(THEIR_LIST_FULL)
		Packet.BUDDY_RESULT_ALREADY_BUDDY:
			_hud.show_notice(ALREADY_BUDDY)
		Packet.BUDDY_RESULT_ALREADY_WAITING:
			_hud.show_notice(ALREADY_WAITING)
		Packet.BUDDY_RESULT_SELF:
			_hud.show_notice(SELF)
		Packet.BUDDY_RESULT_GM:
			_hud.show_notice(GM)
		Packet.BUDDY_RESULT_NOT_REGISTERED:
			_hud.show_notice(NOT_REGISTERED)
		Packet.BUDDY_RESULT_BLACKLISTED:
			_hud.show_notice(BLACKLISTED % name_text)
		Packet.BUDDY_RESULT_NOT_ACCEPTING:
			_hud.chat_log.add_line(NOT_ACCEPTING % name_text, ChatType.SYSTEM)
		_:
			_hud.show_notice(UNKNOWN)


## An incoming request: auto-declined without a notice from a blacklisted requester, else the fade notice whose OK
## accepts and Cancel declines (expiry answers nothing).
func _show_invite(requester_id: int, requester: String) -> void:
	if is_blacklisted(requester):
		request(Packet.BUDDY_REPLY, { "character_id": requester_id, "accept": false })
		return
	# Friend Requests off: declined on its own, which the requester reads as not accepting (SP 4675).
	if not GameOptions.get_options().is_on(GameOptions.FRIEND_REQUEST):
		request(Packet.BUDDY_REPLY, { "character_id": requester_id, "accept": false, "auto": true })
		return
	var notice: RequestNotice = _hud.show_request_notice(REQUEST_FROM, NAME_LINE % requester, RequestNotice.PARTY_ICON)
	notice.answered.connect(
		func(accepted: bool) -> void:
			request(Packet.BUDDY_REPLY, { "character_id": requester_id, "accept": accepted }),
	)


## "<where>" for a buddy's location answer: the map, Event Map, the channel's name or Cash Shop.
func _describe_location(message: Dictionary) -> String:
	match int(message["kind"]):
		Packet.FIND_MAP:
			var map_id: int = int(message["map_id"])
			if map_id >= Megaphones.EVENT_MAP_FIRST and map_id <= Megaphones.EVENT_MAP_LAST:
				return EVENT_MAP
			var data: MapData = Assets.map_data(map_id) if Assets.has_map(map_id) else null
			return data.map_name if data != null else str(map_id)
		Packet.FIND_OTHER_CHANNEL:
			return str(message.get("channel_name", ""))
		Packet.FIND_CASH_SHOP:
			return CASH_SHOP
	return ""
