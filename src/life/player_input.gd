## The local character's keys ([Player]): the held directions, and the attack and skill keys pressed since the last
## tick, which [method Player.tick] takes once.
class_name PlayerInput
extends RefCounted

## The held keys a Truth Booth field ignores (moving, portals with Up, attacking).
const FROZEN_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]
## The Windows key-repeat delay: a key another control used starts acting at its first repeat.
const KEY_REPEAT_DELAY_MS: int = 500

## While the chat input has the keyboard, the character reads no keys.
var keys_blocked: bool = false
## On a field of type 218 (the Truth Booth, field.md "Field types"): no moving, jumping, attacking, skills, portals or
## pickups; items and NPCs still work.
var frozen_field: bool = false

var _player: Player
## An attack key press or repeat since the last tick, and the skill one asked for (0 for none): the tick tries
## them once, and a try the character can't make yet is dropped (ui-windows.md "Keys in play").
var _attack_requested: bool = false
var _requested_skill: int = 0
## Held actions ignored until a field time (a press that closed the chat box; [method hold_off]).
var _held_off: Dictionary[StringName, int] = { }


func _init(player: Player) -> void:
	_player = player


## Whether [param action] is held and counts: not on a frozen field for the moves, not while the keys are blocked,
## and not before a [method hold_off] ends.
func is_held(action: StringName) -> bool:
	if frozen_field and FROZEN_ACTIONS.has(action):
		return false
	if not keys_blocked and Input.is_action_pressed(action):
		if not _held_off.has(action):
			return true
		if _player.field_time_ms >= _held_off[action]:
			_held_off.erase(action)
			return true
		return false
	_held_off.erase(action)
	return false


## Ignores [param action] while held until [constant KEY_REPEAT_DELAY_MS] from now (a press another control used).
func hold_off(action: StringName) -> void:
	_held_off[action] = _player.field_time_ms + KEY_REPEAT_DELAY_MS


## The attack key was pressed or repeated: the next tick attacks if it can.
func request_attack() -> void:
	_attack_requested = true


## Skill [param skill]'s key was pressed or repeated: the next tick uses it if it can.
func request_skill(skill: int) -> void:
	_requested_skill = skill


## Takes the attack request: true when the attack key asked since the last tick and the keys aren't blocked or
## frozen.
func take_attack_request() -> bool:
	var attack: bool = _attack_requested and not keys_blocked and not frozen_field
	_attack_requested = false
	return attack


## Takes the skill request: the skill id asked for since the last tick, 0 for none.
func take_skill_request() -> int:
	var skill: int = _requested_skill
	_requested_skill = 0
	return skill
