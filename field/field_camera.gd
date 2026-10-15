## The field view: the screen centre trails the player and stays inside the map's view range.
##
## Recreates the client's camera (CUserLocal::Init, alpha 0x53E230 / v83 0x437A31), which drives Gr2D's centre
## vector: its origin is the local user's drawn position, eased with looseLevel 100 ([LooseEasing]), raised
## 50 px, then clipped to the view rect (alpha 0x485E30 / v83 0x641EF1).
class_name FieldCamera
extends Camera2D

## How loosely the view trails the player (IWzVector2D::looseLevel); higher trails further behind.
const LOOSE_LEVEL: int = 100
## Offset from the player's feet to the screen centre.
const CENTER_OFFSET := Vector2i(0, -50)
## Offsets from the movement bounds used for view-range edges a map does not define.
const DEFAULT_MARGIN_MIN := Vector2i(-20, -60)
const DEFAULT_MARGIN_MAX := Vector2i(20, 100)

var field: Field
## Range the screen centre is kept in, in world pixels (inclusive).
var view_rect: Rect2i

var _easing := LooseEasing.new(LOOSE_LEVEL)


func _ready() -> void:
	process_priority = 100
	process_physics_priority = 100
	if GameClock.physics_interpolated:
		process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS


## Follows [param target_field]'s player, starting centred on it.
func setup(target_field: Field) -> void:
	field = target_field
	view_rect = compute_view_rect(field.data.info, field.space)
	_easing.reset()
	_follow()
	reset_physics_interpolation()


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


func _process(_delta: float) -> void:
	if not GameClock.physics_interpolated:
		_follow()


func _physics_process(_delta: float) -> void:
	if GameClock.physics_interpolated:
		_follow()


func _follow() -> void:
	if field == null or field.player == null:
		return
	var center: Vector2i = _easing.update(Vector2i(field.player.position), GameClock.get_time_ms()) + CENTER_OFFSET
	center = center.clamp(view_rect.position, view_rect.end)
	position = Vector2(center)
