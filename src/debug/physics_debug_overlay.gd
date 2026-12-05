## Draws footholds, ladders/ropes and movement bounds of a [PhysicalSpace], plus the player's movement state,
## and the areas touches and attacks are tested with: the player's body and its last attack's range, each mob's
## touch areas and hit area, and the mobs' queued attack areas and projectiles.
class_name PhysicsDebugOverlay
extends Node2D

const FLOOR_COLOR := Color(0.2, 1.0, 0.2)
const WALL_COLOR := Color(1.0, 0.25, 0.25)
const CEILING_COLOR := Color(1.0, 0.6, 0.1)
const LADDER_COLOR := Color(0.3, 0.6, 1.0)
const ROPE_COLOR := Color(0.3, 1.0, 1.0)
const BOUNDS_COLOR := Color(1.0, 1.0, 1.0, 0.5)
const ACTIVE_COLOR := Color(1.0, 1.0, 0.0)
const PLAYER_BODY_COLOR := Color(0.2, 1.0, 1.0)
const PLAYER_ATTACK_COLOR := Color(1.0, 1.0, 0.2, 0.35)
const MOB_TOUCH_COLOR := Color(1.0, 0.2, 0.2)
const MOB_HIT_COLOR := Color(1.0, 0.6, 0.1)
const MOB_ATTACK_COLOR := Color(1.0, 0.2, 1.0, 0.35)
## The player's attack range shows this long after the attack starts.
const ATTACK_SHOWN_MS: int = 500
## Projectiles are tested at a point; drawn as a box this size.
const BULLET_SIZE: int = 6

var space: PhysicalSpace
var player: Player
## The field whose mobs (and time) the areas come from.
var field: Field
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
	info_label.text = (
		"pos (%.2f, %.2f)  vel (%.2f, %.2f)\nfoothold %s  dist %.2f  speed %.2f\nladder %s  layer %d group %d"
		+ "\naction %d facing %s  tick %d\nHP %d / %d  MP %d / %d\nlevel %d  EXP %d  mesos %d\n%s"
	) % [
		controller.x,
		controller.y,
		controller.vx,
		controller.vy,
		str(controller.foothold.id) if controller.foothold != null else "-",
		controller.foothold_distance,
		controller.foothold_speed,
		str(controller.ladder_rope.id) if controller.ladder_rope != null else "-",
		controller.layer,
		controller.group,
		MoveAction.get_action(controller.move_action),
		"left" if MoveAction.is_facing_left(controller.move_action) else "right",
		GameClock.tick_count,
		player.stats.hp,
		player.stats.total_max_hp,
		player.stats.mp,
		player.stats.total_max_mp,
		player.stats.level,
		player.stats.experience,
		player.stats.meso,
		_describe_inventory(),
	]


## The items the character holds, as "id xcount" per slot, tab by tab.
func _describe_inventory() -> String:
	var parts: PackedStringArray = []
	for tab: int in player.inventory:
		for slot: int in player.inventory[tab]:
			var entry: Array = player.inventory[tab][slot]
			parts.append("%d x%d" % [entry[0], entry[1]])
	return "items: " + (", ".join(parts) if not parts.is_empty() else "-")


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
		draw_line(
			Vector2(ladder.x, ladder.y1),
			Vector2(ladder.x, ladder.y2),
			LADDER_COLOR if ladder.is_ladder else ROPE_COLOR,
			2.0,
		)
	draw_rect(Rect2(space.left, space.top, space.right - space.left, space.bottom - space.top), BOUNDS_COLOR, false)
	_draw_combat_areas()


func _draw_combat_areas() -> void:
	if field != null:
		for mob: Mob in field.mobs:
			if mob.sprite == null:
				continue
			for area: Rect2i in mob.get_touch_areas():
				draw_rect(Rect2(area), MOB_TOUCH_COLOR, false)
			for hit_area: Rect2i in mob.get_hit_areas():
				draw_rect(Rect2(hit_area), MOB_HIT_COLOR, false)
			for entry: MobAttacks.Pending in mob.attacks.pending:
				if entry.area.has_area():
					_draw_attack_area(Rect2(entry.area), MOB_ATTACK_COLOR)
			for bullet: MobAttacks.Bullet in mob.attacks.bullets:
				if field.time_ms - bullet.start_ms >= 0:
					var point: Array[float] = bullet.position_at(field.time_ms)
					draw_rect(
						Rect2(point[0] - BULLET_SIZE / 2.0, point[1] - BULLET_SIZE / 2.0, BULLET_SIZE, BULLET_SIZE),
						MOB_ATTACK_COLOR,
					)
	if player == null or player.controller == null:
		return
	draw_rect(
		Rect2(
			BodyAttack.get_character_area(player.controller.move_action, player.shown_position, player.shown_previous)
		),
		PLAYER_BODY_COLOR,
		false,
	)
	if field != null and player.last_attack_ms >= 0 and field.time_ms - player.last_attack_ms < ATTACK_SHOWN_MS \
			and player.last_attack_area.has_area():
		_draw_attack_area(Rect2(player.last_attack_area), PLAYER_ATTACK_COLOR)


## Fills [param area] in [param color] and outlines it opaque, so it shows over bright backgrounds.
func _draw_attack_area(area: Rect2, color: Color) -> void:
	draw_rect(area, color)
	draw_rect(area, Color(color, 1.0), false)
