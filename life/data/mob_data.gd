## A mob template converted from "Mob/<id>.img".
class_name MobData
extends Resource

@export var id: int
## The template's "info" properties (e.g. "speed", "flySpeed", "level"), keyed by WZ name.
@export var info: Dictionary = {}
## Animations by action name ("stand", "move", "jump", "fly", "hit1", "die1", ...).
@export var animations: Dictionary = {}


## Returns the info property [param key], or [param default] when the template does not define it.
func get_info(key: String, default: Variant = null) -> Variant:
	return info.get(key, default)


## Returns the animation for [param action], or null when the mob does not have it.
func get_animation(action: StringName) -> SpriteAnimationData:
	return animations.get(action) as SpriteAnimationData
