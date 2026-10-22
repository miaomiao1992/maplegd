## Where the screen center of a field is: the client's Gr2D center vector as set up by CUserLocal::Init (alpha
## 0x53E230 / v83 0x437A31).
##
## Its origin is the local user's drawn position, eased with looseLevel 100 ([LooseEasing]), then raised
## 50 px and clipped to the view rect (alpha 0x485E30 / v83 0x641EF1; CW: decomp/spec/map-rendering.md 16-19).
## Taller screens draw the center [method get_y_shift] px below the screen middle (84 at 768, 0 at v83's 600).
class_name FieldView
extends RefCounted

## How loosely the view trails the player (IWzVector2D::looseLevel); higher trails further behind.
const LOOSE_LEVEL: int = 100
## Offset from the player's feet to the screen center.
const CENTER_OFFSET := Vector2i(0, -50)
## The Y shift: (screen height − BASE_HEIGHT) / 2, at most MAX_Y_SHIFT (map-rendering.md 16).
const BASE_HEIGHT: int = 600
const MAX_Y_SHIFT: int = 84

## Range the screen center is kept in, in world pixels (inclusive).
var view_rect: Rect2i
## Easing applied to the followed position.
var easing := LooseEasing.new(LOOSE_LEVEL)
## Followed position after easing, from the last [method update].
var eased_origin: Vector2i


func _init(info: MapInfoData, space: PhysicalSpace) -> void:
	view_rect = compute_view_rect(info, space)


## Returns the screen center for the followed position [param origin] at [param time_ms].
func update(origin: Vector2i, time_ms: int) -> Vector2i:
	eased_origin = easing.update(origin, time_ms)
	return (eased_origin + CENTER_OFFSET).clamp(view_rect.position, view_rect.end)


## How far below the screen middle the center is drawn: (height − 600) / 2, at most 84.
static func get_y_shift() -> int:
	@warning_ignore("integer_division")
	return clampi((ScreenResolution.world_size.y - BASE_HEIGHT) / 2, 0, MAX_Y_SHIFT)


## Returns the range the screen center may take in a map (map-rendering.md 17): its view range ([param info];
## a missing edge reads as 0, with no fallback to the footholds) shrunk by half the world view
## ([member ScreenResolution.world_size]); an axis narrower than the screen collapses onto its midpoint; then
## both vertical ends move down by [method get_y_shift].
static func compute_view_rect(info: MapInfoData, _space: PhysicalSpace) -> Rect2i:
	var range_min := Vector2i.ZERO
	var range_max := Vector2i.ZERO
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
	var half_screen: Vector2i = ScreenResolution.world_size / 2
	var low: Vector2i = range_min + half_screen
	var high: Vector2i = range_max - half_screen
	for axis: int in 2:
		if high[axis] <= low[axis]:
			@warning_ignore("integer_division")
			low[axis] = (low[axis] + high[axis]) / 2
			high[axis] = low[axis]
	var shift := Vector2i(0, get_y_shift())
	return Rect2i(low + shift, high - low)
