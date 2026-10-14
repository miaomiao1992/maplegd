## Keeps the view centred on the player inside the map's view range.
##
## Placeholder behaviour: the client's own camera easing and view-range rules still have to be
## reverse-engineered; without a map view range the movement bounds are used.
class_name FieldCamera
extends Camera2D

var field: Field


func _ready() -> void:
	process_priority = 100
	process_physics_priority = 100
	if GameClock.physics_interpolated:
		process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS


## Follows [param target_field]'s player within the map's view range.
func setup(target_field: Field) -> void:
	field = target_field
	var info: MapInfoData = field.data.info
	if info != null and info.has_view_range:
		limit_left = info.view_range_left
		limit_right = info.view_range_right
		limit_top = info.view_range_top
		limit_bottom = info.view_range_bottom
	else:
		limit_left = field.space.left
		limit_right = field.space.right
		limit_top = field.space.top
		limit_bottom = field.space.bottom
	_follow()
	reset_physics_interpolation()


func _process(_delta: float) -> void:
	if not GameClock.physics_interpolated:
		_follow()


func _physics_process(_delta: float) -> void:
	if GameClock.physics_interpolated:
		_follow()


func _follow() -> void:
	if field != null and field.player != null:
		position = field.player.position
