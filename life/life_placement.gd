## A mob or NPC as a map places it (WZ "life/<n>"): its template and where it spawns. A placement mirrored in the
## map faces right; the node stops being mirrored when it spawns, and [method is_placed_facing_right] keeps the answer.
class_name LifePlacement
extends FieldObject

## The template (its "Mob/<id>.img" or "Npc/<id>.img").
@export var template_id: int
@export_group("Placement")
## Index of the placement within its map (the map's "life/<id>").
@export var spawn_id: int
## The placement's own height (WZ "y"), a little above the ground; the life spawns on the ground at the node's
## position (WZ "cy").
@export var spawn_y: int
## Foothold the life spawns on (WZ "fh").
@export var foothold_id: int
## The placement's roaming range (WZ "rx0", "rx1"): an NPC strolls inside it; mobs keep it with the map unused.
@export var range_left: int
@export var range_right: int
## Respawn delay in seconds (WZ "mobTime").
@export var respawn_time: int
## Hidden placements aren't spawned or shown (WZ "hide").
@export var spawn_hidden: bool

## Whether the placement mirrors the life (its node is mirrored until it spawns).
var _placed_facing_right: bool = false


## Whether the placement mirrors the life (its node is mirrored until it spawns).
func is_placed_facing_right() -> bool:
	return scale.x < 0.0 or _placed_facing_right


## The placement as the map's [LifeData].
func to_life_data() -> LifeData:
	var life := LifeData.new()
	life.id = spawn_id
	life.type = _get_life_type()
	life.template_id = template_id
	life.x = roundi(position.x)
	life.y = spawn_y
	life.cy = roundi(position.y)
	life.foothold_id = foothold_id
	life.flipped = is_placed_facing_right()
	life.range_left = range_left
	life.range_right = range_right
	life.respawn_time = respawn_time
	life.hidden = spawn_hidden
	return life


## The kind of life this placement holds (each kind answers its own).
func _get_life_type() -> LifeData.Type:
	return LifeData.Type.MOB
