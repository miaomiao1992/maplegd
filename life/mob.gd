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
	controller.setup(_move_ability(), foothold.group if foothold != null else 0, _movement_attributes())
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


func _update_animation() -> void:
	var animation_name: StringName = _animation_for(controller.move_action)
	if animation_name != _animation_name:
		_animation_name = animation_name
		sprite.animation = data.get_animation(animation_name)
	var facing_left: bool = MoveAction.is_facing_left(controller.move_action)
	if controller.move_ability == MobMovementController.MoveAbility.FLY and controller.input_x != 0:
		facing_left = controller.input_x < 0
	sprite.scale.x = 1.0 if facing_left else -1.0


func _animation_for(move_action: int) -> StringName:
	if controller.move_ability == MobMovementController.MoveAbility.FLY:
		return &"fly"
	var animation_name: StringName = ANIMATIONS.get(MoveAction.get_action(move_action), &"stand")
	if data.get_animation(animation_name) == null:
		return &"stand" if data.get_animation(&"stand") != null else &"move"
	return animation_name


func _move_ability() -> MobMovementController.MoveAbility:
	if data.get_animation(&"fly") != null:
		return MobMovementController.MoveAbility.FLY
	if data.get_animation(&"jump") != null:
		return MobMovementController.MoveAbility.JUMP
	if data.get_animation(&"move") != null:
		return MobMovementController.MoveAbility.WALK
	return MobMovementController.MoveAbility.STOP


func _movement_attributes() -> MovementAttributes:
	var attributes := MovementAttributes.new()
	attributes.walk_speed = clampi(int(data.get_info("speed", 0)) + 100, 0, 130) * 0.01
	if data.get_animation(&"fly") != null:
		attributes.fly_acceleration = 1.0
		attributes.fly_speed = (int(data.get_info("flySpeed", 0)) + 100) * 0.01
	return attributes
