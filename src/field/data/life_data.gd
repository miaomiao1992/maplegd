@tool
## A mob or NPC spawn point converted from a map's "life/<id>" node.
class_name LifeData
extends Resource

enum Type {
	MOB,
	NPC,
}

## Index of the spawn within its map.
@export var id: int
@export var type: Type
## Mob or NPC template id (WZ "id").
@export var template_id: int
@export var x: int
## Spawn height above the foothold (WZ "y").
@export var y: int
## Foothold height used for respawning (WZ "cy").
@export var cy: int
## Foothold the spawn stands on (WZ "fh").
@export var foothold_id: int
## True when the spawn faces right (WZ "f").
@export var flipped: bool
## Left bound of an NPC's roaming range (WZ "rx0").
@export var range_left: int
## Right bound of an NPC's roaming range (WZ "rx1").
@export var range_right: int
## Respawn delay in seconds (WZ "mobTime").
@export var respawn_time: int
## True when the spawn is hidden (WZ "hide").
@export var hidden: bool
