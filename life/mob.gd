## A mob in the field. Like the v83 client it keeps two copies of its movement: [member controller] runs the
## AI ahead in chunks of about a second, recording what it did, and [member playback] (the one drawn and
## touched) plays that recording back tick by tick. A new chunk is simulated when the playback runs out and
## the server has answered the previous one. Attacks and other actions start right away: the drawn copy is
## cut short and the AI copy restarts from it, holding still for the action.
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
	MoveAction.FLY: &"fly",
}
## Frames advance by this much every tick (CMob 0x666205).
const FRAME_STEP_MS: int = 30

var data: MobData
var controller: MobMovementController
var playback: MovementController
var sprite: SpriteAnimationPlayer
var move_state: MoveState = MoveState.ANSWERED
## Whether the server lets this mob attack (its controller has aggro); stands in for the server's answer.
var aggro: bool = false
## MP as the server last reported it.
var mp: int = 0
## Current action (CMob +0x3C0): -1 while just moving, attacks from [constant MobAttacks.ATTACK_ACTION].
var action: int = -1
var attacks := MobAttacks.new()

var _facing_left: bool = false
var _animation: SpriteAnimationData
var _frame: int = 0
var _frame_left_ms: int = 0


## Spawns mob [param mob_data] on [param foothold] at [param x] in [param space].
func spawn(mob_data: MobData, space: PhysicalSpace, x: int, foothold: Foothold, flipped: bool) -> void:
	data = mob_data
	mp = int(data.get_info("maxMP", 0))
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
	_facing_left = MoveAction.is_facing_left(playback.move_action)
	_set_animation(_move_animation())
	_track(playback)


## Makes the mob hostile to [param player]: it chases them and the server lets it attack.
func provoke(player: Player) -> void:
	aggro = true
	controller.set_target(player.controller)


## Runs one logic tick at field time [param now_ms] (CMob::Update 0x6675A8) against [param player].
func tick(_elapsed_ms: int, now_ms: int = 0, player: Player = null) -> void:
	if move_state == MoveState.SENT:
		_receive_answer()
	if player != null:
		_try_attack(now_ms, player)
	var played: bool = playback.play_path()
	if action < 0:
		_follow_movement()
	if not played and action < 0 and move_state != MoveState.SENT:
		_send_move()
	_step_frame()
	if player != null:
		_land_attacks(now_ms, player)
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


## Returns true while the mob faces (and is drawn facing) left (0x663FE2).
func is_facing_left() -> bool:
	return true if _cannot_turn() else _facing_left


## Starts an attack against the chase target when the server allows one and one reaches (0x6675A8, 0x66A517).
func _try_attack(now_ms: int, player: Player) -> void:
	if action >= 0 or move_state != MoveState.ATTACK_ALLOWED or controller.target != player.controller:
		return
	if playback.foothold == null and controller.move_ability != MobMovementController.MoveAbility.FLY:
		return
	# Mobs update after the character, which has already moved this tick.
	var target_at: Vector2i = player.controller.get_snapshot(0.0)
	var body: Rect2i = BodyAttack.get_character_area(player.controller.move_action, target_at, target_at)
	var choice: Dictionary = MobAttacks.choose(data.attacks, shown_position, is_facing_left(),
			not _cannot_turn(), mp, body, ClientRandom.attacks)
	if choice.is_empty():
		return
	var attack: MobAttackData = choice["attack"]
	_start_action(MobAttacks.ATTACK_ACTION + attack.index, choice["facing_left"])
	attacks.begin(attack, now_ms, shown_position, choice["facing_left"], choice["option"])
	_send_action(player)
	_server_use_attack(attack)


## Lands queued attacks on [param player] (0x666362).
func _land_attacks(now_ms: int, player: Player) -> void:
	var body: Rect2i = BodyAttack.get_character_area(player.controller.move_action,
			player.controller.get_snapshot(0.0), player.shown_position)
	for hit: MobAttacks.Hit in attacks.process(now_ms, body, player.controller.foothold != null):
		player.take_mob_attack(self, hit)


## Switches to [param new_action] facing [param facing_left] and restarts its animation.
func _start_action(new_action: int, facing_left: bool) -> void:
	action = new_action
	_facing_left = facing_left
	_set_animation(_action_animation(new_action))


## Sends a move carrying the current action (0x66B6FC): the drawn copy is cut short, the AI copy restarts
## from it, keeps its target, holds still for the action and simulates the rest of the chunk.
func _send_action(player: Player) -> void:
	var ability: MobMovementController.MoveAbility = controller.move_ability
	var keep_airborne: bool = ability == MobMovementController.MoveAbility.WALK \
			or ability == MobMovementController.MoveAbility.JUMP
	var start: MovePath.Element = playback.path.rebase(playback.x, playback.y, playback.vx, playback.vy,
			playback.move_action, playback.get_path_foothold(), keep_airborne)
	var hold_ms: int = data.get_action_duration(MobData.get_action_name(action)) - playback.path.get_time_left()
	if ability != MobMovementController.MoveAbility.STOP:
		var chased: MovementController = controller.target
		controller.begin_chunk(start.x, start.y, start.vx, start.vy, start.action,
				playback.space.get_foothold(start.foothold) if start.foothold > 0 else null)
		controller.set_target(chased if chased != null else player.controller)
	if hold_ms >= MobMovementController.MIN_HOLD_MS:
		controller.hold_still(hold_ms)
	controller.simulate_chunk()
	controller.path.send_to(playback.path, ability == MobMovementController.MoveAbility.FLY)
	move_state = MoveState.SENT


## Simulates the next chunk and hands it to the drawn copy (0x66B6FC with no action).
func _send_move() -> void:
	controller.simulate_chunk()
	controller.path.send_to(playback.path, controller.move_ability == MobMovementController.MoveAbility.FLY)
	move_state = MoveState.SENT


## The server's answer to the last move (0x66C23B); offline it arrives before the next tick.
func _receive_answer() -> void:
	move_state = MoveState.ATTACK_ALLOWED if aggro else MoveState.ANSWERED


## Server side of an attack (Cosmic Monster.canUseAttack): it costs MP.
func _server_use_attack(attack: MobAttackData) -> void:
	mp = maxi(mp - attack.mp_cost, 0)


## Keeps the move animation and facing in step with the drawn copy while no action plays (0x6644F3).
func _follow_movement() -> void:
	_facing_left = MoveAction.is_facing_left(playback.move_action)
	var shown: SpriteAnimationData = _move_animation()
	if shown != _animation:
		_set_animation(shown)
	_show_frame()


## Advances the animation by one tick (0x666205): a frame lasts its delay rounded up to whole ticks; when an
## action's last frame ends the action is over.
func _step_frame() -> void:
	if _animation == null or _animation.frames.is_empty():
		return
	_frame_left_ms -= FRAME_STEP_MS
	if _frame_left_ms > 0:
		return
	var next: int = _frame + 1
	if next >= _animation.frames.size():
		if action >= 0:
			action = -1
			_facing_left = MoveAction.is_facing_left(playback.move_action)
			_set_animation(_move_animation())
			return
		next = 0
	_frame = next
	_frame_left_ms = _animation.frames[_frame].delay
	_show_frame()


## Starts [param animation] from its first frame (0x664990 / 0x6657DE).
func _set_animation(animation: SpriteAnimationData) -> void:
	_animation = animation
	_frame = 0
	_frame_left_ms = animation.frames[0].delay if animation != null and not animation.frames.is_empty() else 0
	_show_frame()


func _show_frame() -> void:
	sprite.show_frame(_animation, _frame)
	sprite.scale.x = 1.0 if is_facing_left() else -1.0


func _move_animation() -> SpriteAnimationData:
	var animation_name: StringName = &"fly" if controller.move_ability == MobMovementController.MoveAbility.FLY \
			else ANIMATIONS.get(MoveAction.get_action(playback.move_action), &"stand")
	if data.get_animation(animation_name) == null:
		animation_name = &"stand" if data.get_animation(&"stand") != null else &"move"
	return data.get_animation(animation_name)


func _action_animation(of_action: int) -> SpriteAnimationData:
	var animation: SpriteAnimationData = data.get_animation(MobData.get_action_name(of_action))
	return animation if animation != null else _move_animation()


## Templates with "noFlip" always face left.
func _cannot_turn() -> bool:
	return int(data.get_info("noFlip", 0)) != 0
