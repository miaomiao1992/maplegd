## Base for nodes moved by a [MovementController] (characters, mobs, NPCs): keeps the drawn position in sync
## with the movement, blended between ticks like the client.
class_name FieldObject
extends Node2D

var _movement: MovementController


func _process(_delta: float) -> void:
	if _movement != null and not GameClock.physics_interpolated:
		position = Vector2(_movement.get_snapshot(GameClock.get_render_blend()))


## Starts following [param movement], placing the node at its current state without blending.
func _track(movement: MovementController) -> void:
	_movement = movement
	position = Vector2(movement.get_snapshot(0.0))
	reset_physics_interpolation()


## Call after each tick so Godot's physics interpolation (when enabled) blends towards the new state.
func _sync_after_tick() -> void:
	if GameClock.physics_interpolated:
		position = Vector2(_movement.x, _movement.y)
