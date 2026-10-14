## An NPC template converted from "Npc/<id>.img".
class_name NpcData
extends Resource

@export var id: int
## The template's "info" properties, keyed by WZ name.
@export var info: Dictionary = {}
## Animations by action name ("stand", "move", "say", ...).
@export var animations: Dictionary = {}


## Returns the info property [param key], or [param default] when the template does not define it.
func get_info(key: String, default: Variant = null) -> Variant:
	return info.get(key, default)


## Returns the animation for [param action], or null when the NPC does not have it.
func get_animation(action: StringName) -> SpriteAnimationData:
	return animations.get(action) as SpriteAnimationData
