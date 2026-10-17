## Base for nodes moved by a [MovementController] (characters, mobs, NPCs): keeps the drawn position in sync
## with the movement, blended between ticks like the client.
class_name FieldObject
extends Node2D

## Position drawn in the latest frame and in the frame before; other objects test touches against these.
var shown_position := Vector2i.ZERO
var shown_previous := Vector2i.ZERO

var _movement: MovementController
var _clock: GameClockNode


func _enter_tree() -> void:
	_clock = GameClockNode.of(self)


func _process(_delta: float) -> void:
	if _movement == null:
		return
	shown_previous = shown_position
	shown_position = _movement.get_snapshot(_clock.get_render_blend())
	if not _clock.physics_interpolated:
		position = Vector2(shown_position)


## Starts following [param movement], placing the node at its current state without blending.
func _track(movement: MovementController) -> void:
	_movement = movement
	shown_position = movement.get_snapshot(0.0)
	shown_previous = shown_position
	position = Vector2(shown_position)
	reset_physics_interpolation()


## Call after each tick so Godot's physics interpolation (when enabled) blends towards the new state.
func _sync_after_tick() -> void:
	if _clock.physics_interpolated:
		position = Vector2(_movement.x, _movement.y)
