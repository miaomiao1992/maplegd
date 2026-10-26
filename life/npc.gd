## An NPC in the field: strolls inside its roaming range, plays its stand/move animations and now and then a
## gesture of its own (with a line to say).
##
## Like a mob it keeps two copies of its movement (v83 CNpc 0x6D2918): [member controller] runs the stroll
## ahead in chunks of about a second, and [member playback] (the one drawn) plays them back tick by tick, so
## the NPC glides at its walking speed even though its stroll only updates every 90 ms. Each chunk carries a
## gesture (or none) the server echoes back; a walking NPC stands still in the chunk while it gestures.
##
## An NPC is a scene per template ([NpcSceneBuilder]): its animations are keyed in the [code]AnimationPlayer[/code],
## which the NPC steps itself on logic ticks. A map places instances of it; each placement says where the NPC
## stands and roams (mirrored, it faces right).
class_name Npc
extends FieldObject

## The NPC says [param text] (the field shows it in a chat balloon).
signal spoke(text: String)

## The click area without dc* keys: (−22, −65) to (22, 0) around the NPC's feet.
const DEFAULT_CLICK_AREA := Rect2i(-22, -65, 44, 65)
## Action numbers: 0 and 1 are standing and walking, the template's gestures follow.
const FIRST_GESTURE_ACTION: int = 2
## After picking, the next gesture waits this long plus up to [constant GESTURE_WAIT_RANGE_MS] (0x6D20B1),
## counted down by 30 ms every update.
const GESTURE_WAIT_MS: int = 3000
const GESTURE_WAIT_RANGE_MS: int = 6000
const UPDATE_MS: int = 30
## Gestures and lines are picked from the shared generator modulo this first (0x6D2C8C).
const PICK_MODULO: int = 50
const STAND_ANIMATION: StringName = &"stand"
const MOVE_ANIMATION: StringName = &"move"
## Seeks land this far past the tick's time, so the frame due on that exact tick shows despite rounding in the
## key times.
const SEEK_LEAD_MS: float = 0.5

## The NPC template (its "Npc/<id>.img").
@export var template_id: int
@export_group("Template")
## Gestures the NPC plays now and then (its other animations, in image order; CNpcTemplate 0x6DCE02), with the
## lines it may say during each.
@export var actions: Array[StringName] = []
@export var action_speeches: Array = []
## How many gestures are "special" (left out of the random picks), and the "shop" gesture's index (-1 if none).
@export var special_action_count: int = 0
@export var shop_action: int = -1
## Lines the NPC says without a gesture ("info/speak").
@export var speeches: PackedStringArray = []
## The template's other "info" properties, keyed by WZ name.
@export var info: Dictionary = { }
## The citizen line said instead of a plain line, or "" (set by the field; npcs.md 5).
var get_citizen_line: Callable = func(_npc: Npc) -> String:
	return ""
@export_group("Placement")
## Index of the placement within its map (the map's "life/<id>").
@export var spawn_id: int
## The placement's own height (WZ "y"), a little above the ground; the NPC stands on the ground at the node's
## position (WZ "cy").
@export var spawn_y: int
## Foothold the NPC stands on (WZ "fh").
@export var foothold_id: int
## Left and right bounds of the roaming range (WZ "rx0", "rx1").
@export var range_left: int
@export var range_right: int
## Respawn delay in seconds (WZ "mobTime").
@export var respawn_time: int
## Hidden NPCs aren't shown (WZ "hide").
@export var spawn_hidden: bool

var controller: NpcMovementController
var playback: MovementController
## The gesture playing (CNpc +0xB0): an action number, -1 while just standing or walking.
var action: int = -1
## The balloon showing the NPC's last line, while it shows.
var chat_balloon: ChatBalloon

var _animation_name: StringName = &""
## How far into the current animation it plays, and whether it starts over at its end.
var _animation_ms: int = 0
var _animation_loops: bool = true
## Whether the placement mirrors the NPC (its node is mirrored until it spawns).
var _placed_facing_right: bool = false

@onready var _sprite: Sprite2D = $Sprite
@onready var _player: AnimationPlayer = $AnimationPlayer
## Time left before another gesture may be picked (CNpc +0xE0).
var _gesture_wait_ms: int = 0
## A sent chunk the server hasn't echoed yet (CNpc +0x98), with the gesture and line it carries.
var _answer_pending: bool = false
var _sent_action: int = -1
var _sent_speech: int = -1


## Starts the NPC where its placement puts it, in [param space] (it must be in the tree).
func spawn(space: PhysicalSpace) -> void:
	_placed_facing_right = scale.x < 0.0
	scale.x = 1.0
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	controller = NpcMovementController.new(space)
	var foothold: Foothold = space.get_foothold(foothold_id)
	controller.setup(_player.has_animation(MOVE_ANIMATION), range_left, range_right)
	controller.place(roundi(position.x), roundi(position.y), 0.0, 0.0, int(not _placed_facing_right), foothold)
	controller.path = MovePath.new()
	controller.path.begin(int(controller.x), int(controller.y), 0, 0)
	playback = MovementController.new(space)
	playback.place(int(controller.x), int(controller.y), 0.0, 0.0, controller.move_action, foothold)
	playback.path = MovePath.new()
	playback.path.begin(int(controller.x), int(controller.y), 0, 0)
	_roll_gesture_wait()
	_update_animation()
	_track(playback)
	# Its name tag, unless info/hideName (ui-drawing.md "Field name tags").
	var npc_data: NpcData = Assets.npc(template_id)
	if npc_data != null and int(info.get("hideName", 0)) == 0:
		add_child(NameTag.for_npc(npc_data))


## Runs one logic tick (0x6D2918): takes the server's answer, plays the drawn copy's path, then (with no answer
## pending) sends a gesture when one is picked, or for a walking NPC another chunk once the path ran out. A hidden
## NPC does nothing: no animation, AI or balloons (npcs.md "Placement and movement" 1).
func tick(elapsed_ms: int) -> void:
	if not visible or spawn_hidden:
		return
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
	_advance_animation(elapsed_ms)
	_sync_after_tick()


## Whether the NPC's click area covers [param point] (world coordinates; decomp/spec/npcs.md "Talking" 1): the
## template's dcLeft / dcTop / dcRight / dcBottom around its position (default −22, −65, 22, 0), half-open, not its
## frame, and the quest icon over it when it has one. Hidden NPCs never do.
func covers(point: Vector2) -> bool:
	if not visible or spawn_hidden:
		return false
	var icon := get_node_or_null(^"QuestIcon") as Sprite2D
	if icon != null and icon.texture != null:
		var parent := get_parent() as Node2D
		var parent_transform: Transform2D = parent.global_transform if parent != null else Transform2D.IDENTITY
		var on_icon: Vector2 = icon.global_transform.affine_inverse() * (parent_transform * point)
		if icon.get_rect().has_point(on_icon):
			return true
	var area := Rect2i(
		Vector2i(
			int(info.get("dcLeft", DEFAULT_CLICK_AREA.position.x)),
			int(info.get("dcTop", DEFAULT_CLICK_AREA.position.y)),
		),
		Vector2i.ZERO,
	)
	area.end = Vector2i(
		int(info.get("dcRight", DEFAULT_CLICK_AREA.end.x)),
		int(info.get("dcBottom", DEFAULT_CLICK_AREA.end.y)),
	)
	return area.has_point(Vector2i(point.floor() - position))


## How far the current frame reaches above the NPC's feet (its origin's height).
func get_frame_top() -> int:
	return roundi(-_sprite.offset.y)


## The placement as the map's [LifeData].
func to_life_data() -> LifeData:
	var data := LifeData.new()
	data.id = spawn_id
	data.type = LifeData.Type.NPC
	data.template_id = template_id
	data.x = roundi(position.x)
	data.y = spawn_y
	data.cy = roundi(position.y)
	data.foothold_id = foothold_id
	data.flipped = scale.x < 0.0 or _placed_facing_right
	data.range_left = range_left
	data.range_right = range_right
	data.respawn_time = respawn_time
	data.hidden = spawn_hidden
	return data


## Whether a gesture is playing (0x6D21A6).
func is_gesturing() -> bool:
	return action > -1


## Picks what to send (0x6D2C8C) as (action, line): nothing (-1, -1) while the wait runs or its balloon shows
## (npcs.md "Placement and movement" 4); otherwise a new wait starts and one of the gestures that aren't special (with one of its lines, if any) or one of the plain
## lines is picked. The pick skips the gesture whose action number equals the shop gesture's index, as the
## client compares them.
func _pick_gesture() -> Vector2i:
	if _gesture_wait_ms > 0 or is_instance_valid(chat_balloon):
		return Vector2i(-1, -1)
	_roll_gesture_wait()
	var gestures: int = actions.size() - special_action_count
	var choices: int = gestures + speeches.size()
	if choices <= 0:
		return Vector2i(-1, -1)
	var roll: int = ClientRandom.attacks.next() % PICK_MODULO % choices
	var shop: int = shop_action if shop_action > 0 else -1
	if roll >= gestures or roll + FIRST_GESTURE_ACTION == shop:
		return Vector2i(-1, roll - gestures)
	var lines: PackedStringArray = action_speeches[roll] if roll < action_speeches.size() else []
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
		# A citizen nearby hears a line for their town and grade instead (the chat index ignored).
		var citizen_line: String = get_citizen_line.call(self)
		if not citizen_line.is_empty():
			spoke.emit(citizen_line)
		elif _sent_speech >= 0 and _sent_speech < speeches.size():
			spoke.emit(speeches[_sent_speech])
		return
	var gesture: int = _sent_action - FIRST_GESTURE_ACTION
	if gesture < 0 or gesture >= actions.size():
		return
	action = _sent_action
	_animation_name = &""
	var lines: PackedStringArray = action_speeches[gesture] if gesture < action_speeches.size() else []
	if _sent_speech >= 0 and _sent_speech < lines.size():
		spoke.emit(lines[_sent_speech])


## How long gesture [param of_action] plays: the sum of its frame delays.
func _gesture_duration(of_action: int) -> int:
	return _get_duration_ms(actions[of_action - FIRST_GESTURE_ACTION])


## The length of animation [param animation_name] in ms (0 when the NPC doesn't have it).
func _get_duration_ms(animation_name: StringName) -> int:
	if not _player.has_animation(animation_name):
		return 0
	return roundi(_player.get_animation(animation_name).length * 1000.0)


func _roll_gesture_wait() -> void:
	_gesture_wait_ms = GESTURE_WAIT_MS + ClientRandom.attacks.next() % GESTURE_WAIT_RANGE_MS


func _update_animation() -> void:
	var animation_name: StringName
	if is_gesturing():
		animation_name = actions[action - FIRST_GESTURE_ACTION]
	else:
		var walking: bool = MoveAction.get_action(playback.move_action) == MoveAction.WALK
		animation_name = MOVE_ANIMATION if walking and _player.has_animation(MOVE_ANIMATION) else STAND_ANIMATION
	if animation_name != _animation_name:
		_animation_name = animation_name
		if not _player.has_animation(animation_name):
			# A gesture without frames ends at once.
			action = -1
			_update_animation()
			return
		_animation_loops = not is_gesturing()
		_animation_ms = 0
		_restart_animation()
	_sprite.scale.x = 1.0 if MoveAction.is_facing_left(playback.move_action) else -1.0


## Plays the current animation on by [param milliseconds]: a looping one starts over at its end, a gesture
## ends there (keeping its last frame until the next update picks the standing one).
func _advance_animation(milliseconds: int) -> void:
	var duration_ms: int = _get_duration_ms(_animation_name)
	if duration_ms <= 0:
		return
	_animation_ms += milliseconds
	if _animation_loops and _animation_ms >= duration_ms:
		_animation_ms %= duration_ms
		_restart_animation()
	elif _animation_ms >= duration_ms:
		_animation_ms = duration_ms
		action = -1
	_player.seek((_animation_ms + SEEK_LEAD_MS) / 1000.0, true)


## Starts the current animation over from its first frame. (A seek back to the start would keep the frame
## showing: discrete keys aren't applied when seeking backwards.)
func _restart_animation() -> void:
	_player.stop()
	_player.play(_animation_name)
	_player.seek(0.0, true)
