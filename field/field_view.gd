## Where the screen centre of a field is: the client's Gr2D centre vector as set up by CUserLocal::Init (alpha
## 0x53E230 / v83 0x437A31).
##
## Its origin is the local user's drawn position, eased with looseLevel 100 ([LooseEasing]), then raised
## 50 px and clipped to the view rect (alpha 0x485E30 / v83 0x641EF1).
class_name FieldView
extends RefCounted

## How loosely the view trails the player (IWzVector2D::looseLevel); higher trails further behind.
const LOOSE_LEVEL: int = 100
## Offset from the player's feet to the screen centre.
const CENTER_OFFSET := Vector2i(0, -50)
## Offsets from the movement bounds used for view-range edges a map does not define.
const DEFAULT_MARGIN_MIN := Vector2i(-20, -60)
const DEFAULT_MARGIN_MAX := Vector2i(20, 100)

## Range the screen centre is kept in, in world pixels (inclusive).
var view_rect: Rect2i
## Easing applied to the followed position.
var easing := LooseEasing.new(LOOSE_LEVEL)
## Followed position after easing, from the last [method update].
var eased_origin: Vector2i


func _init(info: MapInfoData, space: PhysicalSpace) -> void:
	view_rect = compute_view_rect(info, space)


## Returns the screen centre for the followed position [param origin] at [param time_ms].
func update(origin: Vector2i, time_ms: int) -> Vector2i:
	eased_origin = easing.update(origin, time_ms)
	return (eased_origin + CENTER_OFFSET).clamp(view_rect.position, view_rect.end)


## Returns the range the screen centre may take in a map: its view range ([param info]) shrunk by half the
## screen. Edges the map does not define come from the movement bounds of [param space], widened by
## [constant DEFAULT_MARGIN_MIN] / [constant DEFAULT_MARGIN_MAX]. An axis narrower than the screen
## collapses onto its midpoint.
static func compute_view_rect(info: MapInfoData, space: PhysicalSpace) -> Rect2i:
	var range_min := Vector2i(space.left, space.top) + DEFAULT_MARGIN_MIN
	var range_max := Vector2i(space.right, space.bottom) + DEFAULT_MARGIN_MAX
	if info != null:
		var edges: int = info.view_range_edges
		if edges & MapInfoData.ViewRangeEdge.LEFT:
			range_min.x = info.view_range_left
		if edges & MapInfoData.ViewRangeEdge.TOP:
			range_min.y = info.view_range_top
		if edges & MapInfoData.ViewRangeEdge.RIGHT:
			range_max.x = info.view_range_right
		if edges & MapInfoData.ViewRangeEdge.BOTTOM:
			range_max.y = info.view_range_bottom
	@warning_ignore("integer_division")
	var half_screen := Vector2i(
			int(ProjectSettings.get_setting("display/window/size/viewport_width")),
			int(ProjectSettings.get_setting("display/window/size/viewport_height"))) / 2
	var low: Vector2i = range_min + half_screen
	var high: Vector2i = range_max - half_screen
	for axis: int in 2:
		if high[axis] <= low[axis]:
			@warning_ignore("integer_division")
			low[axis] = (low[axis] + high[axis]) / 2
			high[axis] = low[axis]
	return Rect2i(low, high - low)
