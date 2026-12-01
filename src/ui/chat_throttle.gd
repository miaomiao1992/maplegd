## The chat throttle (ChatThrottle__Check_q; decomp/spec/social.md "Sending map chat"): it refuses a 4th identical
## line in a row, or a 4th line within [constant WINDOW_MS] of the line 3 passes back, then locks sending for
## [constant LOCKOUT_MS], during which lines are dropped silently. On a pass it remembers the line; the
## identical-line list (only it) clears every 30 s. The map chat input and each room's chat (trade, MapleChat, mini
## games, player shops; social.md Trade 8, MapleChat 5c) have one. The 4000 ms window of maps with more than 80
## users isn't used: other users aren't counted yet.
class_name ChatThrottle
extends RefCounted

enum Verdict {
	SEND,
	REFUSED,
	DROPPED,
}

const LINES: int = 4
const WINDOW_MS: int = 2000
const LOCKOUT_MS: int = 2800
const RESET_MS: int = 30000
## The refusal, shown in a notice popup.
const TOO_MUCH_CHATTING: String = "Too much chatting can disrupt\r\nother players' ability to play the game."

## When the last lines that passed went out (newest last), the identical lines in a row, when that list last reset,
## and the lockout's end.
var _pass_times: Array[int] = []
var _identical: PackedStringArray = PackedStringArray()
var _identical_since_ms: int = 0
var _locked_until_ms: int = 0


## Whether [param line] may go out at [param now] (ms): [constant Verdict.SEND], [constant Verdict.REFUSED] (the
## notice; the lockout starts) or [constant Verdict.DROPPED] (during the lockout).
func check(line: String, now: int) -> Verdict:
	if now < _locked_until_ms:
		return Verdict.DROPPED
	if not _allows(line, now):
		_locked_until_ms = now + LOCKOUT_MS
		return Verdict.REFUSED
	return Verdict.SEND


func _allows(line: String, now: int) -> bool:
	var repeated: bool = _identical.size() >= LINES - 1
	for previous: String in _identical:
		repeated = repeated and previous == line
	var crowded: bool = (
		_pass_times.size() >= LINES - 1 and now - _pass_times[_pass_times.size() - (LINES - 1)] < WINDOW_MS
	)
	if repeated or crowded:
		return false
	if now - _identical_since_ms >= RESET_MS:
		_identical.clear()
		_identical_since_ms = now
	if not _identical.is_empty() and _identical[-1] != line:
		_identical.clear()
	_identical.append(line)
	if _identical.size() > LINES - 1:
		_identical.remove_at(0)
	_pass_times.append(now)
	if _pass_times.size() > LINES - 1:
		_pass_times.remove_at(0)
	return true
