## A recorded stretch of movement (v83 CMovePath): what a controller did as a list of elements, each holding
## the state it ended in and how long it lasted. A controller records one while it simulates; a playback copy
## replays the elements smoothly, 30 ms per tick, a chunk behind.
class_name MovePath
extends RefCounted

## Element kinds: plain movement, movement with a fall-start foothold set, and a snap that playback jumps to.
const KIND_NORMAL: int = 0
const KIND_JUMP: int = 1
const KIND_IMPACT: int = 2
const KIND_SNAP: int = 3
const KIND_STAT_CHANGE: int = 10
const KIND_FALL_START: int = 15
## Recorded time after which the path is sent (500 ms for paths created with [member short_flush]).
const FLUSH_MS: int = 1000
const SHORT_FLUSH_MS: int = 500
## Playback advances by this much every tick.
const PLAYBACK_STEP_MS: int = 30
## Playback speeds are the per-tick position change scaled to px/s.
const SPEED_SCALE: float = 1000.0 / PLAYBACK_STEP_MS


## One element: the state movement ended in after [member duration] ms.
class Element:
	var kind: int = KIND_NORMAL
	var x: int = 0
	var y: int = 0
	var vx: int = 0
	var vy: int = 0
	var action: int = 0
	## Foothold id, or minus the ladder/rope id while climbing, 0 in the air.
	var foothold: int = 0
	var fall_start: int = 0
	var duration: int = 0


	## The element as plain values, for a move message.
	func to_array() -> Array:
		return [kind, x, y, vx, vy, action, foothold, fall_start, duration]


	## An element from [method to_array]'s values.
	static func from_array(values: Array) -> Element:
		var element := Element.new()
		element.kind = int(values[0])
		element.x = int(values[1])
		element.y = int(values[2])
		element.vx = int(values[3])
		element.vy = int(values[4])
		element.action = int(values[5])
		element.foothold = int(values[6])
		element.fall_start = int(values[7])
		element.duration = int(values[8])
		return element


	func duplicate() -> Element:
		var copy := Element.new()
		copy.kind = kind
		copy.x = x
		copy.y = y
		copy.vx = vx
		copy.vy = vy
		copy.action = action
		copy.foothold = foothold
		copy.fall_start = fall_start
		copy.duration = duration
		return copy


var elements: Array[Element] = []
## Flush after [constant SHORT_FLUSH_MS] instead of [constant FLUSH_MS].
var short_flush: bool = false
## Recorded time since the path was started (recording side).
var time_ms: int = 0
## Playback: where the current element starts from, time into it and time left in the whole path.
var start_x: int = 0
var start_y: int = 0
var start_vx: int = 0
var start_vy: int = 0
var elapsed_ms: int = 0
var left_ms: int = 0


## Starts recording from a state (CMovePath 0x68AAB2).
func begin(x: int, y: int, vx: int, vy: int) -> void:
	start_x = x
	start_y = y
	start_vx = vx
	start_vy = vy
	time_ms = 0
	elapsed_ms = 0
	left_ms = 0
	elements.clear()


## Records [param elapsed] ms that ended in the given state (0x68AB85): extends the last element while
## nothing but the position changed, otherwise starts a new one.
func record(
	kind: int,
	foothold: int,
	fall_start: int,
	x: int,
	y: int,
	vx: int,
	vy: int,
	action: int,
	elapsed: int,
) -> void:
	time_ms += elapsed
	var current: Element = elements.back() if not elements.is_empty() else null
	if kind == KIND_NORMAL or kind == KIND_FALL_START or kind == 17:
		var same: bool = (
			current != null and current.kind == kind and current.foothold == foothold
			and current.fall_start == fall_start and current.action == action
			and signi(current.vx) == signi(vx) and signi(current.vy) == signi(vy)
		)
		if not same and not (current != null and current.duration == 0 and current.kind == KIND_NORMAL):
			current = Element.new()
			elements.append(current)
		current.duration += elapsed
	elif current == null or current.duration != 0 or current.kind != KIND_NORMAL:
		current = Element.new()
		elements.append(current)
	current.kind = kind
	current.fall_start = fall_start
	current.x = x
	current.y = y
	current.vx = vx
	current.vy = vy
	current.foothold = foothold
	current.action = action


## Appends an element that took no time yet (0x68ACFD), e.g. after changing footholds.
func add(kind: int, foothold: int, fall_start: int, x: int, y: int, vx: int, vy: int, action: int) -> void:
	var element := Element.new()
	element.kind = kind
	element.x = x
	element.y = y
	element.vx = vx
	element.vy = vy
	element.foothold = foothold
	element.fall_start = fall_start
	element.action = action
	elements.append(element)


## Returns true once enough movement was recorded to send it (0x68A828): unless [param always], some of it
## must have been on a foothold.
func is_ready_to_send(always: bool) -> bool:
	if elements.is_empty():
		return false
	if time_ms < (SHORT_FLUSH_MS if short_flush else FLUSH_MS):
		return false
	return short_flush or always or _last_grounded() >= 0


## Hands the recorded elements to [param playback] (0x68A88D). Unless [param send_all], what comes after the last
## element on a foothold (a jump or fall still in progress) stays here, with its time, for the next send.
func send_to(playback: MovePath, send_all: bool) -> void:
	var count: int = elements.size()
	time_ms = 0
	if not short_flush and not send_all:
		var grounded: int = _last_grounded()
		if grounded >= 0:
			count = grounded + 1
			for index: int in range(count, elements.size()):
				time_ms += elements[index].duration
	for index: int in count:
		var copy: Element = elements[index].duplicate()
		playback.elements.append(copy)
		playback.left_ms += copy.duration
	elements = elements.slice(count)


## Index of the last element on a foothold, or -1.
func _last_grounded() -> int:
	for index: int in range(elements.size() - 1, -1, -1):
		if elements[index].foothold > 0:
			return index
	return -1


## Prepares a playback path for an action starting now (0x68B16F) and returns the state the action starts
## from. A drawn copy still in the air ([param keep_airborne]) keeps falling: the elements up to the one before
## its landing stay, and a zero-length copy of the landing element replaces that last airborne one and the rest
## (their time comes off the time left). Otherwise the path is cut and the action starts from the drawn
## state, truncated.
func rebase(x: float, y: float, vx: float, vy: float, action: int, foothold: int, keep_airborne: bool) -> Element:
	if not elements.is_empty() and keep_airborne and elements[0].foothold <= 0:
		for index: int in elements.size():
			if elements[index].foothold <= 0:
				continue
			var landing: Element = elements[index].duplicate()
			landing.kind = KIND_NORMAL
			landing.duration = 0
			for dropped: int in range(index - 1, elements.size()):
				left_ms -= elements[dropped].duration
			elements.resize(index - 1)
			elements.append(landing)
			return landing.duplicate()
	var start := Element.new()
	start.x = int(x)
	start.y = int(y)
	start.vx = int(vx)
	start.vy = int(vy)
	start.action = action
	start.foothold = foothold
	if not elements.is_empty():
		begin(start.x, start.y, start.vx, start.vy)
	return start


## Returns how much of the queued movement is still to be played, in ms.
func get_time_left() -> int:
	return left_ms - elapsed_ms


## Queues relayed elements (from [method Element.to_array]) for playback.
func queue(relayed: Array) -> void:
	for values: Array in relayed:
		var element: Element = Element.from_array(values)
		elements.append(element)
		left_ms += element.duration


## Returns true while elements are queued for playback.
func is_playing() -> bool:
	return not elements.is_empty()


## Advances playback by one tick (0x68ADCC) and writes the resulting state into [param state] (keys "x", "y",
## "vx", "vy" (the current values going in), "foothold", "action", "kinds" (bit per element kind passed)).
## Returns false when there was nothing to play.
func advance(state: Dictionary) -> bool:
	if elements.is_empty():
		return false
	elapsed_ms += PLAYBACK_STEP_MS
	while not elements.is_empty():
		var head: Element = elements[0]
		if head.kind != KIND_STAT_CHANGE:
			state["kinds"] = int(state.get("kinds", 0)) | (1 << head.kind)
			if elapsed_ms < head.duration:
				break
			elapsed_ms -= head.duration
			start_x = head.x
			start_y = head.y
			start_vx = head.vx
			start_vy = head.vy
			state["x"] = float(head.x)
			state["y"] = float(head.y)
			state["vx"] = float(head.vx)
			state["vy"] = float(head.vy)
			state["foothold"] = head.foothold
			state["action"] = head.action
		elements.pop_front()
	if not elements.is_empty():
		left_ms -= PLAYBACK_STEP_MS
		if left_ms > 0:
			var head: Element = elements[0]
			if head.kind == KIND_SNAP:
				state["x"] = float(head.x)
				state["y"] = float(head.y)
				state["vx"] = float(head.vx)
				state["vy"] = float(head.vy)
			else:
				var blended_x: float = _blend(head, head.x, head.vx, start_x, start_vx)
				var blended_y: float = _blend(head, head.y, head.vy, start_y, start_vy)
				state["vx"] = (blended_x - float(state["x"])) * SPEED_SCALE
				state["vy"] = (blended_y - float(state["y"])) * SPEED_SCALE
				state["x"] = blended_x
				state["y"] = blended_y
			state["foothold"] = head.foothold
			state["action"] = head.action
			return true
	elements.clear()
	elapsed_ms = 0
	left_ms = 0
	return true


## Cubic Hermite blend of one axis from the start state to [param head]'s end state (0x68B108); kept in
## doubles like the client.
func _blend(head: Element, end: int, end_speed: int, start: int, start_speed: int) -> float:
	var t: float = float(elapsed_ms)
	var s: float = t / float(head.duration)
	var cube: float = s * s * s + s * s * s
	var square: float = s * s * 3.0
	var from_weight: float = cube - square + 1.0
	var to_weight: float = square - cube
	var from_speed_weight: float = (s * s - (s + s) + 1.0) * MovementController.to_seconds(t)
	var to_speed_weight: float = (s * s - s) * MovementController.to_seconds(t)
	return end * to_weight + end_speed * to_speed_weight + start * from_weight + start_speed * from_speed_weight
