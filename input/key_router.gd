## Sends key presses where the character's [KeyMapData] says (decomp/spec/ui-windows.md 27-29, "Keys in play"):
## the moves become the input map's actions, held while their keys are (the movement code reads those); jump,
## attack and pick up call [member action_handler]; menu functions call [member menu_handler]; skill keys call
## [member skill_handler], a skill that can't be used alone shows "This skill cannot be used by itself." (SP 3949);
## item keys use the item ([member item_handler]); face keys play expression 1-7 once ([member face_handler]), at
## most every 2 s, and still work while the chat edit has the keys if bound to F1-F12. The NPC Chat key calls
## [member npc_chat_handler]. The Sit key calls [member sit_handler]. The controller's buttons come through
## [method run_pad_binding] ([ControllerInput]).
## Held keys repeat by the client's own generator, not the OS's: only the most recently pressed key, first after
## [constant REPEAT_DELAY_MS] then every [constant REPEAT_MS]; a new press takes the repeat over, and letting go of
## the repeating key stops it (no fallback to another held key). A repeat runs like a fresh press, so a held attack
## or skill key retries, and a held jump key jumps again once landed.
## Esc (the physical key, or a key bound to function 401) first closes a window ([member escape_handler]); only when
## none is open does it run its own binding, and then only a menu function (decomp/spec/ui.md "Esc").
class_name KeyRouter
extends Node

## New settings arrived, or the active preset changed.
signal settings_changed

## Every router is in this group (the debug keys leave the keys they bind alone).
const GROUP: StringName = &"key_routers"
## Faces play at most this often.
const FACE_GAP_MS: int = 2000
## The keys a face still works from while typing: F1-F12.
const FUNCTION_KEYS: Array[int] = [59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 87, 88]
## StringPool 3949.
const NOT_ALONE: String = "This skill cannot be used by itself."
## The repeat delay and interval: CW's clamp(250 × (delay + 1), 250, 1000) and clamp(400 − 12 × speed, 33, 400) of
## Windows' keyboard settings, at their defaults (M: the clone doesn't read the OS settings).
const REPEAT_DELAY_MS: int = 500
const REPEAT_MS: int = 33
## The actions [member action_handler] takes (the moves stay held input-map actions).
const PRESS_ACTIONS: Array[int] = [KeyMapData.ACTION_JUMP, KeyMapData.ACTION_ATTACK, KeyMapData.ACTION_PICK_UP]

## The input map's action for each action id (type 5): the field reads only the moves from it (jump, attack and
## pick up go through [member action_handler]); the Cash Shop's preview reads them all.
const ACTIONS: Dictionary[int, StringName] = {
	KeyMapData.ACTION_LEFT: &"move_left",
	KeyMapData.ACTION_RIGHT: &"move_right",
	KeyMapData.ACTION_UP: &"move_up",
	KeyMapData.ACTION_DOWN: &"move_down",
	KeyMapData.ACTION_JUMP: &"jump",
	KeyMapData.ACTION_ATTACK: &"attack",
	KeyMapData.ACTION_PICK_UP: &"pick_up",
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
## Called with jump's, attack's or pick up's action id on a press or a repeat ([param repeat]).
var action_handler: Callable = func(_id: int, _repeat: bool) -> void:
	pass
## Called with a skill id on its key's press or repeat.
var skill_handler: Callable = func(_skill: int) -> void:
	pass
## Called with a menu function id (type 4) when its key is pressed.
var menu_handler: Callable = func(_id: int) -> void:
	pass
## Called with an item id (type 2) when its key is pressed.
var item_handler: Callable = func(_id: int) -> void:
	pass
## Called with an expression (1-7) when a face key is pressed.
var face_handler: Callable = func(_expression: int) -> void:
	pass
## Closes the most recently opened window; false when none is open.
var escape_handler: Callable = func() -> bool:
	return false
## The NPC Chat key was pressed.
var npc_chat_handler: Callable = func() -> void:
	pass
## The Sit key (function 51).
var sit_handler: Callable = func() -> void:
	pass
## Called with a system line to show (a refused key).
var message_handler: Callable = func(_text: String) -> void:
	pass
## Whether the chat edit has the keys (only faces on F1-F12 fire then).
var typing: Callable = func() -> bool:
	return false
## While true (chat typing, dead), presses aren't dispatched.
var blocked: Callable = func() -> bool:
	return false
## While true (chat typing, an NPC dialog), menu-function presses aren't dispatched.
var menus_blocked: Callable = func() -> bool:
	return false
## While true (Picture Mode), item keys and NPC Chat do nothing.
var quiet: Callable = func() -> bool:
	return false

## The key repeating now (−1 for none) and when it next repeats.
var _repeat_scan: int = -1
var _repeat_at_ms: int = 0
## The action bindings last put in the input map (scan code → action id).
var _applied_actions: Dictionary = { }
var _last_face_ms: int = -FACE_GAP_MS


func _init() -> void:
	add_to_group(GROUP)


## Rebuilds the input map's movement, jump, attack and pick-up actions from [member key_map], when their keys
## changed: rebuilding an action releases it, so a key held across a map change would stop counting.
func apply_actions() -> void:
	var wanted: Dictionary = { }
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


## Whether the active preset binds [param key]'s physical key to anything.
func is_key_bound(key: InputEventKey) -> bool:
	var scan: int = ScanCodes.from_event(key)
	if scan < 0 or key_map == null:
		return false
	return int(key_map.get_binding(scan)[0]) != KeyMapData.Type.NONE


## The key repeating now, −1 for none.
func get_repeating_key() -> int:
	return _repeat_scan


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_repeat_scan = -1


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.echo or key.device == ControllerInput.SYNTHETIC_DEVICE:
		return
	var scan: int = ScanCodes.from_event(key)
	if key.pressed:
		# Any new press ends the repeat; one the game takes starts its own (_unhandled_key_input).
		_repeat_scan = -1
	elif scan == _repeat_scan:
		_repeat_scan = -1


func _process(_delta: float) -> void:
	if _repeat_scan < 0:
		return
	var now: int = Time.get_ticks_msec()
	if now < _repeat_at_ms:
		return
	_repeat_at_ms = now + REPEAT_MS
	# A text box with the focus takes the keys (it repeats them itself).
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	_dispatch(_repeat_scan, true)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key_map == null:
		return
	if not key.pressed:
		_run_key_up(key)
		return
	# The OS's own repeats are ignored: the generator above makes them (ui-windows.md "Keys in play").
	if key.echo:
		get_viewport().set_input_as_handled()
		return
	var scan: int = ScanCodes.from_event(key)
	if scan < 0:
		return
	if key.device != ControllerInput.SYNTHETIC_DEVICE:
		_repeat_scan = scan
		_repeat_at_ms = Time.get_ticks_msec() + REPEAT_DELAY_MS
	if _dispatch(scan, false):
		get_viewport().set_input_as_handled()


## The chat-target functions act when their key is let go.
func _run_key_up(key: InputEventKey) -> void:
	var scan: int = ScanCodes.from_event(key)
	if scan < 0:
		return
	var binding: Array = key_map.get_binding(scan)
	if (
		int(binding[0]) == KeyMapData.Type.MENU
		and int(binding[1]) in KeyMapData.KEY_UP_MENUS and not menus_blocked.call()
	):
		menu_handler.call(int(binding[1]))
		get_viewport().set_input_as_handled()


## Runs key [param scan]'s binding, Esc closing a window first; true when it was used.
func _dispatch(scan: int, repeat: bool) -> bool:
	if key_map == null:
		return false
	var binding: Array = key_map.get_binding(scan)
	var menu: bool = int(binding[0]) == KeyMapData.Type.MENU
	if (scan == ScanCodes.ESCAPE or menu and int(binding[1]) == KeyMapData.MENU_ESCAPE) and not typing.call():
		if escape_handler.call():
			return true
		if not menu:
			return false
	return _run(binding, scan, repeat)


## Runs a controller button's [param binding] (a press, or a [param repeat]) like a key's; its moves are held by
## the [ControllerInput] itself. True when it was used.
func run_pad_binding(binding: Array, repeat: bool = false) -> bool:
	return _run(binding, -1, repeat)


## A controller button's [param binding] went up: the chat-target functions act then, as a key's do.
func run_pad_key_up(binding: Array) -> void:
	if (
		int(binding[0]) == KeyMapData.Type.MENU
		and int(binding[1]) in KeyMapData.KEY_UP_MENUS and not menus_blocked.call()
	):
		menu_handler.call(int(binding[1]))


## Runs [param binding] of key [param scan] (−1 for a pad button), a press or a [param repeat]: true when the key
## was used.
func _run(binding: Array, scan: int, repeat: bool) -> bool:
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
			else:
				skill_handler.call(int(binding[1]))
			return true
		KeyMapData.Type.MENU:
			# The chat targets wait for key-up (a pad button's too).
			if int(binding[1]) not in KeyMapData.KEY_UP_MENUS:
				menu_handler.call(int(binding[1]))
			return true
		KeyMapData.Type.ITEM:
			if not quiet.call():
				item_handler.call(int(binding[1]))
			return true
		KeyMapData.Type.ACTION:
			if int(binding[1]) in PRESS_ACTIONS:
				action_handler.call(int(binding[1]), repeat)
				return true
			if int(binding[1]) == KeyMapData.ACTION_NPC_CHAT:
				if not quiet.call():
					npc_chat_handler.call()
				return true
			elif int(binding[1]) == KeyMapData.ACTION_SIT:
				sit_handler.call()
				return true
	return false
