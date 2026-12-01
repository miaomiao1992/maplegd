## One placed house furniture (decomp/spec/housing.md 13): its state's animation (the "0" default, or a toggle state
## by name; a "<a>_to_<b>" transition plays once on the way) with its feet at the piece's (x, y), mirrored when
## flipped; storage / crafting furniture draw their NPC's standing frame, the training dummy its mob's (both only in
## edit mode: the real NPC / mob stands there otherwise). [member tint] colors it while it is being placed (white when
## valid, #FF6060 when not).
class_name FurnitureView
extends Node2D

const INVALID_TINT := Color8(0xFF, 0x60, 0x60)

var piece: Dictionary = { }
var item: ItemData
## The toggle state's index in the item's selector.
var state: int = 0
var editing: bool = false:
	set(value):
		editing = value
		queue_redraw()
var tint: Color = Color.WHITE:
	set(value):
		tint = value
		modulate = value
var _animation: SpriteAnimationData
var _queued: SpriteAnimationData
var _frame: int = 0
var _frame_ms: float = 0.0


static func create(new_piece: Dictionary) -> FurnitureView:
	var view := FurnitureView.new()
	view.set_piece(new_piece)
	return view


func set_piece(new_piece: Dictionary) -> void:
	piece = new_piece
	item = Assets.item(int(piece.get("item", 0)))
	position = Vector2(int(piece.get("x", 0)), int(piece.get("y", 0)))
	scale.x = -1.0 if bool(piece.get("flip", false)) else 1.0
	z_index = int(piece.get("z", 0))
	_animation = _get_state_animation(state)
	_frame = 0
	queue_redraw()


## Switches to toggle state [param index], through its transition when the item has one.
func set_state(index: int) -> void:
	var from_name: String = _get_state_name(state)
	var to_name: String = _get_state_name(index)
	state = index
	var states: Dictionary = item.furniture.get("states", { }) if item != null else { }
	var transition: String = "%s_to_%s" % [from_name, to_name]
	_queued = _get_state_animation(index)
	if states.has(transition):
		_animation = states[transition]
	else:
		_animation = _queued
		_queued = null
	_frame = 0
	_frame_ms = 0.0
	queue_redraw()


## The piece's rect in map coordinates: (x − w / 2, y − h, w, h).
func get_rect() -> Rect2:
	var width: float = float(item.info.get("width", 0)) if item != null else 0.0
	var height: float = float(item.info.get("height", 0)) if item != null else 0.0
	return Rect2(position.x - width / 2.0, position.y - height, width, height)


func _get_state_name(index: int) -> String:
	var selector: Array = item.furniture.get("selector", []) if item != null else []
	return str(selector[index]) if index >= 0 and index < selector.size() else "default"


func _get_state_animation(index: int) -> SpriteAnimationData:
	var states: Dictionary = item.furniture.get("states", { }) if item != null else { }
	var state_name: String = _get_state_name(index)
	if states.has(state_name):
		return states[state_name]
	return states.get("0", null)


func _process(delta: float) -> void:
	if _animation == null or _animation.frames.size() <= 1:
		return
	_frame_ms += delta * 1000.0
	var delay: float = maxf(float(_animation.frames[_frame].delay), 1.0)
	if _frame_ms < delay:
		return
	_frame_ms -= delay
	_frame += 1
	if _frame >= _animation.frames.size():
		if _queued != null:
			_animation = _queued
			_queued = null
		_frame = 0
	queue_redraw()


func _draw() -> void:
	if item == null:
		return
	var npc_id: int = int(item.info.get("npcID", 0))
	var mob_id: int = int(item.info.get("mobID", 0))
	if npc_id != 0:
		# Outside edit mode the real NPC stands here instead.
		if not editing:
			return
		var npc: NpcData = Assets.npc(npc_id)
		var stand: SpriteAnimationData = npc.get_animation(Npc.STAND_ANIMATION) if npc != null else null
		if stand != null and not stand.frames.is_empty():
			draw_texture(stand.frames[0].texture, -Vector2(stand.frames[0].origin))
		return
	if mob_id != 0:
		if editing:
			var mob: MobData = Assets.mob(mob_id)
			var mob_stand: SpriteAnimationData = mob.get_animation(&"stand") if mob != null else null
			if mob_stand != null and not mob_stand.frames.is_empty():
				draw_texture(mob_stand.frames[0].texture, -Vector2(mob_stand.frames[0].origin))
		return
	if _animation != null and not _animation.frames.is_empty():
		var frame: SpriteData = _animation.frames[mini(_frame, _animation.frames.size() - 1)]
		draw_texture(frame.texture, -Vector2(frame.origin))
