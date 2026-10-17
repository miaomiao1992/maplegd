## An NPC in the field: strolls inside its roaming range and plays its stand/move animations.
##
## Like a mob it keeps two copies of its movement (v83 CNpc 0x6D2918): [member controller] runs the stroll
## ahead in chunks of about a second, and [member playback] (the one drawn) plays them back tick by tick, so
## the NPC glides at its walking speed even though its stroll only updates every 90 ms.
class_name Npc
extends FieldObject

var data: NpcData
var controller: NpcMovementController
var playback: MovementController
var sprite: SpriteAnimationPlayer

var _animation_name: StringName = &""


## Spawns NPC [param npc_data] described by the map's [param spawn_point] entry in [param space].
func spawn(npc_data: NpcData, space: PhysicalSpace, spawn_point: LifeData) -> void:
	data = npc_data
	controller = NpcMovementController.new(space)
	var foothold: Foothold = space.get_foothold(spawn_point.foothold_id)
	controller.setup(data.get_animation(&"move") != null, spawn_point.range_left, spawn_point.range_right)
	controller.place(spawn_point.x, spawn_point.cy, 0.0, 0.0, int(not spawn_point.flipped), foothold)
	controller.path = MovePath.new()
	controller.path.begin(int(controller.x), int(controller.y), 0, 0)
	playback = MovementController.new(space)
	playback.place(int(controller.x), int(controller.y), 0.0, 0.0, controller.move_action, foothold)
	playback.path = MovePath.new()
	playback.path.begin(int(controller.x), int(controller.y), 0, 0)
	sprite = SpriteAnimationPlayer.new()
	sprite.autoplay = false
	add_child(sprite)
	_update_animation()
	_track(playback)


## Runs one logic tick: the drawn copy plays its path, and once it runs out a walking NPC strolls on for
## another chunk (NPC templates without a walk animation stand still).
func tick(elapsed_ms: int) -> void:
	if not playback.play_path() and controller.can_move:
		controller.simulate_chunk()
		controller.path.send_to(playback.path, false)
	_update_animation()
	sprite.advance(elapsed_ms)
	_sync_after_tick()


func _update_animation() -> void:
	var walking: bool = MoveAction.get_action(playback.move_action) == MoveAction.WALK
	var animation_name: StringName = &"move" if walking and data.get_animation(&"move") != null else &"stand"
	if animation_name != _animation_name:
		_animation_name = animation_name
		sprite.animation = data.get_animation(animation_name)
	sprite.scale.x = 1.0 if MoveAction.is_facing_left(playback.move_action) else -1.0
