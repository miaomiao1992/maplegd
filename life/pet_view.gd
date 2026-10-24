## A summoned pet in the field (decomp/spec/pets.md): its actions (frames without a delay last 180 ms), the pet equip
## drawn over it in the same action, and its name tag (UI/NameTag.img/pet/<style>). It moves with a
## [PetMovementController] (the local character's pet) or plays back the relayed path (another player's). The art
## faces left; facing right mirrors the body, not the tag. A reaction ([method play_reaction]) plays its action
## once, then the pet goes back to the action its movement picks. It draws right behind its owner (pets.md "Pets
## Back" default assumed).
class_name PetView
extends FieldObject

## The action names by move action (pets.md; "hang" on ladders and ropes).
const MOVE_ACTIONS: Dictionary[int, StringName] = {MoveAction.WALK: &"move", MoveAction.STAND: &"stand0",
	MoveAction.JUMP: &"jump", MoveAction.LADDER: &"hang", MoveAction.ROPE: &"hang", MoveAction.ALERT: &"stand0",
	MoveAction.PRONE: &"stand0", MoveAction.FLY: &"fly"}
const DEFAULT_ACTION: StringName = &"stand0"
## The name tag style (UI/NameTag.img/pet/<n>) when the pet's info has no "nameTag" (assumed).
const DEFAULT_TAG_STYLE: int = 3

var pet_id: int = 0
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
	view.pet_id = new_pet_id
	view.data = Assets.pet(new_pet_id)
	view.name = "Pet"
	view.movement = new_movement
	view._body = Node2D.new()
	view._body.name = "Body"
	view.add_child(view._body)
	view._body.add_child(view._sprite)
	view._body.add_child(view._equip_sprite)
	view._sprite.finished.connect(view._on_once_finished)
	view.name_tag = NameTag.new()
	view.name_tag.style_prefix = "pet/"
	view.name_tag.style = int(view.data.info.get("nameTag", DEFAULT_TAG_STYLE)) if view.data != null \
			else DEFAULT_TAG_STYLE
	view.add_child(view.name_tag)
	view.set_pet_name(new_name)
	view.set_equip(new_equip_id)
	view._track(new_movement)
	view._show(DEFAULT_ACTION)
	return view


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


## The height of the shown frame above the feet (for the balloon).
func get_frame_top() -> int:
	var frame: SpriteData = _sprite.get_current_frame()
	return frame.origin.y if frame != null else 40


## One logic tick: the action follows the movement unless a reaction plays.
func tick(_elapsed_ms: int) -> void:
	_body.scale.x = 1.0 if is_facing_left() else -1.0
	if _once.is_empty():
		var action: StringName = MOVE_ACTIONS.get(MoveAction.get_action(movement.move_action), DEFAULT_ACTION)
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
	var actions: Dictionary = equip.pets.get(pet_id, {}) if equip != null else {}
	_equip_sprite.visible = actions.has(_action)
	_equip_sprite.looping = _sprite.looping
	_equip_sprite.animation = actions.get(_action) if actions.has(_action) else null


func _on_once_finished() -> void:
	if _once.is_empty():
		return
	_once = &""
	_action = &""
