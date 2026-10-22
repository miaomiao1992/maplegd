## The field camera: shows the screen center a [FieldView] computes for the player every frame.
class_name FieldCamera
extends Camera2D

var field: Field
var view: FieldView


# Set before entering the tree, where Godot would otherwise switch the mode itself and warn.
func _init() -> void:
	process_priority = 100
	process_physics_priority = 100
	if GameClock.physics_interpolated:
		process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS


## Follows [param target_field]'s player, starting centered on it.
func setup(target_field: Field) -> void:
	field = target_field
	view = FieldView.new(field.data.info, field.space)
	offset = Vector2(0, -FieldView.get_y_shift())
	_follow()
	reset_physics_interpolation()


## Recomputes the range the view may take, after the world view's size changed.
func refresh_view() -> void:
	if view != null:
		view.view_rect = FieldView.compute_view_rect(field.data.info, field.space)
		offset = Vector2(0, -FieldView.get_y_shift())


func _process(_delta: float) -> void:
	if not GameClock.physics_interpolated:
		_follow()


func _physics_process(_delta: float) -> void:
	if GameClock.physics_interpolated:
		_follow()


func _follow() -> void:
	if field != null and field.player != null:
		position = Vector2(view.update(Vector2i(field.player.position), GameClock.get_time_ms()))
