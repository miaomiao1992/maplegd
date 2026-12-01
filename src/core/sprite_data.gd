@tool
## A single sprite converted from a WZ canvas: its texture plus the placement metadata stored with it.
class_name SpriteData
extends Resource

## Frame duration used by the client when a canvas has no "delay" property.
const DEFAULT_DELAY_MS: int = 100

## The sprite's pixels.
@export var texture: Texture2D
## Anchor point inside the texture (WZ "origin"); the sprite is drawn so that this pixel lands on its position.
@export var origin: Vector2i
## Draw order hint within its layer (WZ "z").
@export var z: int
## Display time in milliseconds when the sprite is an animation frame (WZ "delay").
@export var delay: int = DEFAULT_DELAY_MS
## Every other canvas property (e.g. "a0"/"a1" alpha fades, "lt"/"rb" bounds), keyed by its WZ name.
@export var properties: Dictionary = { }


## Returns the canvas property [param key], or [param default] when the canvas does not define it.
func get_property(key: String, default: Variant = null) -> Variant:
	return properties.get(key, default)
