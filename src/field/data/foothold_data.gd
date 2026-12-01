@tool
## A foothold segment converted from a map's "foothold/<layer>/<group>/<id>" node.
##
## Footholds form chains (via [member prev_id]/[member next_id]) that objects walk along.
## Segments whose end lies left of their start act as walls or ceilings.
class_name FootholdData
extends Resource

## Unique id of the foothold within its map.
@export var id: int
## Rendering layer (page, 0-7) the foothold belongs to.
@export var layer: int
## Collision group (z-mass); walls only block objects standing in the same group.
@export var group: int
@export var x1: int
@export var y1: int
@export var x2: int
@export var y2: int
## Id of the foothold connected to the start point, or 0 for none.
@export var prev_id: int
## Id of the foothold connected to the end point, or 0 for none.
@export var next_id: int
## Conveyor force along the segment (WZ "force"), 0 when absent.
@export var force: int
## When set, objects cannot drop down through this foothold (WZ "cantThrough").
@export var cant_through: bool
## When set, the character can't down-jump from this foothold (WZ "forbidFallDown").
@export var forbid_fall_down: bool
