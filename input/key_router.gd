## Sends key presses where the character's [KeyMapData] says (decomp/spec/ui-windows.md 27-29): actions (move,
## jump, attack, pick up) become the input map's actions, so the movement code keeps reading those; menu functions
## call [member menu_handler]; skill keys report the held skill ([method get_held_skill]); item keys use the item
## ([member item_handler]). It tracks which bound keys are held, by scan code (left and right modifiers apart).
## Not wired yet: faces (F1-F7), Sit and NPC Chat (no clone feature), the controller map.
class_name KeyRouter
extends Node

## New settings arrived, or the active preset changed.
signal settings_changed

## The input map's action for each action id (type 5).
const ACTIONS: Dictionary[int, StringName] = {
	KeyMapData.ACTION_LEFT: &"move_left", KeyMapData.ACTION_RIGHT: &"move_right",
	KeyMapData.ACTION_UP: &"move_up", KeyMapData.ACTION_DOWN: &"move_down",
	KeyMapData.ACTION_JUMP: &"jump", KeyMapData.ACTION_ATTACK: &"attack", KeyMapData.ACTION_PICK_UP: &"pick_up",
}

## The character's key settings; play reads the active preset ([member key_map]).
var settings: KeySettingsData:
	set(value):
		settings = value
		apply_actions()
		settings_changed.emit()
var key_map: KeyMapData:
	get:
		return settings.get_active() if settings != null else null
## Called with a menu function id (type 4) when its key is pressed.
var menu_handler: Callable = func(_id: int) -> void: pass
## Called with an item id (type 2) when its key is pressed.
var item_handler: Callable = func(_id: int) -> void: pass
## While true (chat typing, dead), presses aren't dispatched.
var blocked: Callable = func() -> bool: return false

## Scan codes held now.
var _held: Dictionary[int, bool] = {}


## Rebuilds the input map's movement, jump, attack and pick-up actions from [member key_map].
func apply_actions() -> void:
	for action: StringName in ACTIONS.values():
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action)
	if key_map == null:
		return
	for scan: int in ScanCodes.KEYS:
		var binding: Array = key_map.get_binding(scan)
		if int(binding[0]) != KeyMapData.Type.ACTION or not ACTIONS.has(int(binding[1])):
			continue
		InputMap.action_add_event(ACTIONS[int(binding[1])], ScanCodes.to_event(scan))


## Makes preset [param preset] the active one (the server's answer to a preset select).
func select_preset(preset: int) -> void:
	if settings == null:
		return
	settings.active = preset
	apply_actions()
	settings_changed.emit()


## The skill whose key is held (the lowest scan code wins), 0 for none.
func get_held_skill() -> int:
	if key_map == null:
		return 0
	var scans: Array[int] = _held.keys()
	scans.sort()
	for scan: int in scans:
		var binding: Array = key_map.get_binding(scan)
		if int(binding[0]) == KeyMapData.Type.SKILL:
			return int(binding[1])
	return 0


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.echo:
		return
	var scan: int = ScanCodes.from_event(key)
	if scan < 0:
		return
	if key.pressed:
		_held[scan] = true
	else:
		_held.erase(scan)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key_map == null or blocked.call():
		return
	var scan: int = ScanCodes.from_event(key)
	if scan < 0:
		return
	var binding: Array = key_map.get_binding(scan)
	match int(binding[0]):
		KeyMapData.Type.MENU:
			menu_handler.call(int(binding[1]))
			get_viewport().set_input_as_handled()
		KeyMapData.Type.ITEM:
			item_handler.call(int(binding[1]))
			get_viewport().set_input_as_handled()
