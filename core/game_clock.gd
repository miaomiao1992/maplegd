## Drives game logic in fixed ticks and provides the render blend between ticks (autoload "GameClock").
##
## Mirrors the client's main loop: CWvsApp::CallUpdate runs every pending 30 ms update before a frame is
## drawn, and CVecCtrl::GetSnapshot draws moving objects blended from the previous tick to the current one
## using [code](next update time - now) / 30[/code], so rendering lags one tick behind logic.
##
## The tick source follows the project setting [code]physics/common/physics_interpolation[/code]:
## [br]- Off (default): an own accumulator runs exactly one tick per elapsed 30 ms, like the client, and
## [FieldObject]s draw themselves at the blended snapshot.
## [br]- On: one tick per Godot physics frame, and Godot's physics interpolation does the blending. Godot
## only supports whole tick rates, so 33 ticks/s (30.3 ms) stands in for the client's 33.33.
##
## With vsync, frames are shown at fixed refresh intervals, but the moment Godot starts each frame jitters by
## up to a millisecond or so; positions sampled at those moments make the whole-pixel steps of moving objects
## uneven (a slight stutter). So the frame clock then advances by exactly one refresh interval per frame,
## pulled slowly towards real time and re-synced when it is more than two intervals off (a dropped frame). The v83
## client renders uncapped without vsync and samples real time instead.
##
## Scripts that may be compiled before the autoloads exist (script-mode tools, editor tools) reach it through
## [method of] instead of naming the autoload.
class_name GameClockNode
extends Node

## Emitted once per logic tick, before anything is drawn for the frame.
signal ticked

## Length of one logic tick in milliseconds (the client's update interval).
const TICK_MS: int = 30
## Upper bound on catch-up ticks per frame, so a long stall cannot freeze the game.
const MAX_CATCH_UP_TICKS: int = 200
## With vsync, the frame clock takes this share of its distance to real time each frame, and jumps to real time
## when it is more than [constant RESYNC_INTERVALS] refresh intervals off.
const DRIFT_CORRECTION: float = 0.05
const RESYNC_INTERVALS: float = 2.0

## Number of ticks run since the clock started.
var tick_count: int = 0
## True when ticks come from Godot's physics frames and Godot interpolates the drawing.
var physics_interpolated: bool = false

var _next_update_ms: float = 0.0
var _now_ms: float = 0.0
var _started: bool = false
## Length of one display refresh while vsync paces the frames (0 when it doesn't).
var _refresh_ms: float = 0.0


func _ready() -> void:
	process_priority = -1000
	process_physics_priority = -1000
	physics_interpolated = get_tree().physics_interpolation
	var refresh_rate: float = DisplayServer.screen_get_refresh_rate()
	if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED and refresh_rate > 0.0:
		_refresh_ms = 1000.0 / refresh_rate


func _process(_delta: float) -> void:
	if physics_interpolated:
		return
	var real_ms: float = Time.get_ticks_usec() / 1000.0
	if not _started:
		_now_ms = real_ms
		_next_update_ms = _now_ms
		_started = true
	elif _refresh_ms > 0.0 and absf(real_ms - _now_ms - _refresh_ms) <= _refresh_ms * RESYNC_INTERVALS:
		# Pulled gently towards real time, so a refresh rate slightly off its nominal value doesn't pile up.
		_now_ms += _refresh_ms + (real_ms - _now_ms - _refresh_ms) * DRIFT_CORRECTION
	else:
		_now_ms = real_ms
	var ticks_run: int = 0
	while _now_ms - _next_update_ms > 0.0 and ticks_run < MAX_CATCH_UP_TICKS:
		_run_tick()
		_next_update_ms += TICK_MS
		ticks_run += 1
	if ticks_run == MAX_CATCH_UP_TICKS:
		_next_update_ms = _now_ms


func _physics_process(_delta: float) -> void:
	if physics_interpolated:
		_run_tick()


## Returns the time of the current frame in whole milliseconds (the client's Gr2D "current time").
func get_time_ms() -> int:
	if physics_interpolated:
		return Time.get_ticks_msec()
	return int(_now_ms)


## Returns how far drawing is from the current tick's state: 1.0 right after a tick (draw the previous
## state) down to 0.0 just before the next one (draw the current state). Only used without physics
## interpolation.
func get_render_blend() -> float:
	return clampf((_next_update_ms - _now_ms) / TICK_MS, 0.0, 1.0)


func _run_tick() -> void:
	tick_count += 1
	ticked.emit()


## The game clock autoload of [param node]'s tree.
static func of(node: Node) -> GameClockNode:
	return node.get_node(^"/root/GameClock") as GameClockNode
