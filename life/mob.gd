## A mob in the field. Like the v83 client it keeps two copies of its movement: [member controller] runs the
## AI ahead in chunks of about a second, recording what it did, and [member playback] (the one drawn and
## touched) plays that recording back tick by tick. A new chunk is simulated when the playback runs out and
## the server has answered the previous one.
class_name Mob
extends FieldObject

## Server answer states (CMob +0x130): a move was sent and is unanswered, or the server answered and allows or
## refuses an attack next.
enum MoveState { SENT = 2, ANSWERED = 3, ATTACK_ALLOWED = 4 }

## Mob action names by move action.
const ANIMATIONS: Dictionary = {
	MoveAction.WALK: &"move",
	MoveAction.STAND: &"stand",
	MoveAction.JUMP: &"jump",
}

var data: MobData
var controller: MobMovementController
var playback: MovementController
var sprite: SpriteAnimationPlayer
var move_state: MoveState = MoveState.ANSWERED
## Whether the server lets this mob attack (its controller has aggro); stands in for the server's answer.
var aggro: bool = false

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
	controller.path = MovePath.new()
	controller.path.begin(x, y, 0, 0)
	playback = MovementController.new(space)
	playback.place(x, y, 0.0, 0.0, controller.move_action, foothold)
	playback.path = MovePath.new()
	playback.path.begin(x, y, 0, 0)
	sprite = SpriteAnimationPlayer.new()
	sprite.autoplay = false
	add_child(sprite)
	_update_animation()
	_track(playback)


## Runs one logic tick (CMob::Update 0x6675A8): plays the drawn copy, and once it has run out sends the next
## chunk if the server answered the last one.
func tick(elapsed_ms: int) -> void:
	if move_state == MoveState.SENT:
		_receive_answer()
	if not playback.play_path() and move_state != MoveState.SENT:
		_send_move()
	_update_animation()
	sprite.advance(elapsed_ms)
	_sync_after_tick()


## Simulates the next chunk and hands it to the drawn copy (0x66B6FC with no action).
func _send_move() -> void:
	controller.simulate_chunk()
	controller.path.send_to(playback.path, controller.move_ability == MobMovementController.MoveAbility.FLY)
	move_state = MoveState.SENT


## The server's answer to the last move (0x66C23B); offline it arrives before the next tick.
func _receive_answer() -> void:
	move_state = MoveState.ATTACK_ALLOWED if aggro else MoveState.ANSWERED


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
	return MoveAction.is_facing_left(playback.move_action)


func _update_animation() -> void:
	var animation_name: StringName = _animation_for(playback.move_action)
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
