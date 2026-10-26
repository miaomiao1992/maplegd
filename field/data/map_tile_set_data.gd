@tool
## A tile set converted from "Map/Tile/<name>.img".
class_name MapTileSetData
extends Resource

## Tile sprites by variant name ("bsc", "enH0", ...), each an [Array] of [SpriteData] indexed by number.
@export var variants: Dictionary = { }


## Returns the sprite [param number] of [param variant], or null when it does not exist.
func get_sprite(variant: String, number: int) -> SpriteData:
	var sprites: Array = variants.get(variant, [])
	if number < 0 or number >= sprites.size():
		return null
	return sprites[number] as SpriteData
