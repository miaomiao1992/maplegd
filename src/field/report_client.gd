## The client side of reports (decomp/spec/social.md "Report"): opens the [ReportWindow] from an entry point with
## its chat records and pre-filled name, keeps the server's daily count and "reporting open" byte (client defaults:
## closed, no limit), tracks the up-to-3 users who recently left the map, and after the window's checks does the
## closed / yourself checks, picks the records and sends the report; the result is a modal notice.
class_name ReportClient
extends FieldClient

const RECENT_MAX: int = 3
## The records' estimated size cap: name + text + extra + 7 per line (social.md "Report" 6).
const RECORD_BUDGET: int = 1600
const RECORD_OVERHEAD: int = 7
const WHISPER_KIND: int = ChatType.WHISPER
## SP 2353 / 2354 / 2356 / 2359 and the failure codes' texts (String/StringPool).
const SUCCESS: String = "Report successful. \nYou can make %d more report(s) today."
const SUCCESS_LAST: String = "The report has been successfully made.\nYou may not report for the rest of the day."
const CLOSED: String = "The reporting system is currently \nundergoing maintenence check."
const SELF: String = "You cannot report yourself.\nPlease check the name of the reported character."
const FAILURES: Dictionary[int, String] = {
	ReportPackets.TRY_LATER: "Please try again later.",
	ReportPackets.CHECK_NAME: "Please re-check the character name, then try again.",
	ReportPackets.NO_CONNECTION: "Unable to connect to the server.",
	ReportPackets.LIMIT: "You have exceeded\nthe number of reports available.",
	ReportPackets.HOURS: "You may only report from %d to %d.",
	ReportPackets.OTHER_CHANNEL: "The character to report is not on the same channel.",
	ReportPackets.FALSE_CITED: "Unable to report due to\n\npreviously being cited for a false report.",
	ReportPackets.SELF: SELF,
}

var limit: int = 0
var used: int = 0
var is_open: bool = false
## [name, left at ms], newest first.
var recent: Array = []
var _window: ReportWindow
## The open window's attached chat records.
var _records: Array[Dictionary] = []


## Opens the window with [param records] (the entry point's chat: {"sender", "text", "kind"}) and [param prefilled]
## (the user menu's name, "" for none). One at a time.
func open(records: Array[Dictionary], prefilled: String = "") -> void:
	if is_instance_valid(_window) and not _window.is_queued_for_deletion():
		return
	_records = records.duplicate()
	_window = ReportWindow.create()
	var own: String = field.player_stats.character_name
	var senders: Array[String] = []
	for record: Dictionary in _records:
		var sender: String = str(record.get("sender", ""))
		if (
			not sender.is_empty() and sender != own and sender not in senders
			and int(record.get("kind", 0)) != WHISPER_KIND
		):
			senders.append(sender)
	_window.chat_senders = senders
	var users: Array[String] = []
	users.assign(_get_map_users())
	_window.map_users = users
	_window.recent_users = recent.duplicate(true)
	_window.prefilled = prefilled
	_window.notice_wanted.connect(hud.show_notice)
	_window.submitted.connect(_submit)
	hud.show_dialog(_window)
	_window.set_count(used, limit if limit > 0 else -1)


## A user left the map: they go to the front of the recently-left list (no duplicates, at most 3).
func on_user_left(user_name: String, now_ms: int) -> void:
	on_user_entered(user_name)
	recent.push_front([user_name, now_ms])
	if recent.size() > RECENT_MAX:
		recent.resize(RECENT_MAX)


## A user came back to the map: off the recently-left list.
func on_user_entered(user_name: String) -> void:
	recent = recent.filter(
		func(entry: Array) -> bool:
			return str(entry[0]) != user_name,
	)


## A map change clears the recently-left list (M).
func on_map_left() -> void:
	recent.clear()


## The names of the other users on the map.
func _get_map_users() -> Array[String]:
	var names: Array[String] = []
	for remote_character: RemoteCharacter in field.remote_characters.values():
		names.append(remote_character.character_name)
	return names


## The Claim key and the rooms' Claim buttons.
func bind_hud() -> void:
	hud.report_wanted.connect(
		func() -> void:
			open(hud.chat_log.records),
	)
	var rooms: Array = [field.trade_client, field.maple_chat_client, field.mini_room_client, field.player_shop_client]
	for room: Variant in rooms:
		room.report_wanted.connect(open)


func register(router: MessageRouter) -> void:
	router.on(Packet.REPORT_STATE, _on_report_state)
	router.on(Packet.REPORT_RESULT, _on_report_result)


func _on_report_state(message: Dictionary) -> void:
	limit = int(message.get("limit", 0))
	used = int(message.get("used", 0))
	is_open = bool(message.get("open", false))


func _on_report_result(message: Dictionary) -> void:
	var code: int = int(message.get("code", 0))
	if code == ReportPackets.SUCCESS:
		limit = int(message.get("limit", limit))
		used = int(message.get("used", used))
		var left: int = maxi(limit - used, 0)
		hud.show_notice(SUCCESS % left if left > 0 else SUCCESS_LAST)
	elif code == ReportPackets.HOURS:
		hud.show_notice(FAILURES[code] % [int(message.get("from", 0)), int(message.get("to", 0))])
	elif FAILURES.has(code):
		hud.show_notice(FAILURES[code])


## The window passed its checks and closed: reporting closed or yourself stop here (nothing sent); else the report
## goes out with the records chat reasons carry.
func _submit(reason: int, target: String, details: String) -> void:
	if not is_open:
		hud.show_notice(CLOSED)
		return
	if target == field.player_stats.character_name:
		hud.show_notice(SELF)
		return
	var records: Array = (
		[]
		if reason in ReportWindow.MAP_REASONS
		else pick_records(_records, target, field.player_stats.character_name)
	)
	send(ReportPackets.report(reason, target, details, records))


## The lines a report carries (social.md "Report" 6): from the newest, chat lines (not whispers) by [param target]
## or [param own], until the estimated size would pass [constant RECORD_BUDGET]; oldest first.
static func pick_records(records: Array[Dictionary], target: String, own: String) -> Array:
	var kept: Array = []
	var total: int = 0
	for index: int in range(records.size() - 1, -1, -1):
		var record: Dictionary = records[index]
		var sender: String = str(record.get("sender", ""))
		if int(record.get("kind", 0)) == WHISPER_KIND or (sender != target and sender != own):
			continue
		var cost: int = (
			sender.to_utf8_buffer().size() + str(record.get("text", "")).to_utf8_buffer().size() + RECORD_OVERHEAD
		)
		if total + cost > RECORD_BUDGET:
			break
		total += cost
		kept.push_front({ "sender": sender, "text": str(record.get("text", "")), "kind": 0 })
	return kept
