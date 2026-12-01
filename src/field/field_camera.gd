## The field camera: shows the screen center a [FieldView] computes for the player every frame.
class_name FieldCamera
extends Camera2D

## The shake starts at this force (px) and ends below 1 px or after its time.
const SHAKE_FORCE: float = 30.0
const SHAKE_KEEP_HEAVY: float = 0.85
const SHAKE_KEEP: float = 0.92
const SHAKE_MS_HEAVY: int = 1500
const SHAKE_MS: int = 2000
const SHAKE_STEP_MS: int = 30

var field: Field
var view: FieldView
## A free camera center (the house edit mode's right-drag), or null to follow the player.
var free_center: Variant = null
## The screen shake (field effect 1, field.md "Field effects and KPQ" 1): its force, how much of it each 30 ms keeps,
## when it starts and when it stops at the latest (game ms).
var _shake_force: float = 0.0
var _shake_keep: float = 1.0
var _shake_from_ms: int = 0
var _shake_until_ms: int = 0
var _shake_step_ms: int = 0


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
	if free_center != null:
		position = Vector2(free_center)
		return
	if field != null and field.player != null:
		var now: int = GameClock.get_time_ms()
		position = Vector2(view.update(Vector2i(field.player.position), now)) + _get_shake(now)


## Shakes the screen after [param delay_ms]: heavily (faster decay, 1.5 s) or lightly (2 s).
func tremble(heavy: bool, delay_ms: int) -> void:
	_shake_force = SHAKE_FORCE
	_shake_keep = SHAKE_KEEP_HEAVY if heavy else SHAKE_KEEP
	_shake_from_ms = GameClock.get_time_ms() + delay_ms
	_shake_step_ms = _shake_from_ms
	_shake_until_ms = _shake_from_ms + (SHAKE_MS_HEAVY if heavy else SHAKE_MS)


## The view's jump this frame: (jx, jy), each its own draw of rand % trunc(2F) − trunc(F), x first (RE 2026-10-23,
## Tremble__Update), the force F decaying every 30 ms.
func _get_shake(now: int) -> Vector2:
	if _shake_force < 1.0 or now < _shake_from_ms:
		return Vector2.ZERO
	if now >= _shake_until_ms:
		_shake_force = 0.0
		return Vector2.ZERO
	while _shake_step_ms + SHAKE_STEP_MS <= now:
		_shake_step_ms += SHAKE_STEP_MS
		_shake_force *= _shake_keep
	if _shake_force < 1.0:
		return Vector2.ZERO
	var span: int = int(2.0 * _shake_force)
	var jump_x: int = randi() % span - int(_shake_force)
	var jump_y: int = randi() % span - int(_shake_force)
	return Vector2(jump_x, jump_y)
