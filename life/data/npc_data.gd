@tool
## An NPC template converted from "Npc/<id>.img".
class_name NpcData
extends Resource

@export var id: int
## The name from String/Npc.img (shown in its name tag and dialogs).
@export var npc_name: String = ""
## The role tag under the name ("func": Grocer, Storage Keeper, ...), empty for most NPCs.
@export var role: String = ""
## The template's "info" properties, keyed by WZ name.
@export var info: Dictionary = { }
## Animations by action name ("stand", "move", "say", ...).
@export var animations: Dictionary = { }
## Gestures the NPC plays now and then (its image's other animations, in image order; CNpcTemplate 0x6DCE02),
## with the lines it may say during each.
@export var actions: Array[StringName] = []
@export var action_speeches: Array = []
## How many gestures are "special" (left out of the random picks), and the "shop" gesture's index (-1 if
## none).
@export var special_action_count: int = 0
@export var shop_action: int = -1
## Lines the NPC says without a gesture ("info/speak").
@export var speeches: PackedStringArray = []
## String/Npc.img lines the client shows itself: "d0" (the quest menu's header), "d1" (every quest done).
@export var dialog_lines: Dictionary = { }
## The citizen line sets ("info/speak/condition<n>"; npcs.md 5): {"town", "grade", "lines"} each, said instead of
## the plain lines to a citizen of that town with exactly that grade.
@export var citizen_speeches: Array = []


## Returns the info property [param key], or [param default] when the template does not define it.
func get_info(key: String, default: Variant = null) -> Variant:
	return info.get(key, default)


## Returns the animation for [param action], or null when the NPC does not have it.
func get_animation(action: StringName) -> SpriteAnimationData:
	return animations.get(action) as SpriteAnimationData
