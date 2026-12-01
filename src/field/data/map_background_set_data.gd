@tool
## A background set converted from "Map/Back/<name>.img".
class_name MapBackgroundSetData
extends Resource

## Static backgrounds by number ("back/<no>"), each a [SpriteData].
@export var sprites: Dictionary = { }
## Animated backgrounds by number ("ani/<no>"), each a [SpriteAnimationData].
@export var animations: Dictionary = { }


## Returns the static sprite [param number], or null when it does not exist.
func get_sprite(number: int) -> SpriteData:
	return sprites.get(number) as SpriteData


## Returns the animation [param number], or null when it does not exist.
func get_animation(number: int) -> SpriteAnimationData:
	return animations.get(number) as SpriteAnimationData
