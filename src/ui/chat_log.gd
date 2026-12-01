## The chat log's lines (decomp/spec/social.md "Chat log"): each has a log type that picks its text and background
## colors, and the time it arrived. Each type keeps up to [constant MAX_LINES] lines, trimmed back to
## [constant TRIM_TO] when it overflows. The log is kept once; its tabs (social.md "Chat tabs: All and Social") are
## filters on the line types, and the selected one is shared by the log window and the collapsed preview.
class_name ChatLog
extends RefCounted

## A line was added (or old ones trimmed): views redraw.
signal changed
## Another tab was selected: views show its lines from the newest.
signal tab_changed

const MAX_LINES: int = 500
const TRIM_TO: int = 100
const MAX_RECORDS: int = 200
## The fixed tabs, in the strip's order (SP 5959 "All", SP 5960 "Social").
const TAB_ALL: int = 0
const TAB_SOCIAL: int = 1
const TAB_NAMES: Array[String] = ["All", "Social"]
## The line types the Social tab hides (social.md "Chat tabs: All and Social" 4): the megaphones (12, 13, 15, 37),
## the item notices (23, 25, 26), the loot-box notice (40) and the other megaphone-family types. Every other type,
## the system lines included, shows in both tabs.
const SOCIAL_HIDDEN: Array[int] = [12, 13, 15, 16, 17, 18, 19, 20, 23, 25, 26, 27, 37, 38, 39, 40, 41]

## Log types live in [ChatType]; these two stay for the chat log view and the tests.
const WHISPER: int = ChatType.WHISPER
const SYSTEM: int = ChatType.SYSTEM

## Text color by type (ChatLine__GetFont_q, decomp/spec/ui-drawing.md "Chat"; ARGB there); types missing here are
## white. 1 (whisper) and 3 (buddy) come from the user palette, here its defaults; 4 and 5 too (their palette
## entries aren't known, white is assumed). Types from [constant SYSTEM_VARIANT] up are system lines.
const TEXT_COLORS: Dictionary[int, Color] = {
	1: Color(0x00FF00FF),
	2: Color(0xFF99CCFF),
	3: UiColors.HIGHLIGHT,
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
## The selected tab ([constant TAB_ALL] or [constant TAB_SOCIAL]); [method select_tab] changes it.
var selected_tab: int = TAB_ALL
var _counts: Dictionary[int, int] = { }
## The users' chat lines a report attaches (social.md "Report" 5-6): {"sender", "text", "kind" (the line's type)},
## oldest first, at most [constant MAX_RECORDS].
var records: Array[Dictionary] = []


## Adds [param text] as the newest line of [param type], stamped with the local time.
## [param extras]: a megaphone line's badge ({"channel", "whisper"}), drawn after its "Name :" prefix.
func add_line(text: String, type: int = ChatType.NORMAL, extras: Dictionary = { }) -> void:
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


## Whether a line of [param type] shows on tab [param tab].
static func is_in_tab(tab: int, type: int) -> bool:
	return tab != TAB_SOCIAL or type not in SOCIAL_HIDDEN


## The lines the selected tab shows, oldest first.
func get_tab_lines() -> Array[Array]:
	if selected_tab == TAB_ALL:
		return lines
	return lines.filter(
		func(line: Array) -> bool:
			return is_in_tab(selected_tab, int(line[0])),
	)


## Selects tab [param index] (a press on it, or a megaphone going out) and saves it as the chat tab option, also
## when it was selected already (social.md "Chat tabs: All and Social" 5-7).
func select_tab(index: int) -> void:
	index = index if index >= 0 and index < TAB_NAMES.size() else TAB_ALL
	GameOptions.get_options().save_value(GameOptions.CHAT_TAB, index)
	if index != selected_tab:
		selected_tab = index
		tab_changed.emit()


## Selects the saved tab (when the log window is made); an index past the tabs is the All tab.
func restore_tab() -> void:
	var saved: int = GameOptions.get_options().get_value(GameOptions.CHAT_TAB)
	var index: int = saved if saved < TAB_NAMES.size() else TAB_ALL
	if index != selected_tab:
		selected_tab = index
		tab_changed.emit()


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
	return TEXT_COLORS[ChatType.SYSTEM] if type >= SYSTEM_VARIANT else TEXT_COLORS.get(type, Color.WHITE)


## The type's background, transparent when it has none.
static func get_background(type: int) -> Color:
	return BACKGROUNDS.get(type, Color.TRANSPARENT)
