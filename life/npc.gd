## An NPC in the field: strolls inside its roaming range, plays its stand/move animations and now and then a
## gesture of its own (with a line to say).
##
## Like a mob it keeps two copies of its movement (v83 CNpc 0x6D2918): [member controller] runs the stroll
## ahead in chunks of about a second, and [member playback] (the one drawn) plays them back tick by tick, so
## the NPC glides at its walking speed even though its stroll only updates every 90 ms. Each chunk carries a
## gesture (or none) the server echoes back; a walking NPC stands still in the chunk while it gestures.
class_name Npc
extends FieldObject

## The NPC says [param text] (the field shows it in a chat balloon).
signal spoke(text: String)

## Action numbers: 0 and 1 are standing and walking, the template's gestures follow.
const FIRST_GESTURE_ACTION: int = 2
## After picking, the next gesture waits this long plus up to [constant GESTURE_WAIT_RANGE_MS] (0x6D20B1),
## counted down by 30 ms every update.
const GESTURE_WAIT_MS: int = 3000
const GESTURE_WAIT_RANGE_MS: int = 6000
const UPDATE_MS: int = 30
## Gestures and lines are picked from the shared generator modulo this first (0x6D2C8C).
const PICK_MODULO: int = 50

var data: NpcData
var controller: NpcMovementController
var playback: MovementController
var sprite: SpriteAnimationPlayer
## The gesture playing (CNpc +0xB0): an action number, -1 while just standing or walking.
var action: int = -1
## The balloon showing the NPC's last line, while it shows.
var chat_balloon: ChatBalloon

var _animation_name: StringName = &""
## Time left before another gesture may be picked (CNpc +0xE0).
var _gesture_wait_ms: int = 0
## A sent chunk the server hasn't echoed yet (CNpc +0x98), with the gesture and line it carries.
var _answer_pending: bool = false
var _sent_action: int = -1
var _sent_speech: int = -1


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
	sprite.finished.connect(_on_gesture_finished)
	add_child(sprite)
	_roll_gesture_wait()
	_update_animation()
	_track(playback)


## Runs one logic tick (0x6D2918): takes the server's answer, plays the drawn copy's path, then (with no answer
## pending) sends a gesture when one is picked, or for a walking NPC another chunk once the path ran out.
func tick(elapsed_ms: int) -> void:
	if _answer_pending:
		_receive_answer()
	var played: bool = playback.play_path()
	if _gesture_wait_ms > 0:
		_gesture_wait_ms -= UPDATE_MS
	if not _answer_pending:
		if not controller.can_move:
			var pick: Vector2i = _pick_gesture()
			if pick.x != -1 or pick.y != -1:
				_send(pick.x, pick.y)
		elif not played:
			var pick: Vector2i = _pick_gesture()
			_send(pick.x, pick.y)
	_update_animation()
	sprite.advance(elapsed_ms)
	_sync_after_tick()


## Whether a gesture is playing (0x6D21A6).
func is_gesturing() -> bool:
	return action > -1


## Picks what to send (0x6D2C8C) as (action, line): nothing (-1, -1) while waiting or gesturing; otherwise a new
## wait starts and one of the gestures that aren't special (with one of its lines, if any) or one of the plain
## lines is picked. The pick skips the gesture whose action number equals the shop gesture's index, as the
## client compares them.
func _pick_gesture() -> Vector2i:
	if _gesture_wait_ms > 0 or is_gesturing():
		return Vector2i(-1, -1)
	_roll_gesture_wait()
	var gestures: int = data.actions.size() - data.special_action_count
	var choices: int = gestures + data.speeches.size()
	if choices <= 0:
		return Vector2i(-1, -1)
	var roll: int = ClientRandom.attacks.next() % PICK_MODULO % choices
	var shop: int = data.shop_action if data.shop_action > 0 else -1
	if roll >= gestures or roll + FIRST_GESTURE_ACTION == shop:
		return Vector2i(-1, roll - gestures)
	var lines: PackedStringArray = data.action_speeches[roll] if roll < data.action_speeches.size() else []
	var line: int = ClientRandom.attacks.next() % PICK_MODULO % lines.size() if not lines.is_empty() else -1
	return Vector2i(roll + FIRST_GESTURE_ACTION, line)


## Sends [param sent_action] and [param speech] (0x6D3273): a walking NPC first stands still in its chunk for
## the gesture's length, then strolls on until the chunk is ready, which the drawn copy will play.
func _send(sent_action: int, speech: int) -> void:
	if controller.can_move:
		if sent_action >= FIRST_GESTURE_ACTION:
			controller.hold_still(_gesture_duration(sent_action))
		controller.simulate_chunk()
		controller.path.send_to(playback.path, false)
	_sent_action = sent_action
	_sent_speech = speech
	_answer_pending = true


## The server's echo of the last send (0x6D2E07): the gesture starts (with its line), or the plain line is
## said.
func _receive_answer() -> void:
	_answer_pending = false
	if _sent_action == -1:
		if _sent_speech >= 0 and _sent_speech < data.speeches.size():
			spoke.emit(data.speeches[_sent_speech])
		return
	var gesture: int = _sent_action - FIRST_GESTURE_ACTION
	if gesture < 0 or gesture >= data.actions.size():
		return
	action = _sent_action
	_animation_name = &""
	var lines: PackedStringArray = data.action_speeches[gesture] if gesture < data.action_speeches.size() else []
	if _sent_speech >= 0 and _sent_speech < lines.size():
		spoke.emit(lines[_sent_speech])


## How long gesture [param of_action] plays: the sum of its frame delays.
func _gesture_duration(of_action: int) -> int:
	var animation: SpriteAnimationData = data.get_animation(data.actions[of_action - FIRST_GESTURE_ACTION])
	var total: int = 0
	for frame: SpriteData in animation.frames if animation != null else []:
		total += frame.delay
	return total


func _roll_gesture_wait() -> void:
	_gesture_wait_ms = GESTURE_WAIT_MS + ClientRandom.attacks.next() % GESTURE_WAIT_RANGE_MS


func _on_gesture_finished() -> void:
	action = -1


func _update_animation() -> void:
	var animation_name: StringName
	if is_gesturing():
		animation_name = data.actions[action - FIRST_GESTURE_ACTION]
	else:
		var walking: bool = MoveAction.get_action(playback.move_action) == MoveAction.WALK
		animation_name = &"move" if walking and data.get_animation(&"move") != null else &"stand"
	if animation_name != _animation_name:
		_animation_name = animation_name
		var animation: SpriteAnimationData = data.get_animation(animation_name)
		if animation == null:
			# A gesture without frames ends at once.
			action = -1
			_update_animation()
			return
		sprite.looping = not is_gesturing()
		sprite.animation = animation
	sprite.scale.x = 1.0 if MoveAction.is_facing_left(playback.move_action) else -1.0
