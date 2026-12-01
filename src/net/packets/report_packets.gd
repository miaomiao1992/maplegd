## Reports' messages (social.md "Report"; [ServerReports]): the result codes and their builders.
## The ops stay in [Packet], the op registry.
class_name ReportPackets
extends RefCounted

## A result's "code".
const SUCCESS: int = 2
const TRY_LATER: int = 65
const CHECK_NAME: int = 66
const NO_CONNECTION: int = 67
const LIMIT: int = 68
const HOURS: int = 69
const OTHER_CHANNEL: int = 70
const FALSE_CITED: int = 71
const SELF: int = 72


static func report(reason: int, target: String, details: String, records: Array) -> Dictionary:
	return { "op": Packet.REPORT, "reason": reason, "name": target, "details": details, "records": records }


static func report_result(code: int, limit: int = 0, used: int = 0) -> Dictionary:
	return { "op": Packet.REPORT_RESULT, "code": code, "limit": limit, "used": used }


static func report_state(limit: int, used: int, is_open: bool) -> Dictionary:
	return { "op": Packet.REPORT_STATE, "limit": limit, "used": used, "open": is_open }
