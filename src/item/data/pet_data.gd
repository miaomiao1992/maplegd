@tool
## A pet's template (Item/Pet/<id>.img; decomp/spec/pets.md): its actions, the commands it understands, how it
## reacts to food, its slang lines and its "doll" icons. The inventory side (name, icons, info) is its [ItemData].
class_name PetData
extends Resource

@export var id: int = 0
## The pet kind's name (String/Pet.img "name", e.g. "Brown Kitty"); a pet item can carry its own name.
@export var pet_name: String = ""
## The description of a dead pet ("descD").
@export var description_dead: String = ""
## The "info" properties ("hungry", "life", "pickupItem", "sweepForDrop", "chatBalloon", "nameTag", …).
@export var info: Dictionary = { }
## The icons of a dead pet (a doll; "iconD" / "iconRawD").
@export var icon_dead: SpriteAnimationData
@export var icon_raw_dead: SpriteAnimationData
## Action name (stand0, stand1, move, jump, hang, rest0, …) → animation; frames without a delay last 180 ms.
@export var animations: Dictionary = { }
## The "interact" commands in order: {"words" (PackedStringArray, exact and case-sensitive), "inc", "prob", "l0",
## "l1" (the pet level range), "success" / "fail" (each an Array of {"action", "lines"})}.
@export var interactions: Array[Dictionary] = []
## The "food" reactions by pet level: {"l0", "l1", "success", "fail"}.
@export var foods: Array[Dictionary] = []
## The "slang" lines said instead of a cursed /pet line: {"l0", "l1", "action", "lines"}.
@export var slangs: Array[Dictionary] = []


## The entry of [param entries] ("foods" or "slangs") whose level range holds [param level], or an empty one.
static func get_for_level(entries: Array[Dictionary], level: int) -> Dictionary:
	for entry: Dictionary in entries:
		if level >= int(entry.get("l0", 0)) and level <= int(entry.get("l1", 0)):
			return entry
	return { }


## Whether the pet carries its own item pickup (info "pickupItem"; every live pet).
func has_pickup_item() -> bool:
	return int(info.get("pickupItem", 0)) != 0
