## The game controller (decomp/spec/ui.md "Controller"; the Options window's controller tab): any pad Godot maps to
## its standard layout (CW reads only Xbox-style and DualShock / DualSense pads; the clone takes any). Off unless
## Enable Controller Support is on.
## - The buttons (A, B, X, Y, LB, RB, the D-pad, Menu, View) run the controller map's bindings
##   ([member KeySettingsData.controller]) like keys, each button auto-repeating on its own after 500 ms every
##   33 ms (jump and attack too: plain repeats); a move is held while its button is.
## - LT / RT (past 0.5) switch A / B / X / Y and the D-pad to their layer's bindings while held (or toggled, with
##   Toggle Trigger Quickslots); both held, the last pressed wins; a layer change lets go of the held buttons.
## - The left stick always moves (past ±0.5); the right stick moves the cursor, by stick × 48 × sensitivity / 100 ×
##   a ramp from 0.15 to 1 over 800 ms, a frame at 60 fps. Over the chat log's resize band its Y sends wheel notches
##   (down = wheel down), over a slider its X sends Shift+wheel notches (right = wheel down): each axis past ±0.5
##   adds axis × 0.15 × the ramp a poll, a notch per whole 1.0, reset back inside ±0.5; the other axis still moves.
## - Confirm (X) over a window or an NPC, or while holding an item, clicks at the cursor (a double click within
##   500 ms), else it confirms the open dialog (Enter); Cancel (B) over a filled item slot right-clicks, else it's Esc. With a window
##   open, LB / RB cycle its tabs.
## - Controller mode ([member controller_mode]): on once a pad button or stick is used, off at a keyboard key.
## - The pad's family ([method get_family], from its name) names the triggers on the quick slot (a clone-only
##   addition: CW always shows LT / RT).
class_name ControllerInput
extends Node

## The pad families whose trigger names differ.
enum PadFamily {
	XBOX,
	PLAYSTATION,
	SWITCH,
	JOY_CON,
}

## Controller mode turned on or off (the quick slot's cross style, the controller cursor and quest icons follow).
signal mode_changed(on: bool)
## The trigger layer changed (0, [constant KeyMapData.PAD_LT_LAYER] or [constant KeyMapData.PAD_RT_LAYER]).
signal layer_changed(layer: int)

## Each family's trigger names (LT / RT layers), as printed on its pad.
const TRIGGER_NAMES: Dictionary[PadFamily, Array] = {
	PadFamily.XBOX: ["LT", "RT"],
	PadFamily.PLAYSTATION: ["L2", "R2"],
	PadFamily.SWITCH: ["ZL", "ZR"],
	PadFamily.JOY_CON: ["SL", "SR"],
}
const STICK_DEAD_ZONE: float = 0.5
const TRIGGER_DOWN: float = 0.5
const CURSOR_SPEED: float = 48.0
const RAMP_START: float = 0.15
const RAMP_MS: float = 800.0
const WHEEL_RATE: float = 0.15
## The client polls once a frame; the clone scales a poll's step to 60 fps (M).
const POLL_FPS: float = 60.0
const DOUBLE_CLICK_MS: int = 500
const DOUBLE_CLICK_BOX: float = 4.0
## Marks the key and mouse events made here (they don't turn controller mode off).
const SYNTHETIC_DEVICE: int = -16
## Godot's standard buttons → the controller map's buttons.
const BUTTONS: Dictionary[JoyButton, int] = {
	JOY_BUTTON_A: KeyMapData.Pad.A,
	JOY_BUTTON_B: KeyMapData.Pad.B,
	JOY_BUTTON_X: KeyMapData.Pad.X,
	JOY_BUTTON_Y: KeyMapData.Pad.Y,
	JOY_BUTTON_LEFT_SHOULDER: KeyMapData.Pad.LB,
	JOY_BUTTON_RIGHT_SHOULDER: KeyMapData.Pad.RB,
	JOY_BUTTON_DPAD_UP: KeyMapData.Pad.UP,
	JOY_BUTTON_DPAD_DOWN: KeyMapData.Pad.DOWN,
	JOY_BUTTON_DPAD_LEFT: KeyMapData.Pad.LEFT,
	JOY_BUTTON_DPAD_RIGHT: KeyMapData.Pad.RIGHT,
	JOY_BUTTON_START: KeyMapData.Pad.MENU,
	JOY_BUTTON_BACK: KeyMapData.Pad.VIEW,
}

## Controller mode, for the art that switches with it (the cursor, the quest icons).
static var mode: bool = false

var key_router: KeyRouter
## Whether the last input came from the pad.
var controller_mode: bool = false
var layer: int = 0
## LB / RB with a window open: cycles its tabs by the step; false when no window took it.
var cycle_tab: Callable = func(_step: int) -> bool:
	return false
## Whether the cursor is over a window (Confirm clicks there).
var is_over_window: Callable = func() -> bool:
	return false
## Whether an item is held on the cursor (Confirm clicks then too).
var is_holding_item: Callable = func() -> bool:
	return false
## Whether the cursor is over a filled item slot (Cancel right-clicks there).
var is_over_filled_slot: Callable = func() -> bool:
	return false
## The game cursor's state now ([GameCursor]: the wheel mode's band and slider).
var get_cursor_state: Callable = func() -> int:
	return GameCursor.NORMAL
## Whether a dialog is open that Enter confirms.
var has_dialog: Callable = func() -> bool:
	return false

## Pad button → the code its press used (so the release and repeats keep that binding).
var _held_codes: Dictionary[int, int] = { }
var _repeat_at_ms: Dictionary[int, int] = { }
var _triggers: Array[bool] = [false, false]
var _toggled: int = 0
var _last_trigger: int = 0
var _moving: Dictionary[StringName, bool] = { }
## Actions held by pad buttons, with how many hold each.
var _actions: Dictionary[StringName, int] = { }
var _cursor_ms: float = 0.0
var _cursor_rest := Vector2.ZERO
## The wheel mode's accumulators (x, y).
var _wheel := Vector2.ZERO
var _last_click_ms: int = -DOUBLE_CLICK_MS
var _last_click_at := Vector2.ZERO
## A test's stand-in pad ({"buttons": {JoyButton: bool}, "axes": {JoyAxis: float}}); empty reads the real one.
var test_pad: Dictionary = { }


## Whether a pad is connected (a test's stand-in counts).
func is_pad_connected() -> bool:
	return not Input.get_connected_joypads().is_empty() or not test_pad.is_empty()


func _button(device: int, button: JoyButton) -> bool:
	if not test_pad.is_empty():
		return bool((test_pad.get("buttons", { }) as Dictionary).get(button, false))
	return Input.is_joy_button_pressed(device, button)


func _axis(device: int, axis: JoyAxis) -> float:
	if not test_pad.is_empty():
		return float((test_pad.get("axes", { }) as Dictionary).get(axis, 0.0))
	return Input.get_joy_axis(device, axis)


func _get_map() -> KeyMapData:
	return key_router.settings.controller if key_router != null and key_router.settings != null else null


func _input(event: InputEvent) -> void:
	# A keyboard key ends controller mode (the mouse doesn't change it).
	var key := event as InputEventKey
	if key != null and key.pressed and key.device != SYNTHETIC_DEVICE:
		_set_mode(false)


func _process(delta: float) -> void:
	var pads: Array[int] = Input.get_connected_joypads()
	if (
		not GameOptions.get_options().is_on(GameOptions.CONTROLLER)
		or (pads.is_empty() and test_pad.is_empty()) or _get_map() == null
	):
		_release_all()
		return
	var device: int = pads[0] if not pads.is_empty() else -1
	var now: int = Time.get_ticks_msec()
	_read_triggers(device)
	for joy_button: JoyButton in BUTTONS:
		var button: int = BUTTONS[joy_button]
		var down: bool = _button(device, joy_button)
		if down and not _held_codes.has(button):
			_press(button, now)
		elif down and now >= int(_repeat_at_ms.get(button, now + 1)):
			_repeat_at_ms[button] = now + KeyRouter.REPEAT_MS
			_repeat(button)
		elif not down and _held_codes.has(button):
			_release(button, false, true)
	_read_move(device)
	_move_cursor(device, delta)


## LT / RT: past 0.5 they're down; held (or toggled) they pick the layer, the last pressed winning.
func _read_triggers(device: int) -> void:
	var axes: Array[JoyAxis] = [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]
	var layers: Array[int] = [KeyMapData.PAD_LT_LAYER, KeyMapData.PAD_RT_LAYER]
	var toggle: bool = GameOptions.get_options().is_on(GameOptions.TRIGGER_MODE)
	for index: int in 2:
		var down: bool = _axis(device, axes[index]) >= TRIGGER_DOWN
		if down and not _triggers[index]:
			_last_trigger = layers[index]
			_toggled = 0 if _toggled == layers[index] else layers[index]
			_set_mode(true)
		_triggers[index] = down
	var wanted: int = _toggled
	if not toggle:
		wanted = 0
		if _triggers[0] and _triggers[1]:
			wanted = _last_trigger
		elif _triggers[0]:
			wanted = layers[0]
		elif _triggers[1]:
			wanted = layers[1]
	if wanted != layer:
		# A layer change lets go of the held buttons.
		for button: int in _held_codes.keys():
			_release(button, true)
		layer = wanted
		layer_changed.emit(layer)


func _press(button: int, now: int) -> void:
	_set_mode(true)
	var code: int = KeyMapData.get_pad_code(button, layer)
	_held_codes[button] = code
	_repeat_at_ms[button] = now + KeyRouter.REPEAT_DELAY_MS
	# LB / RB cycle a window's tabs while one is open.
	if button in [KeyMapData.Pad.LB, KeyMapData.Pad.RB] and cycle_tab.call(-1 if button == KeyMapData.Pad.LB else 1):
		_repeat_at_ms.erase(button)
		return
	var binding: Array = _get_map().get_binding(code)
	var action: StringName = _get_move(binding)
	if action != &"":
		_actions[action] = int(_actions.get(action, 0)) + 1
		Input.action_press(action)
		return
	_run(binding)


## A held button's repeat: like a key's (Confirm and Cancel too; ui.md 2), moves aside (they stay held).
func _repeat(button: int) -> void:
	var binding: Array = _get_map().get_binding(int(_held_codes[button]))
	if _get_move(binding) == &"":
		key_router.run_pad_binding(binding, true)


## Lets go of [param button]; [param keep_down] keeps it counted as pressed (a layer change: no new press until the
## button is pressed again). [param key_up]: the button itself went up, which runs the key-up functions (the chat
## targets; ui.md 2: a pad button sends a real key-up).
func _release(button: int, keep_down: bool = false, key_up: bool = false) -> void:
	var binding: Array = _get_map().get_binding(int(_held_codes[button]))
	if key_up and key_router != null and int(_held_codes[button]) >= 0:
		key_router.run_key_up(binding)
	var action: StringName = _get_move(binding)
	if action != &"" and _actions.has(action):
		_actions[action] -= 1
		if _actions[action] <= 0:
			_actions.erase(action)
			Input.action_release(action)
	_repeat_at_ms.erase(button)
	if keep_down:
		_held_codes[button] = -1
	else:
		_held_codes.erase(button)


## The move [param binding] holds, empty for none.
func _get_move(binding: Array) -> StringName:
	if int(binding[0]) != KeyMapData.Type.ACTION or int(binding[1]) in KeyRouter.PRESS_ACTIONS:
		return &""
	return KeyRouter.ACTIONS.get(int(binding[1]), &"")


func _run(binding: Array) -> void:
	if int(binding[0]) == KeyMapData.Type.MENU and int(binding[1]) == KeyMapData.MENU_CONFIRM:
		# Over an NPC (its body or quest icon; the world-object cursor) it clicks too, which talks to it (the user,
		# live 2026-11-02: Confirm on a quest icon did nothing).
		var over_npc: bool = int(get_cursor_state.call()) == GameCursor.WORLD_OBJECT
		if is_over_window.call() or is_holding_item.call() or over_npc:
			_click(MOUSE_BUTTON_LEFT)
		elif has_dialog.call():
			_key(KEY_ENTER)
		return
	if int(binding[0]) == KeyMapData.Type.MENU and int(binding[1]) == KeyMapData.MENU_ESCAPE:
		if is_over_filled_slot.call():
			_click(MOUSE_BUTTON_RIGHT)
		else:
			_key(KEY_ESCAPE)
		return
	key_router.run_pad_binding(binding)


## The left stick: each direction past ±0.5 holds its movement action.
func _read_move(device: int) -> void:
	var x: float = _axis(device, JOY_AXIS_LEFT_X)
	var y: float = _axis(device, JOY_AXIS_LEFT_Y)
	var wanted: Array[bool] = [x <= -STICK_DEAD_ZONE, x >= STICK_DEAD_ZONE, y <= -STICK_DEAD_ZONE, y >= STICK_DEAD_ZONE]
	# The left stick's directions, in KeyRouter.MOVE_ACTIONS' order.
	for index: int in KeyRouter.MOVE_ACTIONS.size():
		var action: StringName = KeyRouter.MOVE_ACTIONS[index]
		if wanted[index] == bool(_moving.get(action, false)):
			continue
		_moving[action] = wanted[index]
		if wanted[index]:
			_set_mode(true)
			Input.action_press(action)
		else:
			Input.action_release(action)


## The right stick moves the cursor (each axis past ±0.5), speeding up over 800 ms.
func _move_cursor(device: int, delta: float) -> void:
	var stick := Vector2(_axis(device, JOY_AXIS_RIGHT_X), _axis(device, JOY_AXIS_RIGHT_Y))
	stick.x = stick.x if absf(stick.x) >= STICK_DEAD_ZONE else 0.0
	stick.y = stick.y if absf(stick.y) >= STICK_DEAD_ZONE else 0.0
	if stick.x == 0.0:
		_wheel.x = 0.0
	if stick.y == 0.0:
		_wheel.y = 0.0
	if stick == Vector2.ZERO:
		_cursor_ms = 0.0
		return
	_set_mode(true)
	_cursor_ms += delta * 1000.0
	var ramp: float = lerpf(RAMP_START, 1.0, clampf(_cursor_ms / RAMP_MS, 0.0, 1.0))
	match int(get_cursor_state.call()):
		GameCursor.RESIZE_BAND:
			_wheel.y = _scroll(_wheel.y + stick.y * WHEEL_RATE * ramp * delta * POLL_FPS, false)
			stick.y = 0.0
		GameCursor.SLIDER:
			_wheel.x = _scroll(_wheel.x + stick.x * WHEEL_RATE * ramp * delta * POLL_FPS, true)
			stick.x = 0.0
	if stick == Vector2.ZERO:
		return
	var sensitivity: float = GameOptions.get_options().get_value(GameOptions.STICK_SENSITIVITY) / 100.0
	var viewport: Viewport = get_viewport()
	var ui_scale: float = ScreenResolution.get_ui_scale(viewport.get_visible_rect().size)
	var step: Vector2 = stick * CURSOR_SPEED * sensitivity * ramp * delta * POLL_FPS * ui_scale + _cursor_rest
	_cursor_rest = step - step.floor()
	var at: Vector2 = (
		viewport.get_mouse_position() + step.floor()
	).clamp(Vector2.ZERO, viewport.get_visible_rect().size - Vector2.ONE)
	viewport.warp_mouse(at)


## Posts a wheel notch at the cursor per whole 1.0 of [param amount] (positive = wheel down; with Shift for
## [param shift]); returns what's left.
func _scroll(amount: float, shift: bool) -> float:
	while absf(amount) >= 1.0:
		var down: bool = amount > 0.0
		amount -= signf(amount)
		var at: Vector2 = get_viewport().get_mouse_position()
		for pressed: bool in [true, false]:
			var wheel := InputEventMouseButton.new()
			wheel.device = SYNTHETIC_DEVICE
			wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
			wheel.pressed = pressed
			wheel.factor = 1.0
			wheel.shift_pressed = shift
			wheel.position = at
			wheel.global_position = at
			Input.parse_input_event(wheel)
	return amount


func _click(button_index: MouseButton) -> void:
	var at: Vector2 = get_viewport().get_mouse_position()
	var now: int = Time.get_ticks_msec()
	var double: bool = (
		button_index == MOUSE_BUTTON_LEFT and now - _last_click_ms <= DOUBLE_CLICK_MS
		and at.distance_to(_last_click_at) <= DOUBLE_CLICK_BOX
	)
	_last_click_ms = -DOUBLE_CLICK_MS if double else now
	_last_click_at = at
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.device = SYNTHETIC_DEVICE
		click.button_index = button_index
		click.pressed = pressed
		click.double_click = double and pressed
		click.position = at
		click.global_position = at
		click.button_mask = (
			MouseButtonMask.MOUSE_BUTTON_MASK_LEFT if button_index == MOUSE_BUTTON_LEFT and pressed else 0
		)
		Input.parse_input_event(click)


func _key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.device = SYNTHETIC_DEVICE
		key.keycode = keycode
		key.physical_keycode = keycode
		key.pressed = pressed
		Input.parse_input_event(key)


func _set_mode(on: bool) -> void:
	if on != controller_mode:
		controller_mode = on
		mode = on
		mode_changed.emit(on)


func _release_all() -> void:
	for button: int in _held_codes.keys():
		if int(_held_codes[button]) >= 0:
			_release(button)
	_held_codes.clear()
	for action: StringName in _moving:
		if _moving[action]:
			Input.action_release(action)
	_moving.clear()
	_triggers = [false, false]
	_toggled = 0
	if layer != 0:
		layer = 0
		layer_changed.emit(layer)
	_set_mode(false)


## The family of a pad named [param joy_name] (Godot's / SDL's controller name): PlayStation and Nintendo pads by
## their names, a lone sideways Joy-Con apart from a pair or a Pro Controller; anything else is Xbox-style.
static func get_family(joy_name: String) -> PadFamily:
	var lowered: String = joy_name.to_lower()
	if _has_any(lowered, ["playstation", "dualshock", "dualsense", "ps3", "ps4", "ps5"]):
		return PadFamily.PLAYSTATION
	if lowered.contains("joy-con") and not _has_any(lowered, ["l/r", "left & right"]):
		return PadFamily.JOY_CON
	if _has_any(lowered, ["nintendo", "switch", "joy-con"]):
		return PadFamily.SWITCH
	return PadFamily.XBOX


static func _has_any(text: String, parts: Array[String]) -> bool:
	for part: String in parts:
		if text.contains(part):
			return true
	return false


## The trigger names of the first connected pad (LT / RT without one).
func get_trigger_names() -> Array:
	var pads: Array[int] = Input.get_connected_joypads()
	var family: PadFamily = get_family(Input.get_joy_name(pads[0])) if not pads.is_empty() else PadFamily.XBOX
	return TRIGGER_NAMES[family]
