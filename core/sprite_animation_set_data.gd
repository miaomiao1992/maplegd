@tool
## Named animations converted from one WZ node's children (e.g. "Character/Afterimage/hit.img": the hit effects
## "sword1", "sword2", "swordF", "mace1", ...).
class_name SpriteAnimationSetData
extends Resource

## Animations by child name.
@export var animations: Dictionary = { }


## Returns the animation named [param animation_name], or null.
func get_animation(animation_name: String) -> SpriteAnimationData:
	return animations.get(animation_name) as SpriteAnimationData
