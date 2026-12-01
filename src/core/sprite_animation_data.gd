@tool
## An ordered sequence of sprites converted from a WZ animation node (numbered canvas children).
class_name SpriteAnimationData
extends Resource

## The frames, in playback order.
@export var frames: Array[SpriteData] = []
## Non-frame properties of the animation node (e.g. "zigzag", "repeat"), keyed by their WZ name.
@export var properties: Dictionary = { }


## Returns the animation property [param key], or [param default] when the node does not define it.
func get_property(key: String, default: Variant = null) -> Variant:
	return properties.get(key, default)


## Returns the summed delay of every frame, in milliseconds.
func get_duration() -> int:
	var total: int = 0
	for frame: SpriteData in frames:
		total += frame.delay
	return total
