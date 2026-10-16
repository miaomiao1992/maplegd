## A weapon afterimage ("Character/Afterimage/<name>.img"): the area each attack action reaches, by level
## bucket, relative to the character facing left.
class_name AfterimageData
extends Resource

## Ranges by bucket ([int]), each a [Dictionary] of action name ([StringName]) → [Rect2i] (WZ lt/rb).
@export var ranges: Dictionary = {}


## Returns the range of [param action] in [param bucket], or an empty rect when it has none.
func get_range(bucket: int, action: StringName) -> Rect2i:
	return (ranges.get(bucket, {}) as Dictionary).get(action, Rect2i())
