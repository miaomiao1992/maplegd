## The chat log's lines (decomp/spec/social.md "Chat log"): each has a log type that picks its text and background
## colors, and the time it arrived. Each type keeps up to [constant MAX_LINES] lines, trimmed back to
## [constant TRIM_TO] when it overflows.
class_name ChatLog
extends RefCounted

## A line was added (or old ones trimmed): views redraw.
signal changed

const MAX_LINES: int = 500
const TRIM_TO: int = 100
const MAX_RECORDS: int = 200

## Log types (decomp/notes/research_passes/social_chat.md "Types in use").
const NORMAL: int = 0
## Gray lines (type 6), e.g. the EXP lost on death.
const GRAY: int = 6
const WHISPER: int = 1
const PARTY: int = 2
const BUDDY: int = 3
const NOTICE: int = 9
const ADMIN: int = 10
const SYSTEM: int = 11
const MEGAPHONE: int = 12
const SUPER_MEGAPHONE: int = 13
const ITEM_MEGAPHONE: int = 15
const DOUBLE_ITEM_MEGAPHONE: int = 37
## A weather item's message ("Name : text"; field.md "Weather" 2).
const WEATHER: int = 31

## Text color by type (ChatLine__GetFont_q, decomp/spec/ui-drawing.md "Chat"; ARGB there); types missing here are
## white. 1 (whisper) and 3 (buddy) come from the user palette, here its defaults; 4 and 5 too (their palette
## entries aren't known, white is assumed). Types from [constant SYSTEM_VARIANT] up are system lines.
const TEXT_COLORS: Dictionary[int, Color] = {
	1: Color(0x00FF00FF),
	2: Color(0xFF99CCFF),
	3: Color(0xFF9900FF),
	6: Color(0xBBBBBBFF),
	20: Color(0xBBBBBBFF),
	7: Color(0xFFFF00FF),
	21: Color(0xFFFF00FF),
	24: Color(0xFFFF00FF),
	28: Color(0xFFFF00FF),
	8: Color(0xFFF080FF),
	9: Color(0x60CEFFFF),
	10: Color(0x000000FF),
	33: Color(0x000000FF),
	11: Color(0xFFAFAFFF),
	12: Color(0x003F7FFF),
	13: Color(0x770042FF),
	15: Color(0x462706FF),
	23: Color(0x462706FF),
	16: Color(0xCDFF00FF),
	17: Color(0x6C4CE3FF),
	18: Color(0xFFFE99FF),
	19: Color(0x462705FF),
	22: Color(0x7DFFEEFF),
	25: Color(0xFC8BE5FF),
	26: Color(0xFC8BE5FF),
	27: Color(0xFC8BE5FF),
	29: Color(0xFFE566FF),
	34: Color(0xFF0000FF),
	35: Color(0xFF0000FF),
	36: Color(0xFF0000FF),
	37: Color(0x09454CFF),
	38: Color(0x0F5962FF),
	39: Color(0x000000FF),
	40: Color(0xFFFFFFFF),
	41: Color(0x0000FFFF),
}
const SYSTEM_VARIANT: int = 10000
## Background color by type; types missing here have none.
const BACKGROUNDS: Dictionary[int, Color] = {
	10: Color(0xFFFFFFB0),
	12: Color(0xCAE7FFB0),
	13: Color(0xFFBFDDCC),
	15: Color(0xFFC600DD),
	19: Color(0x99CC33FF),
	23: Color(0xFFC600DD),
	27: Color(0x4D1AAD2C),
	33: Color(0xFFFF00B0),
	34: Color(0xFFFFFFFF),
	36: Color(0xFFFFFFFF),
	37: Color(0x5DEFDCDD),
	39: Color(0x50F9D7DD),
	40: Color(0xFF5C5980),
}

## [type, text, "[HH:MM]", extras], oldest first; extras: {"channel", "whisper"} for a megaphone's channel badge.
var lines: Array[Array] = []
var _counts: Dictionary[int, int] = { }
## The users' chat lines a report attaches (social.md "Report" 5-6): {"sender", "text", "kind" (the line's type)},
## oldest first, at most [constant MAX_RECORDS].
var records: Array[Dictionary] = []


## Adds [param text] as the newest line of [param type], stamped with the local time.
## [param extras]: a megaphone line's badge ({"channel", "whisper"}), drawn after its "Name :" prefix.
func add_line(text: String, type: int = NORMAL, extras: Dictionary = { }) -> void:
	var now: Dictionary = Time.get_time_dict_from_system()
	lines.append([type, text, "[%02d:%02d]" % [now["hour"], now["minute"]], extras])
	_counts[type] = _counts.get(type, 0) + 1
	if _counts[type] > MAX_LINES:
		_trim(type)
	changed.emit()


## Adds a user's chat line [param text] (as [method add_line]) and its record: [param sender] said [param said].
func add_chat_line(text: String, type: int, sender: String, said: String, extras: Dictionary = { }) -> void:
	records.append({ "sender": sender, "text": said, "kind": type })
	if records.size() > MAX_RECORDS:
		records.pop_front()
	add_line(text, type, extras)


## Drops the oldest lines of [param type] until [constant TRIM_TO] are left.
func _trim(type: int) -> void:
	var excess: int = _counts[type] - TRIM_TO
	var kept: Array[Array] = []
	for line: Array in lines:
		if line[0] == type and excess > 0:
			excess -= 1
			continue
		kept.append(line)
	lines = kept
	_counts[type] = TRIM_TO


static func get_text_color(type: int) -> Color:
	return TEXT_COLORS[SYSTEM] if type >= SYSTEM_VARIANT else TEXT_COLORS.get(type, Color.WHITE)


## The type's background, transparent when it has none.
static func get_background(type: int) -> Color:
	return BACKGROUNDS.get(type, Color.TRANSPARENT)
