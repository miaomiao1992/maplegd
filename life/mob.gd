## A mob in the field: runs its movement AI every tick and plays the matching animation.
class_name Mob
extends FieldObject

## Mob action names by move action.
const ANIMATIONS: Dictionary = {
	MoveAction.WALK: &"move",
	MoveAction.STAND: &"stand",
	MoveAction.JUMP: &"jump",
}

var data: MobData
var controller: MobMovementController
var sprite: SpriteAnimationPlayer

var _animation_name: StringName = &""


## Spawns mob [param mob_data] on [param foothold] at [param x] in [param space].
func spawn(mob_data: MobData, space: PhysicalSpace, x: int, foothold: Foothold, flipped: bool) -> void:
	data = mob_data
	controller = MobMovementController.new(space)
	controller.setup(data.get_move_ability(), foothold.group if foothold != null else 0,
			data.create_movement_attributes())
	var y: int = foothold.height_at(clampi(x, foothold.x1, foothold.x2)) if foothold != null \
			and foothold.is_floor() else 0
	controller.place(x, y, 0.0, 0.0, int(not flipped), foothold)
	sprite = SpriteAnimationPlayer.new()
	sprite.autoplay = false
	add_child(sprite)
	_update_animation()
	_track(controller)


## Runs one logic tick.
func tick(elapsed_ms: int) -> void:
	controller.work(elapsed_ms)
	_update_animation()
	sprite.advance(elapsed_ms)
	_sync_after_tick()


## Returns true when touching this mob hurts (WZ info "bodyAttack").
func has_body_attack() -> bool:
	return int(data.get_info("bodyAttack", 0)) != 0


## Returns the area that hurts on touch, from the bounds of the frame being shown, or an empty rect when the
## frame has none.
func get_touch_area() -> Rect2i:
	var frame: SpriteData = sprite.get_frame()
	if frame == null or not frame.properties.has("lt") or not frame.properties.has("rb"):
		return Rect2i()
	var top_left: Vector2i = frame.get_property("lt")
	var bottom_right: Vector2i = frame.get_property("rb")
	return BodyAttack.get_mob_area(Rect2i(top_left, bottom_right - top_left), is_facing_left(), shown_position,
			shown_previous)


## Returns true while the mob faces (and is drawn facing) left.
func is_facing_left() -> bool:
	if controller.move_ability == MobMovementController.MoveAbility.FLY and controller.input_x != 0:
		return controller.input_x < 0
	return MoveAction.is_facing_left(controller.move_action)


func _update_animation() -> void:
	var animation_name: StringName = _animation_for(controller.move_action)
	if animation_name != _animation_name:
		_animation_name = animation_name
		sprite.animation = data.get_animation(animation_name)
	sprite.scale.x = 1.0 if is_facing_left() else -1.0


func _animation_for(move_action: int) -> StringName:
	if controller.move_ability == MobMovementController.MoveAbility.FLY:
		return &"fly"
	var animation_name: StringName = ANIMATIONS.get(MoveAction.get_action(move_action), &"stand")
	if data.get_animation(animation_name) == null:
		return &"stand" if data.get_animation(&"stand") != null else &"move"
	return animation_name
