## Sends key presses where the character's [KeyMapData] says (decomp/spec/ui-windows.md 27-29, "Keys in play"):
## actions (move, jump, attack, pick up) become the input map's actions, so the movement code keeps reading those;
## menu functions call [member menu_handler]; skill keys report the held skill ([method get_held_skill]), a skill
## that can't be used alone shows "This skill cannot be used by itself." (SP 3949); item keys use the item
## ([member item_handler]); face keys play expression 1-7 once ([member face_handler]), at most every 2 s, and
## still work while the chat edit has the keys if bound to F1-F12. It tracks which bound keys are held, by scan
## code (left and right modifiers apart); the NPC Chat key calls [member npc_chat_handler]. The Sit key calls
## [member sit_handler]. The controller's buttons come through [method run_pad_binding] ([ControllerInput]).
## Esc (the physical key, or a key bound to function 401) first closes a window ([member escape_handler]); only when
## none is open does it run its own binding, and then only a menu function (decomp/spec/ui.md "Esc").
class_name KeyRouter
extends Node

## New settings arrived, or the active preset changed.
signal settings_changed

## Faces play at most this often.
const FACE_GAP_MS: int = 2000
## The keys a face still works from while typing: F1-F12.
const FUNCTION_KEYS: Array[int] = [59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 87, 88]
## StringPool 3949.
const NOT_ALONE: String = "This skill cannot be used by itself."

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
## Called with an expression (1-7) when a face key is pressed.
var face_handler: Callable = func(_expression: int) -> void: pass
## Closes the most recently opened window; false when none is open.
var escape_handler: Callable = func() -> bool: return false
## The NPC Chat key was pressed.
var npc_chat_handler: Callable = func() -> void: pass
## The Sit key (function 51).
var sit_handler: Callable = func() -> void: pass
## Called with a system line to show (a refused key).
var message_handler: Callable = func(_text: String) -> void: pass
## The skill a held pad button is bound to (0 for none; [ControllerInput]).
var held_pad_skill: Callable = func() -> int: return 0
## Whether the chat edit has the keys (only faces on F1-F12 fire then).
var typing: Callable = func() -> bool: return false
## While true (chat typing, dead), presses aren't dispatched.
var blocked: Callable = func() -> bool: return false
## While true (chat typing, an NPC dialog), menu-function presses aren't dispatched.
var menus_blocked: Callable = func() -> bool: return false

## Scan codes held now.
var _held: Dictionary[int, bool] = {}
## The action bindings last put in the input map (scan code → action id).
var _applied_actions: Dictionary = {}
var _last_face_ms: int = -FACE_GAP_MS


## Rebuilds the input map's movement, jump, attack and pick-up actions from [member key_map], when their keys
## changed: rebuilding an action releases it, so a key held across a map change would stop counting.
func apply_actions() -> void:
	var wanted: Dictionary = {}
	if key_map != null:
		for scan: int in ScanCodes.KEYS:
			var binding: Array = key_map.get_binding(scan)
			if int(binding[0]) == KeyMapData.Type.ACTION and ACTIONS.has(int(binding[1])):
				wanted[scan] = int(binding[1])
	if wanted == _applied_actions and not _applied_actions.is_empty():
		return
	_applied_actions = wanted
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


## Whether [param key]'s physical key is bound to [param binding_type] [param id] in the active preset.
func is_bound_to(key: InputEventKey, binding_type: int, id: int) -> bool:
	var scan: int = ScanCodes.from_event(key)
	if scan < 0 or key_map == null:
		return false
	var binding: Array = key_map.get_binding(scan)
	return int(binding[0]) == binding_type and int(binding[1]) == id


## The skill whose key is held (the lowest scan code wins; then a held pad button's), 0 for none.
func get_held_skill() -> int:
	if key_map == null:
		return held_pad_skill.call()
	var scans: Array[int] = _held.keys()
	scans.sort()
	for scan: int in scans:
		var binding: Array = key_map.get_binding(scan)
		if int(binding[0]) == KeyMapData.Type.SKILL:
			return int(binding[1])
	return held_pad_skill.call()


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
	# Held keys repeat at the OS key-repeat rate (a held potion key keeps drinking within the item gates; menu and
	# face keys repeat too; ui-windows.md "Keys in play").
	if key == null or not key.pressed or key_map == null:
		return
	var scan: int = ScanCodes.from_event(key)
	if scan < 0:
		return
	var binding: Array = key_map.get_binding(scan)
	var menu: bool = int(binding[0]) == KeyMapData.Type.MENU
	if (scan == ScanCodes.ESCAPE or menu and int(binding[1]) == KeyMapData.MENU_ESCAPE) and not typing.call():
		if escape_handler.call():
			get_viewport().set_input_as_handled()
			return
		if not menu:
			return
	if _run(binding, scan):
		get_viewport().set_input_as_handled()


## Runs a controller button's [param binding] (a pad press or repeat) like a key's; its actions (move, jump,
## attack, pick up) are held by the [ControllerInput] itself. True when it was used.
func run_pad_binding(binding: Array) -> bool:
	return _run(binding, -1)


## Runs [param binding] of key [param scan] (−1 for a pad button): true when the key was used.
func _run(binding: Array, scan: int) -> bool:
	var menu: bool = int(binding[0]) == KeyMapData.Type.MENU
	var face: bool = int(binding[0]) == KeyMapData.Type.FACE
	# Menu keys only stop for the chat edit or a modal dialog; death doesn't block them (CW's menu dispatch has no
	# dead check, ui-windows.md "Menu functions").
	var stopped: bool = menus_blocked.call() if menu else blocked.call()
	if stopped and not (face and typing.call() and scan in FUNCTION_KEYS):
		return false
	match int(binding[0]):
		KeyMapData.Type.FACE:
			var now: int = Time.get_ticks_msec()
			if now - _last_face_ms >= FACE_GAP_MS:
				_last_face_ms = now
				face_handler.call(int(binding[1]) - KeyMapData.FIRST_FACE + 1)
			return true
		KeyMapData.Type.SKILL:
			if not KeyDrag.is_bindable_skill(int(binding[1])):
				message_handler.call(NOT_ALONE)
		KeyMapData.Type.MENU:
			menu_handler.call(int(binding[1]))
			return true
		KeyMapData.Type.ITEM:
			item_handler.call(int(binding[1]))
			return true
		KeyMapData.Type.ACTION:
			if int(binding[1]) == KeyMapData.ACTION_NPC_CHAT:
				npc_chat_handler.call()
				return true
			elif int(binding[1]) == KeyMapData.ACTION_SIT:
				sit_handler.call()
				return true
	return false
