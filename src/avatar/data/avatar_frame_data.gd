## One frame of an avatar action: the sprites a single item/body part contributes to it.
class_name AvatarFrameData
extends Resource

## Display time in milliseconds (WZ "delay").
@export var delay: int = SpriteData.DEFAULT_DELAY_MS
## The part sprites of this frame.
@export var sprites: Array[AvatarSpriteData] = []
## Every other frame property (e.g. "face", "move", "rotate", "action"/"frame" redirects), keyed by WZ name.
@export var properties: Dictionary = { }


## Returns the frame property [param key], or [param default] when the frame does not define it.
func get_property(key: String, default: Variant = null) -> Variant:
	return properties.get(key, default)
