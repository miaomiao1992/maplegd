## The face's expression, animated apart from the body like the v83 client's face layer (CAvatar: 0x451CF6 sets
## an expression, 0x453696 rebuilds the layer, the update in 0x453AD1 ends expressions and blinks; OrionAlpha
## works the same way).
##
## Expressions are numbered like the client's table (0xBEC284). Expression 0 is the resting face: the "blink"
## frames, held on the first (open-eyed) one. Every 2-5 s the blink plays one to three times in a row. Other
## expressions loop until they run out, then the face returns to rest.
class_name FaceExpression
extends RefCounted

## Face actions by expression number: CW's 39 slots (avatar.md 23), 23-37 repeating 8-22's names.
const NAMES: Array[StringName] = [
	&"blink",
	&"hit",
	&"smile",
	&"troubled",
	&"cry",
	&"angry",
	&"bewildered",
	&"stunned",
	&"vomit",
	&"oops",
	&"cheers",
	&"chu",
	&"wink",
	&"pain",
	&"glitter",
	&"blaze",
	&"shine",
	&"love",
	&"despair",
	&"hum",
	&"bowing",
	&"hot",
	&"dam",
	&"vomit",
	&"oops",
	&"cheers",
	&"chu",
	&"wink",
	&"pain",
	&"glitter",
	&"blaze",
	&"shine",
	&"love",
	&"despair",
	&"hum",
	&"bowing",
	&"hot",
	&"dam",
	&"qBlue",
]
## How long a one-pass expression lasts.
const ONE_PASS_MS: int = 5000
const REST: int = 0
const HIT: int = 1
const VOMIT: int = 8
## Face shown when a face has none of an expression's frames.
const FALLBACK_NAME: StringName = &"default"
## The next blink comes this long after the last one, plus up to [constant BLINK_DELAY_RANGE_MS] at random
## (0x453AA2).
const BLINK_DELAY_MS: int = 2000
const BLINK_DELAY_RANGE_MS: int = 3000
## A blink plays one to this many times in a row (the C runtime's rand() % 3 + 1).
const MAX_BLINKS: int = 3

## The current expression and its shown frame.
var expression: int = REST
var frame_index: int = 0

var _time_ms: int = 0
## When the current expression (not the resting face) ends.
var _end_ms: int = 0
## When the next blink starts, whether one is playing and how many plays of it are left.
var _next_blink_ms: int = 0
var _blinking: bool = false
var _plays_left: int = 0
var _frame_left_ms: int = 0


func _init() -> void:
	_schedule_blink()


## Returns the face action to show.
func get_action_name() -> StringName:
	return NAMES[expression]


## Shows [param new_expression] for [param duration_ms] (the length of its frames when negative), looping its
## frames; [constant REST] goes back to the resting face and schedules the next blink. [param face] supplies
## the frames.
func set_expression(new_expression: int, duration_ms: int, face: AvatarPartData) -> void:
	if new_expression < 0 or new_expression >= NAMES.size():
		return
	expression = new_expression
	frame_index = 0
	_blinking = false
	_plays_left = 0
	var frames: Array = _frames(face)
	_frame_left_ms = (frames[0] as AvatarFrameData).delay if not frames.is_empty() else 0
	if expression == REST:
		_schedule_blink()
		return
	# One pass (a negative duration: the emote keys, chat words) is the sum of the frames' delays, but CW's face
	# expressions carry no delays at all: live, they last 5 s (the user, 2026-10-27).
	if duration_ms < 0:
		duration_ms = ONE_PASS_MS
	_end_ms = _time_ms + duration_ms


## Advances by [param milliseconds]: plays the frames, ends the expression when it runs out and starts
## blinks. Returns true when the shown frame changed.
func advance(milliseconds: int, face: AvatarPartData) -> bool:
	_time_ms += milliseconds
	var shown: int = frame_index
	var shown_expression: int = expression
	_play_frames(milliseconds, _frames(face))
	if expression != REST:
		if _time_ms - _end_ms > 0:
			set_expression(REST, -1, face)
	elif _blinking:
		if _plays_left == 0:
			_blinking = false
			_schedule_blink()
	elif _time_ms - _next_blink_ms > 0:
		# The client queues the blink animation once per play.
		_plays_left = randi() % MAX_BLINKS + 1
		_blinking = true
		frame_index = 0
		var frames: Array = _frames(face)
		_frame_left_ms = (frames[0] as AvatarFrameData).delay if not frames.is_empty() else 0
	return frame_index != shown or expression != shown_expression


## Steps the frames: other expressions loop, a blink plays through its frames for each play left and stops on
## the first one; the resting face otherwise holds still.
func _play_frames(milliseconds: int, frames: Array) -> void:
	if frames.size() < 2 or (expression == REST and _plays_left == 0):
		return
	_frame_left_ms -= milliseconds
	while _frame_left_ms <= 0:
		var next: int = frame_index + 1
		if next >= frames.size():
			next = 0
			if expression == REST:
				_plays_left -= 1
				if _plays_left == 0:
					frame_index = 0
					return
		frame_index = next
		_frame_left_ms += maxi((frames[frame_index] as AvatarFrameData).delay, 1)


func _frames(face: AvatarPartData) -> Array:
	if face == null:
		return []
	var frames: Array = face.get_frames(get_action_name())
	return frames if not frames.is_empty() else face.get_frames(FALLBACK_NAME)


func _schedule_blink() -> void:
	_next_blink_ms = _time_ms + BLINK_DELAY_MS + randi() % BLINK_DELAY_RANGE_MS
