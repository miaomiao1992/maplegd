@tool
## A foothold segment from the node's position to [member end] (relative to it); drawn in the editor only.
## Footholds chain through [member prev_id] / [member next_id]; segments whose end lies left of their start act
## as walls or ceilings.
class_name MapFoothold
extends Node2D

const EDITOR_COLOR := Color(0.2, 1.0, 0.2)
const EDITOR_WALL_COLOR := Color(1.0, 0.3, 0.3)

## Unique id of the foothold within its map.
@export var id: int
## Rendering layer (page, 0-7) the foothold belongs to.
@export_range(0, 7) var layer: int
## Collision group (z-mass); walls only block objects standing in the same group.
@export var group: int
## The segment's end, relative to its start (the node's position).
@export var end: Vector2i:
	set(value):
		end = value
		queue_redraw()
## Id of the foothold connected to the start point, or 0 for none.
@export var prev_id: int
## Id of the foothold connected to the end point, or 0 for none.
@export var next_id: int
## Conveyor force along the segment (WZ "force").
@export var force: int
## Objects can't drop down through this foothold (WZ "cantThrough").
@export var cant_through: bool
## Mobs never walk off the ends of this foothold (WZ "forbidFallDown").
@export var forbid_fall_down: bool


func _draw() -> void:
	if Engine.is_editor_hint():
		draw_line(Vector2.ZERO, Vector2(end), EDITOR_WALL_COLOR if end.x <= 0 else EDITOR_COLOR, 1.0)


## The foothold as [FootholdData].
func to_data() -> FootholdData:
	var data := FootholdData.new()
	data.id = id
	data.layer = layer
	data.group = group
	data.x1 = roundi(position.x)
	data.y1 = roundi(position.y)
	data.x2 = data.x1 + end.x
	data.y2 = data.y1 + end.y
	data.prev_id = prev_id
	data.next_id = next_id
	data.force = force
	data.cant_through = cant_through
	data.forbid_fall_down = forbid_fall_down
	return data
