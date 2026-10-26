## User reports (decomp/spec/social.md "Report"): the server checks a report, stores it and answers with the result
## and the daily count. The count is per account, [constant DAILY_LIMIT] a server day (live: "Daily Report Count:
## 0/15"), pushed with the "reporting open" byte on field entry. Reporting is always open: no capture shows set hours,
## so result 69 is never sent.
class_name ServerReports
extends RefCounted

const DAILY_LIMIT: int = 15
## The reason codes the window offers (social.md "Report" 2).
const REASONS: Array[int] = [1, 13, 8, 14, 5, 15, 7, 9]
## Reasons that carry chat records.
const MAP_REASONS: Array[int] = [9, 13]
const DAY_KEY: String = "report_day"
const USED_KEY: String = "report_used"
## Caps on what a report keeps (the client's own cap is about 1600 bytes of records).
const MAX_RECORDS: int = 100
const MAX_TEXT: int = 2000

var _server: GameServer


func _init(server: GameServer) -> void:
	_server = server


## Sends [param session] its daily count and the open byte (on field entry).
func send_state(session: ClientSession) -> void:
	session.send_to_client(ReportPackets.report_state(DAILY_LIMIT, get_used(session), true))


## Today's reports by [param session]'s account (0 on a new server date).
func get_used(session: ClientSession) -> int:
	if str(session.account_data.get(DAY_KEY, "")) != _today():
		return 0
	return int(session.account_data.get(USED_KEY, 0))


## A report from [param session] ([constant Packet.REPORT]).
func handle(session: ClientSession, message: Dictionary) -> void:
	if session.character == null:
		return
	var reason: int = int(message.get("reason", 0))
	var target_name: String = str(message.get("name", "")).strip_edges()
	if reason not in REASONS or target_name.is_empty():
		session.send_to_client(ReportPackets.report_result(ReportPackets.TRY_LATER))
		return
	if target_name.nocasecmp_to(session.character.stats.character_name) == 0:
		session.send_to_client(ReportPackets.report_result(ReportPackets.SELF))
		return
	var target: ClientSession = _server.world.find_session_by_name(target_name) if _server.world != null else null
	if target == null:
		session.send_to_client(ReportPackets.report_result(ReportPackets.CHECK_NAME))
		return
	if target not in _server.sessions:
		session.send_to_client(ReportPackets.report_result(ReportPackets.OTHER_CHANNEL))
		return
	var used: int = get_used(session)
	if used >= DAILY_LIMIT:
		session.send_to_client(ReportPackets.report_result(ReportPackets.LIMIT, DAILY_LIMIT, used))
		return
	var records: Array = []
	if reason not in MAP_REASONS:
		for record: Variant in (message.get("records", []) as Array).slice(0, MAX_RECORDS):
			if record is Dictionary:
				records.append(
					{
						"sender": str(record.get("sender", "")).left(MAX_TEXT),
						"text": str(record.get("text", "")).left(MAX_TEXT),
						"kind": int(record.get("kind", 0)),
					}
				)
	var report: Dictionary = {
		"reporter_id": session.character.id,
		"reporter": session.character.stats.character_name,
		"reported": target.character.stats.character_name,
		"reported_id": target.character.id,
		"reason": reason,
		"details": str(message.get("details", "")).left(MAX_TEXT),
		"records": records,
		"channel": _server.channel_id,
		"map_id": session.field.map_id if session.field != null else 0,
	}
	if _server.store != null and not _server.store.save_report(report):
		session.send_to_client(ReportPackets.report_result(ReportPackets.TRY_LATER))
		return
	session.account_data[DAY_KEY] = _today()
	session.account_data[USED_KEY] = used + 1
	if session.account_id > 0 and _server.store != null:
		_server.store.save_account(session.account_id, session.account_data)
	session.send_to_client(ReportPackets.report_result(ReportPackets.SUCCESS, DAILY_LIMIT, used + 1))


static func _today() -> String:
	# UTC, like the other daily resets (the quest pools' days).
	return Time.get_date_string_from_system(true)
