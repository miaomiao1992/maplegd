## A weapon afterimage ("Character/Afterimage/<name>.img"), per mastery set: the area each attack action
## reaches and its trail animations, relative to the character facing left.
class_name AfterimageData
extends Resource

## Ranges by set ([int]), each a [Dictionary] of action name ([StringName]) → [Rect2i] (WZ lt/rb).
@export var ranges: Dictionary = { }
## Trails by set, each a [Dictionary] of action name → [Dictionary] of the body frame index the trail starts
## on ([int]) → [SpriteAnimationData].
@export var trails: Dictionary = { }


## Returns the range of [param action] in [param bucket], or an empty rect when it has none.
func get_range(bucket: int, action: StringName) -> Rect2i:
	return (ranges.get(bucket, { }) as Dictionary).get(action, Rect2i())


## Returns the trail of [param action] in [param bucket] that starts on body frame [param frame], or null.
func get_trail(bucket: int, action: StringName, frame: int) -> SpriteAnimationData:
	return ((trails.get(bucket, { }) as Dictionary).get(action, { }) as Dictionary).get(frame) as SpriteAnimationData
