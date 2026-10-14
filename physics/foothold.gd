## A foothold segment inside a [PhysicalSpace] (the client's CStaticFoothold).
##
## Objects standing on a foothold are tracked by their distance along it ([member length] units from the
## start point) instead of free x/y, so they follow slopes exactly. A foothold whose end lies left of its
## start ([member direction_x] <= 0) is a wall or ceiling and only blocks from its outer side.
class_name Foothold
extends RefCounted

var id: int
## Rendering layer (page) objects standing on it are drawn in.
var layer: int
## Collision group (z-mass); walls only block objects of the same group.
var group: int
var x1: int
var y1: int
var x2: int
var y2: int
## Foothold connected to the start point, or null.
var prev: Foothold
## Foothold connected to the end point, or null.
var next: Foothold
## Unit direction from start to end (64-bit components; the client keeps doubles).
var direction_x: float
var direction_y: float
var length: float
## Walking-speed multiplier of the surface.
var walk: float = 1.0
## Friction multiplier of the surface (below 1 for icy footholds).
var drag: float = 1.0
## Conveyor push (WZ "force"); 0 for a normal foothold.
var force: float = 0.0
## True when objects cannot drop down through this foothold.
var cant_through: bool
## True when mobs must not walk off its ends.
var forbid_fall_down: bool


func _init(data: FootholdData) -> void:
	id = data.id
	layer = data.layer
	group = data.group
	x1 = data.x1
	y1 = data.y1
	x2 = data.x2
	y2 = data.y2
	force = data.force
	cant_through = data.cant_through
	forbid_fall_down = data.forbid_fall_down
	var dx: float = x2 - x1
	var dy: float = y2 - y1
	length = sqrt(dx * dx + dy * dy)
	direction_x = dx / length
	direction_y = dy / length


## Returns true for footholds that can be stood on (start left of end).
func is_floor() -> bool:
	return direction_x > 0.0


## Returns true for vertical segments.
func is_wall() -> bool:
	return x1 == x2


## Returns the x coordinate at [param distance] along the foothold.
func x_at(distance: float) -> float:
	return direction_x * distance + x1


## Returns the y coordinate at [param distance] along the foothold.
func y_at(distance: float) -> float:
	return direction_y * distance + y1


## Returns the integer height of the foothold at [param x] (client integer interpolation); x must lie
## within [member x1]..[member x2] of a floor.
func height_at(x: int) -> int:
	@warning_ignore("integer_division")
	return y1 + (x - x1) * (y2 - y1) / (x2 - x1)


## Returns which side of the foothold line the point lies on: negative above/outside, positive
## below/inside, zero on the line.
func side_of(px: int, py: int) -> int:
	return (x2 - x1) * (py - y1) - (y2 - y1) * (px - x1)


## Returns the distance along this foothold of the point ([param px], [param py]) on it, measured along
## whichever axis the segment spans more of (client behaviour).
func distance_of(px: float, py: float) -> float:
	if absf(direction_x) <= 0.5:
		return (py - y1) / direction_y
	return (px - x1) / direction_x


## Returns the speed along the foothold of the velocity ([param vx], [param vy]).
func project(vx: float, vy: float) -> float:
	return direction_y * vy + direction_x * vx
