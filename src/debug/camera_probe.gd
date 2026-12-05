## Walks the player right, then stops, logging the player and camera positions to check the camera's easing.
##
## Run with: godot --headless --path <project> --script res://debug/camera_probe.gd
extends SceneTree

const WALK_MS: int = 4000
const STOP_MS: int = 4000
const LOG_EVERY_MS: int = 250

var _field: Node2D
var _start_ms: int = -1
var _next_log_ms: int = 0


func _initialize() -> void:
	_field = load("res://debug/movement_test.tscn").instantiate()
	root.add_child(_field)


func _process(_delta: float) -> bool:
	var now: int = Time.get_ticks_msec()
	if _start_ms < 0:
		_start_ms = now
		var camera: Camera2D = _field.get(&"camera")
		print("view rect: ", camera.get(&"view").view_rect)
	var elapsed: int = now - _start_ms
	if elapsed < WALK_MS:
		Input.action_press(&"move_right")
	else:
		Input.action_release(&"move_right")
	if elapsed >= _next_log_ms:
		_next_log_ms += LOG_EVERY_MS
		var player: Node2D = _field.get(&"player")
		var camera: Camera2D = _field.get(&"camera")
		print(
			"%5d ms  player %s  camera %s  gap %s"
			% [elapsed, player.position, camera.position, camera.position - player.position]
		)
	return elapsed >= WALK_MS + STOP_MS
