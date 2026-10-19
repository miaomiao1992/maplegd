## Draws a character from its body, head, face, hair and equipment parts.
##
## Parts are aligned through their WZ "map" points: the body's origin is the character's feet, and every
## other sprite is placed so that its first map point already known (navel, neck, hand, brow, ...) lands
## on the same point of the parts placed before it. Draw order follows the zmap layer order. Sprites face
## left; the node is mirrored when facing right.
##
## A body frame can stand for a frame of another action (its "action" and "frame"; Classic World builds 25
## skill actions such as alert2, savage and rushO this way): every part then draws that frame, for the
## redirecting frame's delay, moved by its "move" and turned by its "rotate" (degrees) about the feet.
class_name Avatar
extends Node2D

## A one-time action (an attack) reached [param index] of [param once_action] (0 when it starts).
signal once_frame_reached(once_action: StringName, index: int)

## Move-action to body-action names. Standing and walking take the weapon's own ([method set_parts]).
const ACTION_NAMES: Dictionary = {
	MoveAction.WALK: &"walk1",
	MoveAction.STAND: &"stand1",
	MoveAction.JUMP: &"jump",
	MoveAction.ALERT: &"alert",
	MoveAction.PRONE: &"prone",
	MoveAction.FLY: &"fly",
	MoveAction.LADDER: &"ladder",
	MoveAction.ROPE: &"rope",
	MoveAction.DEAD: &"dead",
}
## Climbing actions: their frames only advance while moving and they are never mirrored.
const CLIMBING_ACTIONS: Array[StringName] = [&"ladder", &"rope"]
## Actions that play back and forth (0, 1, 2, 1, 0, ...) instead of looping: flagged "zigzag" in the client's
## action table (built by 0x4A38E7; the frame list is mirrored when loaded, 0x406ABD).
const PINGPONG_ACTIONS: Array[StringName] = [&"stand1", &"stand2", &"alert", &"ghoststand"]
## Ear sprites of newer clients' heads, one per ear shape (human, elf, Mercedes, Flora); older heads draw the
## ear as part of the head. Only the avatar's [member ear] is drawn.
const EAR_SPRITES: Array[StringName] = [&"humanEar", &"ear", &"lefEar", &"highlefEar"]

## Body first, then head; face, hair and equipment in any order.
var parts: Array[AvatarPartData] = []
var layers: AvatarLayerData
var action: StringName = &"stand1"
## The body frame shown, and the face's expression (animated on its own).
var frame_index: int = 0
var face_expression := FaceExpression.new()
## Which of [constant EAR_SPRITES] the head shows (classic characters only have human ears).
var ear: StringName = &"humanEar"
## The standing and walking actions: "stand<n>" and "walk<n>" by the weapon's "stand" and "walk" info (2 for
## most two-handed weapons), else stand1 and walk1.
var stand_action: StringName = &"stand1"
var walk_action: StringName = &"walk1"

## Position in the action's frame order (back and forth for [constant PINGPONG_ACTIONS]).
var _step: int = 0
var _elapsed_ms: float = 0.0
## The face part, or null.
var _face: AvatarPartData
## True while a one-time action (an attack) plays; move actions don't replace it until it ends.
var _playing_once: bool = false
## Walking frames last 100 × delay / this (Classic World: the speed stat + 20, at least 70; 100 leaves them
## as they are).
var walk_delay_speed: int = 100
## Frame delays of the current action are scaled by this (attack speed).
var _delay_scale: float = 1.0
## Sprites of the current frame as [code][priority, texture, top_left][/code], sorted back to front.
var _draw_list: Array = []
## The current body frame's "move" offset and "rotate" angle (degrees), applied to the whole character.
var _frame_move := Vector2i.ZERO
var _frame_rotate: float = 0.0


func _draw() -> void:
	draw_set_transform(Vector2(_frame_move), deg_to_rad(_frame_rotate))
	for entry: Array in _draw_list:
		draw_texture(entry[1], entry[2])


## How far the current frame reaches above the character's feet (the composed image's origin height, as the
## client measures it for damage numbers, 0x4519AA).
func get_height() -> int:
	var top: float = 0.0
	for entry: Array in _draw_list:
		top = minf(top, (entry[2] as Vector2).y)
	return int(-top)


## Sets the parts to draw and rebuilds the current frame. A weapon picks the standing and walking actions
## ([member stand_action], [member walk_action]) when the body has them.
func set_parts(new_parts: Array[AvatarPartData], new_layers: AvatarLayerData) -> void:
	parts = new_parts
	layers = new_layers
	_face = null
	stand_action = &"stand1"
	walk_action = &"walk1"
	for part: AvatarPartData in parts:
		if _is_face(part):
			_face = part
		elif _is_weapon(part):
			stand_action = _body_action("stand%d" % int(part.info.get("stand", 1)), stand_action)
			walk_action = _body_action("walk%d" % int(part.info.get("walk", 1)), walk_action)
	_rebuild()


## Shows expression [param expression] (a [FaceExpression] number, e.g. [constant FaceExpression.HIT]) for
## [param duration_ms] (0x451CF6).
func set_expression(expression: int, duration_ms: int) -> void:
	face_expression.set_expression(expression, duration_ms, _face)
	_rebuild()


## Switches to [param new_action] (restarting it when it changes) and mirrors for [param facing_left].
## Climbing poses show the back and are never mirrored, like in the client.
func show_action(new_action: StringName, facing_left: bool) -> void:
	scale.x = 1.0 if facing_left or new_action in CLIMBING_ACTIONS else -1.0
	if new_action == action:
		return
	action = new_action
	frame_index = 0
	_step = 0
	_elapsed_ms = 0.0
	_rebuild()


## Shows the avatar action that matches a packed move-action code, unless a one-time action is playing.
func show_move_action(move_action: int) -> void:
	if _playing_once:
		return
	var move: int = MoveAction.get_action(move_action)
	var shown: StringName = ACTION_NAMES.get(move, stand_action)
	if move == MoveAction.STAND:
		shown = stand_action
	elif move == MoveAction.WALK:
		shown = walk_action
	show_action(shown, MoveAction.is_facing_left(move_action))


## Plays [param once_action] once from its first frame, facing [param facing_left], with every frame delay
## scaled by [param delay_scale] (attack speed); move actions take over again after its last frame.
func play_once(once_action: StringName, facing_left: bool, delay_scale: float = 1.0) -> void:
	action = &""
	show_action(once_action, facing_left)
	_playing_once = true
	_delay_scale = delay_scale
	once_frame_reached.emit(once_action, 0)


## Returns true while a one-time action plays.
func is_playing_once() -> bool:
	return _playing_once


## Returns how long the frames of [param of_action] last at [param delay_scale], in ms.
func get_action_duration(of_action: StringName, delay_scale: float = 1.0) -> int:
	var total: int = 0
	for frame: AvatarFrameData in (parts[0].get_frames(of_action) if not parts.is_empty() else []):
		total += _scaled_delay(frame, delay_scale)
	return total


## Advances the body and face animations by [param milliseconds]; [param moving] gates climbing animations.
func advance(milliseconds: float, moving: bool = true) -> void:
	var face_changed: bool = face_expression.advance(int(milliseconds), _face)
	if _advance_body(milliseconds, moving) or face_changed:
		_rebuild()


## Steps the body frames; returns true when the shown frame changed. A one-time action ends after its last
## frame (the move action takes over on the next [method show_move_action]).
func _advance_body(milliseconds: float, moving: bool) -> bool:
	if action in CLIMBING_ACTIONS and not moving:
		return false
	var frames: Array = _body_frames()
	if frames.size() < 2 and not _playing_once:
		return false
	var steps: int = get_step_count(action, frames.size())
	_elapsed_ms += milliseconds
	var changed: bool = false
	while not frames.is_empty() and _elapsed_ms >= _frame_delay(frames[frame_index]):
		_elapsed_ms -= _frame_delay(frames[frame_index])
		if _playing_once and _step == steps - 1:
			_playing_once = false
			_delay_scale = 1.0
			_elapsed_ms = 0.0
			return false
		_step = (_step + 1) % steps
		frame_index = get_step_frame(_step, frames.size())
		changed = true
		if _playing_once:
			once_frame_reached.emit(action, frame_index)
	return changed


## How many frames [param of_action] steps through per cycle when it has [param frame_count] frames: back and
## forth (without repeating the ends) for [constant PINGPONG_ACTIONS].
static func get_step_count(of_action: StringName, frame_count: int) -> int:
	return 2 * frame_count - 2 if of_action in PINGPONG_ACTIONS and frame_count > 2 else frame_count


## The frame shown at [param step] of a cycle over [param frame_count] frames (steps past the last frame
## come back down).
static func get_step_frame(step: int, frame_count: int) -> int:
	return step if step < frame_count else 2 * frame_count - 2 - step


## How long [param frame] of the current action lasts: walking frames by [member walk_delay_speed], others by
## the attack speed's scale.
func _frame_delay(frame: AvatarFrameData) -> int:
	if action == walk_action and not _playing_once and walk_delay_speed != 100:
		@warning_ignore("integer_division")
		return maxi(100 * absi(frame.delay) / walk_delay_speed, 1)
	return _scaled_delay(frame, _delay_scale)


## A frame's delay at [param delay_scale]. Some redirect frames have negative delays; their length is taken
## as the magnitude (what the sign means isn't traced).
static func _scaled_delay(frame: AvatarFrameData, delay_scale: float) -> int:
	return maxi(int(absi(frame.delay) * delay_scale), 1)


func _body_frames() -> Array:
	return parts[0].get_frames(action) if not parts.is_empty() else []


func _rebuild() -> void:
	_draw_list.clear()
	var anchors: Dictionary = {}
	var show_face: bool = true
	var shown_action: StringName = action
	var shown_index: int = frame_index
	var body_frame: AvatarFrameData = parts[0].get_frame(action, frame_index) if not parts.is_empty() else null
	_frame_move = Vector2i.ZERO
	_frame_rotate = 0.0
	if body_frame != null:
		_frame_move = body_frame.get_property("move", Vector2i.ZERO)
		_frame_rotate = float(body_frame.get_property("rotate", 0))
		if body_frame.properties.has("action"):
			shown_action = StringName(body_frame.get_property("action"))
			shown_index = int(body_frame.get_property("frame", 0))
			body_frame = parts[0].get_frame(shown_action, shown_index)
	if body_frame != null:
		show_face = int(body_frame.get_property("face", 1)) != 0
	for part: AvatarPartData in parts:
		var frame: AvatarFrameData = _frame_of(part, shown_action, shown_index)
		if frame == null:
			continue
		if _is_face(part) and not show_face:
			continue
		var sprites: Array[AvatarSpriteData] = frame.sprites.duplicate()
		# The body sprite defines the character's anchor points, so it must be placed first.
		sprites.sort_custom(func(a: AvatarSpriteData, b: AvatarSpriteData) -> bool:
				return a.part_name == &"body" and b.part_name != &"body")
		for sprite: AvatarSpriteData in sprites:
			if sprite.part_name in EAR_SPRITES and sprite.part_name != ear:
				continue
			_place(sprite, anchors)
	_draw_list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	queue_redraw()


## The frame [param part] draws for frame [param index] of [param of_action] (the body's, redirects resolved).
func _frame_of(part: AvatarPartData, of_action: StringName, index: int) -> AvatarFrameData:
	if _is_face(part):
		var face_frame: AvatarFrameData = part.get_frame(face_expression.get_action_name(),
				face_expression.frame_index)
		return face_frame if face_frame != null else part.get_frame(FaceExpression.FALLBACK_NAME, 0)
	var frames: Array = part.get_frames(of_action)
	if frames.is_empty():
		return null
	return frames[mini(index, frames.size() - 1)] as AvatarFrameData


func _is_face(part: AvatarPartData) -> bool:
	return part.id >= 20000 and part.id < 30000


## Weapons are items 130xxxx to 17xxxxx (one- and two-handed, ranged, and the rest).
func _is_weapon(part: AvatarPartData) -> bool:
	return part.id >= 1300000 and part.id < 1800000


## [param wanted] when the body has that action, else [param fallback].
func _body_action(wanted: String, fallback: StringName) -> StringName:
	return StringName(wanted) if not parts.is_empty() and not parts[0].get_frames(StringName(wanted)).is_empty() \
			else fallback


func _place(sprite: AvatarSpriteData, anchors: Dictionary) -> void:
	var origin_position := Vector2i.ZERO
	if not anchors.is_empty():
		for point: String in sprite.map_points:
			if anchors.has(point):
				origin_position = anchors[point] - sprite.map_points[point]
				break
	for point: String in sprite.map_points:
		if not anchors.has(point):
			anchors[point] = origin_position + sprite.map_points[point]
	var priority: int = layers.get_priority(sprite.layer) if layers != null else 0
	_draw_list.append([priority, sprite.texture, Vector2(origin_position - sprite.origin)])
