@tool
## An object set converted from "Map/Obj/<name>.img".
class_name MapObjectSetData
extends Resource

## Animations by "l0/l1/l2" path, each a [SpriteAnimationData].
@export var animations: Dictionary = { }


## Returns the animation at [param path] ("l0/l1/l2"), or null when it does not exist.
func get_animation(path: String) -> SpriteAnimationData:
	return animations.get(path) as SpriteAnimationData
