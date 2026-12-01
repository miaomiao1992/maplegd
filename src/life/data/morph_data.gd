@tool
## A transformation converted from "Morph/<id, 4 digits>.img" (items.md "Special consumables" 1): the art that
## replaces the character while a morph item's stat lasts, and its movement values.
class_name MorphData
extends Resource

@export var id: int
## The "info" properties: speed, jump, fs, swim, morphEffect.
@export var info: Dictionary = { }
## Animations by action ("stand", "walk", "jump", "prone", "ladder", "rope", "fly", "sit"); each frame carries
## its origin and the "head", "lt" and "rb" points.
@export var animations: Dictionary = { }


## Returns the info property [param key], or [param default] when the morph doesn't define it.
func get_info(key: String, default: Variant = null) -> Variant:
	return info.get(key, default)


## Returns the animation for [param action], or null when the morph doesn't have it.
func get_animation(action: StringName) -> SpriteAnimationData:
	return animations.get(action) as SpriteAnimationData
