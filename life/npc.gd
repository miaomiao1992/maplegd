## An NPC in the field: strolls inside its roaming range and plays its stand/move animations.
class_name Npc
extends FieldObject

var data: NpcData
var controller: NpcMovementController
var sprite: SpriteAnimationPlayer

var _animation_name: StringName = &""


## Spawns NPC [param npc_data] described by the map's [param spawn_point] entry in [param space].
func spawn(npc_data: NpcData, space: PhysicalSpace, spawn_point: LifeData) -> void:
	data = npc_data
	controller = NpcMovementController.new(space)
	var foothold: Foothold = space.get_foothold(spawn_point.foothold_id)
	controller.setup(data.get_animation(&"move") != null, spawn_point.range_left, spawn_point.range_right)
	controller.place(spawn_point.x, spawn_point.cy, 0.0, 0.0, int(not spawn_point.flipped), foothold)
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
	var walking: bool = MoveAction.get_action(controller.move_action) == MoveAction.WALK
	var animation_name: StringName = &"move" if walking and data.get_animation(&"move") != null else &"stand"
	if animation_name != _animation_name:
		_animation_name = animation_name
		sprite.animation = data.get_animation(animation_name)
	sprite.scale.x = 1.0 if MoveAction.is_facing_left(controller.move_action) else -1.0
