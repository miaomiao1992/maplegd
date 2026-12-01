@tool
## A ladder or rope hanging down [member length] pixels from its top end (the node's position); drawn in the
## editor only.
class_name MapLadderRope
extends Node2D

const EDITOR_COLOR := Color(0.9, 0.7, 0.2)

## Unique id of the ladder or rope within its map.
@export var id: int
## A ladder rather than a rope (WZ "l").
@export var is_ladder: bool
## A foothold sits at the top, so climbing past the top steps off onto it (WZ "uf").
@export var has_upper_foothold: bool
## Distance from the top end down to the bottom end.
@export var length: int:
	set(value):
		length = value
		queue_redraw()
## Rendering layer (page, 0-7) objects are drawn in while climbing it.
@export_range(0, 7) var layer: int


func _draw() -> void:
	if Engine.is_editor_hint():
		draw_line(Vector2.ZERO, Vector2(0.0, length), EDITOR_COLOR, 3.0 if is_ladder else 1.0)


## The ladder or rope as [LadderRopeData].
func to_data() -> LadderRopeData:
	var data := LadderRopeData.new()
	data.id = id
	data.is_ladder = is_ladder
	data.has_upper_foothold = has_upper_foothold
	data.x = roundi(position.x)
	data.y1 = roundi(position.y)
	data.y2 = data.y1 + length
	data.layer = layer
	return data
