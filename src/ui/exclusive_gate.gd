## The client's exclusive request gate (CanSendExclRequest, decomp/spec/items.md 8): one request at a time across the
## whole client (item moves, drops, uses, gather / sort, revive in town …). A request waits for the server's
## exclusive answer (a stat change or inventory operation with the exclusive flag) or a map change; the next one
## needs a gap from the last request or answer, whichever came later, and the character alive. Item requests,
## pickups, portal transfers and channel changes all share it.
## The gap is timed on the wall clock ([method Time.get_ticks_msec]), not GameClock: GameClock is frame-sampled real
## time anyway (no pause; it re-syncs to real time after a stall), reads 0 before its first frame, is plain
## get_ticks_msec under physics interpolation, and needs a node in the tree, which this RefCounted has no reach to.
## Tests swap the time source through [member clock].
class_name ExclusiveGate
extends RefCounted

const DEFAULT_GAP_MS: int = 500

## The gates' time source in ms, shared by every gate (tests swap in a fake clock and put
## [method Time.get_ticks_msec] back afterwards).
static var clock: Callable = Time.get_ticks_msec

var pending: bool = false
## When the last request went out or the last answer came.
var _last_ms: int = -DEFAULT_GAP_MS


## Whether a request may go out now: nothing pending, [param gap_ms] since the last request or answer, and
## [param alive].
func can_send(alive: bool, gap_ms: int = DEFAULT_GAP_MS) -> bool:
	return not pending and int(clock.call()) - _last_ms >= gap_ms and alive


## Sends a request through the gate: true (and pending) when [method can_send] allows it.
func begin(alive: bool, gap_ms: int = DEFAULT_GAP_MS) -> bool:
	if not can_send(alive, gap_ms):
		return false
	pending = true
	_last_ms = int(clock.call())
	return true


## The server answered, or the map changed: requests are allowed again, timed from now.
func clear() -> void:
	pending = false
	_last_ms = int(clock.call())
