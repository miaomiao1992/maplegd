## The client's exclusive request gate (CanSendExclRequest, decomp/spec/items.md 8): one request at a time across the
## whole client (item moves, drops, uses, gather / sort, revive in town …). A request waits for the server's
## exclusive answer (a stat change or inventory operation with the exclusive flag) or a map change; the next one
## needs a gap from the last request or answer, whichever came later, and the character alive. Item requests,
## pickups, portal transfers and channel changes all share it.
class_name ExclusiveGate
extends RefCounted

const DEFAULT_GAP_MS: int = 500

var pending: bool = false
## When the last request went out or the last answer came.
var _last_ms: int = -DEFAULT_GAP_MS


## Whether a request may go out now: nothing pending, [param gap_ms] since the last request or answer, and
## [param alive].
func can_send(alive: bool, gap_ms: int = DEFAULT_GAP_MS) -> bool:
	return not pending and Time.get_ticks_msec() - _last_ms >= gap_ms and alive


## Sends a request through the gate: true (and pending) when [method can_send] allows it.
func begin(alive: bool, gap_ms: int = DEFAULT_GAP_MS) -> bool:
	if not can_send(alive, gap_ms):
		return false
	pending = true
	_last_ms = Time.get_ticks_msec()
	return true


## The server answered, or the map changed: requests are allowed again, timed from now.
func clear() -> void:
	pending = false
	_last_ms = Time.get_ticks_msec()
