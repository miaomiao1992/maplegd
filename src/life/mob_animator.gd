## A mob's frame clock ([Mob]; CMob 0x666205): the animation shown, its frame, and how long that frame has left,
## stepped once per logic tick. It only counts: the mob decides what an ended animation leads to (the move loop, the
## end of an action, the end of its death) and draws the frames.
class_name MobAnimator
extends RefCounted

## What a [method step] did.
enum Step {
	## Nothing to show: the frame goes on (its progress moved) or no animation plays.
	HOLD,
	## The next frame starts.
	NEXT_FRAME,
	## The last frame ended; the frame stays where it was.
	ENDED,
}

## Frames advance by this much every tick (CMob 0x666205).
const FRAME_STEP_MS: int = 30

## The animation shown (null once a death ended) and its frame.
var animation: SpriteAnimationData
var frame: int = 0

var _mob: Mob
var _frame_left_ms: int = 0


func _init(mob: Mob) -> void:
	_mob = mob


## Starts [param shown] from its first frame (0x664990 / 0x6657DE).
func start(shown: SpriteAnimationData) -> void:
	animation = shown
	frame = 0
	_frame_left_ms = shown.frames[0].delay if shown != null and not shown.frames.is_empty() else 0


## Advances by one tick (0x666205): a frame lasts its delay rounded up to whole ticks; the sprite's frame progress
## follows within a frame.
func step() -> Step:
	if animation == null or animation.frames.is_empty():
		return Step.HOLD
	_frame_left_ms -= FRAME_STEP_MS
	if _frame_left_ms > 0:
		var delay: int = maxi(animation.frames[frame].delay, 1)
		_mob.sprite.set_frame_progress(1.0 - float(_frame_left_ms) / delay)
		return Step.HOLD
	var next: int = frame + 1
	if next >= animation.frames.size():
		return Step.ENDED
	frame = next
	_frame_left_ms = animation.frames[frame].delay
	return Step.NEXT_FRAME


## Goes back to the first frame of a looping animation that ended.
func loop() -> void:
	frame = 0
	_frame_left_ms = animation.frames[frame].delay


## Shows no animation any more (a death that ended).
func stop() -> void:
	animation = null
