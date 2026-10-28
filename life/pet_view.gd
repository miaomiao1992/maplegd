## A summoned pet in the field (decomp/spec/pets.md): its actions (frames without a delay last 180 ms), the pet equip
## drawn over it in the same action, and its name tag (pets.md "Drawing": info "nameTag" picks
## UI/NameTag.img/pet/<n>, else the plain box a character's has: live 2026-10-23_18-07-33). It moves with a
## [PetMovementController] (the local character's pet) or plays back the relayed path (another player's). The art
## faces left; facing right mirrors the body, not the tag. A reaction ([method play_reaction]) plays its action
## once, then the pet goes back to the action its movement picks. It draws right behind its owner (pets.md "Pets
## Back" default assumed).
class_name PetView
extends FieldObject

## The action names by move action (pets.md; "hang" on ladders and ropes).
const MOVE_ACTIONS: Dictionary[int, StringName] = {
	MoveAction.WALK: &"move",
	MoveAction.STAND: &"stand0",
	MoveAction.JUMP: &"jump",
	MoveAction.LADDER: &"hang",
	MoveAction.ROPE: &"hang",
	MoveAction.ALERT: &"stand0",
	MoveAction.PRONE: &"stand0",
	MoveAction.FLY: &"fly",
}
const DEFAULT_ACTION: StringName = &"stand0"
## A hungry pet standing still plays this instead of stand0 (pets.md "Hunger" 2a: fullness ≤ 30).
const HUNGRY_ACTION: StringName = &"hungry"
const HUNGRY_FULLNESS: int = 30
const BALLOON_GAP: int = 5

var pet_id: int = 0
## Standing, it shows [constant HUNGRY_ACTION] (the local pet's fullness ≤ [constant HUNGRY_FULLNESS]).
var hungry: bool = false
var pet_name: String = ""
var equip_id: int = 0
var data: PetData
var movement: MovementController
var name_tag: NameTag
## The chat balloon over the pet, or null.
var balloon: Node
var _body: Node2D
var _sprite := SpriteAnimationPlayer.new()
var _equip_sprite := SpriteAnimationPlayer.new()
var _action: StringName = &""
## The reaction playing once (empty: the movement picks the action).
var _once: StringName = &""


## A pet [param new_pet_id] called [param new_name] wearing [param new_equip_id] (0 for none), moved by
## [param new_movement].
static func create(new_pet_id: int, new_name: String, new_equip_id: int, new_movement: MovementController) -> PetView:
	var view := PetView.new()
	view.setup(new_pet_id, new_name, new_equip_id, new_movement)
	return view


## Sets up a new view as pet [param new_pet_id] called [param new_name] wearing [param new_equip_id] (0 for
## none), moved by [param new_movement] (see [method create]).
func setup(new_pet_id: int, new_name: String, new_equip_id: int, new_movement: MovementController) -> void:
	pet_id = new_pet_id
	data = Assets.pet(new_pet_id)
	name = "Pet"
	movement = new_movement
	_body = Node2D.new()
	_body.name = "Body"
	add_child(_body)
	_body.add_child(_sprite)
	_body.add_child(_equip_sprite)
	_sprite.finished.connect(_on_once_finished)
	name_tag = NameTag.new()
	# A pet with info "nameTag" uses UI/NameTag.img/pet/<n> (live: only 5000008-5000010); the rest the plain box.
	if data != null and data.info.has("nameTag"):
		name_tag.style_prefix = "pet/"
		name_tag.style = int(data.info["nameTag"])
	add_child(name_tag)
	set_pet_name(new_name)
	set_equip(new_equip_id)
	_track(new_movement)
	_show(DEFAULT_ACTION)


func set_pet_name(new_name: String) -> void:
	pet_name = new_name
	name_tag.lines = [[pet_name, NameTag.CHARACTER_NAME_STYLE]]


## Wears pet equip [param new_equip_id] (0 takes it off; one that doesn't fit this pet isn't drawn).
func set_equip(new_equip_id: int) -> void:
	equip_id = new_equip_id
	_show_equip()


## Whether the pet faces left.
func is_facing_left() -> bool:
	return MoveAction.is_facing_left(movement.move_action)


## Plays [param action] once (a command's or food's reaction), then back to moving.
func play_reaction(action: StringName) -> void:
	if data == null or not data.animations.has(action):
		return
	_once = action
	_show(action, false)


## The shown frame's box around the feet (mirrored when facing right).
func get_frame_rect() -> Rect2:
	var frame: SpriteData = _sprite.get_current_frame()
	if frame == null:
		return Rect2()
	var box := Rect2(-Vector2(frame.origin), frame.texture.get_size())
	if not is_facing_left():
		box.position.x = -box.end.x
	return box


## How far above the feet the balloon's bottom sits: 5 px over the top of the shown frame (origin y + 5;
## pets.md "Drawing").
func get_balloon_height() -> int:
	var frame: SpriteData = _sprite.get_current_frame()
	return (frame.origin.y if frame != null else 40) + BALLOON_GAP


## One logic tick: the action follows the movement unless a reaction plays.
func tick(_elapsed_ms: int) -> void:
	_body.scale.x = 1.0 if is_facing_left() else -1.0
	if _once.is_empty():
		var move: int = MoveAction.get_action(movement.move_action)
		var action: StringName = MOVE_ACTIONS.get(move, DEFAULT_ACTION)
		if hungry and move == MoveAction.STAND and data != null and data.animations.has(HUNGRY_ACTION):
			action = HUNGRY_ACTION
		if data != null and not data.animations.has(action):
			action = DEFAULT_ACTION
		if action != _action:
			_show(action)
	_sync_after_tick()


func _show(action: StringName, looping: bool = true) -> void:
	_action = action
	_sprite.looping = looping
	_sprite.animation = data.animations.get(action) if data != null else null
	_show_equip()


func _show_equip() -> void:
	var equip: PetEquipData = Assets.pet_equip(equip_id) if equip_id != 0 else null
	var actions: Dictionary = equip.pets.get(pet_id, { }) if equip != null else { }
	_equip_sprite.visible = actions.has(_action)
	_equip_sprite.looping = _sprite.looping
	_equip_sprite.animation = actions.get(_action) if actions.has(_action) else null


func _on_once_finished() -> void:
	if _once.is_empty():
		return
	_once = &""
	_action = &""
