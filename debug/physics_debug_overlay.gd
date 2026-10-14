## Draws footholds, ladders/ropes and movement bounds of a [PhysicalSpace], plus the player's movement state.
class_name PhysicsDebugOverlay
extends Node2D

const FLOOR_COLOR := Color(0.2, 1.0, 0.2)
const WALL_COLOR := Color(1.0, 0.25, 0.25)
const CEILING_COLOR := Color(1.0, 0.6, 0.1)
const LADDER_COLOR := Color(0.3, 0.6, 1.0)
const ROPE_COLOR := Color(0.3, 1.0, 1.0)
const BOUNDS_COLOR := Color(1.0, 1.0, 1.0, 0.5)
const ACTIVE_COLOR := Color(1.0, 1.0, 0.0)

var space: PhysicalSpace
var player: Player
var info_label: Label


func _ready() -> void:
	z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	var layer := CanvasLayer.new()
	add_child(layer)
	info_label = Label.new()
	info_label.position = Vector2(8, 8)
	info_label.add_theme_color_override(&"font_shadow_color", Color.BLACK)
	layer.add_child(info_label)


func _process(_delta: float) -> void:
	queue_redraw()
	info_label.visible = visible
	if player == null or player.controller == null:
		return
	var controller: PlayerMovementController = player.controller
	info_label.text = "pos (%.2f, %.2f)  vel (%.2f, %.2f)\nfoothold %s  dist %.2f  speed %.2f\nladder %s  layer %d group %d\naction %d facing %s  tick %d" % [
		controller.x, controller.y, controller.vx, controller.vy,
		str(controller.foothold.id) if controller.foothold != null else "-",
		controller.foothold_distance, controller.foothold_speed,
		str(controller.ladder_rope.id) if controller.ladder_rope != null else "-",
		controller.layer, controller.group,
		MoveAction.get_action(controller.move_action),
		"left" if MoveAction.is_facing_left(controller.move_action) else "right",
		GameClock.tick_count,
	]


func _draw() -> void:
	if space == null:
		return
	var active: Foothold = player.controller.foothold if player != null and player.controller != null else null
	for foothold: Foothold in space.footholds.values():
		var color: Color = FLOOR_COLOR
		if foothold.is_wall():
			color = WALL_COLOR
		elif not foothold.is_floor():
			color = CEILING_COLOR
		if foothold == active:
			color = ACTIVE_COLOR
		draw_line(Vector2(foothold.x1, foothold.y1), Vector2(foothold.x2, foothold.y2), color, 1.0)
	for ladder: LadderRopeData in space.ladder_ropes:
		draw_line(Vector2(ladder.x, ladder.y1), Vector2(ladder.x, ladder.y2),
				LADDER_COLOR if ladder.is_ladder else ROPE_COLOR, 2.0)
	draw_rect(Rect2(space.left, space.top, space.right - space.left, space.bottom - space.top), BOUNDS_COLOR, false)
