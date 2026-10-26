## The key binding window (decomp/spec/ui-windows.md 25-34 and "Binding by drag", ui-drawing.md "Key bindings";
## UI/KeyBindings.img), on its scene (res://ui/<client>/KeyBindings.tscn): the image's background, keyboard art and
## buttons plus the nodes [method build_extras] adds (the two view tabs, a [KeySlot] and its key label per bindable
## key, the 54-slot palette, the held binding and the close button). Bound keys draw their binding; the key label
## ("key/<code>", the right-hand Shift / Ctrl / Alt reusing the left-hand ones) sits on top at the slot + (2, 3)
## (Space + (0, 3)). The palette shows "pid/<k>"'s function at (13 + 34(k % 18), 301 + 34(k / 18)) while it isn't
## bound in the shown preset.
## Editing works on the shown preset, which play reads at once; CONFIRM sends the changed keys and closes, CANCEL
## asks (SP 1758) and reverts the shown keyboard preset (then SP 1756 for other unsaved maps), the close button asks to save (SP 1756: Yes sends, No reverts; live CW, where the RE
## read "keeps them unsent"), CLEAR ALL asks (SP 1757) and unbinds every key. A preset button asks to save first, then asks
## the server to make that preset active; the window follows the server's answer.
## Binding by drag: a click picks a binding up (from a key, or a function from the palette), drawn at 50 % alpha at
## the cursor; a click on a key binds it there (removing it from every other key first; the key's old binding comes
## onto the cursor), a click on the palette unbinds it, a click outside the window unbinds a skill or item and puts a
## function back. A right-click or double-click on a key unbinds it.
## DEFAULT opens the [DefaultKeyDialog]: the chosen set replaces the shown preset (and the quick-slot keys when it
## is the active preset), sent with the next CONFIRM. QUICK SLOTS KEYS opens the [QuickSlotKeysDialog].
## The Controller tab (ui.md "Controller" 7) shows "backgrnd_controller" and edits the controller map the same way:
## a slot per pad button and trigger-layer button (no key labels), the "pid_controller" palette, the D-Pad Slots
## combo (applied on CONFIRM) and the plate labels; no preset or Quick Slot Keys buttons (ui.md "Controller"
## 7a-7f). CONFIRM sends both views' edits; DEFAULT there asks (SP 1759) and restores the client's pad map; CLEAR
## ALL there removes the palette's functions. Jump dropped on A / B / X / Y / the D-pad also goes on that button's
## LT and RT layer slots, which can't be overwritten while their base button holds Jump.
class_name KeyBindingWindow
extends Control

## Ask the host for a yes / no question; [param on_yes] or [param on_no] runs.
signal question_wanted(text: String, on_yes: Callable, on_no: Callable)
## Send these changed keys of [param preset] (scan code → [type, id]; type 0 unbinds).
signal changes_confirmed(preset: int, changes: Dictionary)
## Ask the server to make [param preset] the active preset.
signal preset_wanted(preset: int)
## The bindings changed (play reads them at once).
signal bindings_changed
## The Default dialog and the Quick Slot Keys dialog were asked for.
signal default_wanted
signal quick_slot_keys_wanted
## Send these quick-slot keys (a default set replaced them).
signal quick_slot_keys_confirmed(keys: Array[int])
signal close_requested

const UI_NAME: String = "KeyBindings"
const SHOWN: Array[String] = [
	"backgrnd",
	"backgrnd_keyboard",
	"button_Default",
	"button_Delete",
	"button_quickslots",
	"button_presetPage1",
	"button_presetPage2",
	"button_presetPage3",
	"button_presetSave",
	"button_presetUndo",
]
const TABS: NodePath = ^"Tabs"
const SLOTS: NodePath = ^"Slots"
const LABELS: NodePath = ^"Labels"
const PALETTE: NodePath = ^"Palette"
const HELD: NodePath = ^"Held"
const CLOSE: NodePath = ^"Close"
const TAB_SELECTED: String = "tab:kind/selected"
const TAB_NORMAL: String = "tab:kind/normal"
const TAB_AT: String = "tab:kind/lt"
const TAB_WIDTH: float = 110.0
const KEY_LABELS: String = "key"
const LABEL_AT := Vector2(2, 3)
const SPACE_LABEL_AT := Vector2(0, 3)
const SPACE: int = 57
## The right-hand keys reuse the left-hand labels.
const LABEL_ALIASES: Dictionary[int, int] = { 54: 42, 89: 29, 90: 56 }
const PALETTE_IDS: String = "pid"
const PALETTE_SIZE: int = 54
const PALETTE_COLUMNS: int = 18
const PALETTE_AT := Vector2(13, 301)
const PITCH: float = 34.0
const BASIC_UI: String = "Basic"
const CLOSE_BUTTON: String = "BtClose"
const CLOSE_AT := Vector2(617, 6)
const DRAG_HEIGHT: float = 20.0
const HELD_ALPHA: float = 0.5
const DOUBLE_CLICK_MS: int = 500
const PRESET_BUTTONS: Array[String] = ["button:presetPage1", "button:presetPage2", "button:presetPage3"]
## StringPool 1756 / 1757 / 1758.
const ASK_SAVE: String = "Do you want to save your changes?"
const ASK_CLEAR: String = "Would you like to clear all key bindings?"
const ASK_REVERT: String = "Do you want to cancel the edit\r\nand revert the changes?"
## The bindable keys' slots (scan code → top-left), from the client's key-slot table (ui-drawing.md).
const SLOT_POSITIONS: Dictionary[int, Vector2] = {
	1: Vector2(17, 81),
	59: Vector2(85, 81),
	60: Vector2(119, 81),
	61: Vector2(153, 81),
	62: Vector2(187, 81),
	63: Vector2(229, 81),
	64: Vector2(263, 81),
	65: Vector2(297, 81),
	66: Vector2(331, 81),
	67: Vector2(373, 81),
	68: Vector2(407, 81),
	87: Vector2(441, 81),
	88: Vector2(475, 81),
	70: Vector2(551, 81),
	41: Vector2(17, 120),
	2: Vector2(51, 120),
	3: Vector2(85, 120),
	4: Vector2(119, 120),
	5: Vector2(153, 120),
	6: Vector2(187, 120),
	7: Vector2(221, 120),
	8: Vector2(255, 120),
	9: Vector2(289, 120),
	10: Vector2(323, 120),
	11: Vector2(357, 120),
	12: Vector2(391, 120),
	13: Vector2(425, 120),
	16: Vector2(67, 153),
	17: Vector2(101, 153),
	18: Vector2(135, 153),
	19: Vector2(169, 153),
	20: Vector2(203, 153),
	21: Vector2(237, 153),
	22: Vector2(271, 153),
	23: Vector2(305, 153),
	24: Vector2(339, 153),
	25: Vector2(373, 153),
	26: Vector2(407, 153),
	27: Vector2(441, 153),
	43: Vector2(475, 153),
	30: Vector2(84, 186),
	31: Vector2(118, 186),
	32: Vector2(152, 186),
	33: Vector2(186, 186),
	34: Vector2(220, 186),
	35: Vector2(254, 186),
	36: Vector2(288, 186),
	37: Vector2(322, 186),
	38: Vector2(356, 186),
	39: Vector2(390, 186),
	40: Vector2(424, 186),
	42: Vector2(42, 219),
	44: Vector2(101, 219),
	45: Vector2(135, 219),
	46: Vector2(169, 219),
	47: Vector2(203, 219),
	48: Vector2(237, 219),
	49: Vector2(271, 219),
	50: Vector2(305, 219),
	51: Vector2(339, 219),
	52: Vector2(373, 219),
	54: Vector2(457, 219),
	29: Vector2(24, 252),
	56: Vector2(125, 252),
	57: Vector2(237, 252),
	90: Vector2(350, 252),
	89: Vector2(461, 252),
	82: Vector2(517, 120),
	71: Vector2(551, 120),
	73: Vector2(585, 120),
	83: Vector2(517, 153),
	79: Vector2(551, 153),
	81: Vector2(585, 153),
	72: Vector2(551, 219),
	75: Vector2(517, 252),
	80: Vector2(551, 252),
	77: Vector2(585, 252),
}
## Where the window first opens (ui.md 11: window id 5, k = 12, at (15k, 15k)).
const DEFAULT_POSITION := Vector2(180, 180)
## The views (the tabs).
enum View {
	KEYBOARD,
	CONTROLLER,
}
const PAD_SLOTS: NodePath = ^"PadSlots"
const PAD_TEXTS: NodePath = ^"PadTexts"
const DPAD_COMBO: NodePath = ^"DPadSlots"
const PAD_PALETTE_IDS: String = "pid_controller"
## The pieces only one view shows.
const KEYBOARD_ONLY: Array[String] = [
	"backgrnd_keyboard",
	"button_quickslots",
	"button_presetPage1",
	"button_presetPage2",
	"button_presetPage3",
]
const CONTROLLER_ONLY: Array[String] = ["backgrnd_controller"]
## The controller view's slots (pad code → top-left; ui.md "Controller" 7); the RT layer is the LT layer + 370 in x.
const PAD_SLOT_POSITIONS: Dictionary[int, Vector2] = {
	0: Vector2(482, 224),
	1: Vector2(516, 208),
	2: Vector2(448, 208),
	3: Vector2(482, 192),
	4: Vector2(170, 153),
	5: Vector2(437, 153),
	6: Vector2(125, 192),
	7: Vector2(125, 224),
	8: Vector2(91, 208),
	9: Vector2(159, 208),
	10: Vector2(323, 95),
	11: Vector2(283, 95),
	24: Vector2(170, 111),
	25: Vector2(204, 95),
	26: Vector2(136, 95),
	27: Vector2(170, 79),
	28: Vector2(67, 79),
	29: Vector2(67, 111),
	30: Vector2(33, 95),
	31: Vector2(101, 95),
	32: Vector2(540, 111),
	33: Vector2(574, 95),
	34: Vector2(506, 95),
	35: Vector2(540, 79),
	36: Vector2(437, 79),
	37: Vector2(437, 111),
	38: Vector2(403, 95),
	39: Vector2(471, 95),
}
## The plate labels (text, top-left, Arial size; white): ui.md's points; "D-Pad Slots" (Arial 11 beside the combo)
## is fitted to a live 2x capture.
const PAD_LABELS: Array[Array] = [
	["L Quick Slot", Vector2(101, 59), 12],
	["R Quick Slot", Vector2(473, 59), 12],
	["D-Pad Slots", Vector2(228, 62), 11],
	["Move", Vector2(278, 266), 12],
	["Cursor", Vector2(329, 266), 12],
]
const DPAD_COMBO_AT := Vector2(289, 60)
## Fitted to the live capture (its fill ends at x 393).
const DPAD_COMBO_WIDTH: float = 127.0
## Its text: Arial 12 at (6, 1) (fitted to the live capture).
const DPAD_COMBO_FONT_SIZE: int = 12
const DPAD_COMBO_TEXT_AT := Vector2(6, 1)
const DPAD_OPTION: String = "dpad_slots"
## Jump's binding (its pad rule, ui.md "Controller" 7f).
const JUMP: Array = [KeyMapData.Type.ACTION, KeyMapData.ACTION_JUMP]
const DPAD_ITEMS: PackedStringArray = ["Auto-Switch", "Always Standard", "Always Cross-Style"]
## SP 1759, the controller view's Default question.
const ASK_PAD_DEFAULT: String = "Are you sure you want to reset to the default key bindings?"

@export var layout: UiLayoutData
## The character's key settings (shared with the key router), items and stats.
var settings: KeySettingsData
var inventory: Dictionary[int, Dictionary] = { }
var stats: CharacterStats
## The preset shown and edited.
var shown_preset: int = 0
## The view shown (the tab).
var view: View = View.KEYBOARD

## The shown preset as last sent (the edits are the difference), and the quick-slot keys before a default set
## replaced them (empty when none did).
var _sent: KeyMapData
## The controller map as last sent.
var _sent_pad: KeyMapData
## The D-Pad Slots row picked and not yet confirmed (−1 for none).
var _pending_dpad: int = -1
var _sent_quick_slot_keys: Array[int] = []
## The binding on the cursor and the key it came from (−1: the palette or outside).
var _held: Array = []
var _held_from: int = -1
var _placed: bool = false
var _dragging: bool = false
var _drag_offset := Vector2.ZERO
var _last_click_ms: int = 0
var _last_click_scan: int = -1


static func create() -> KeyBindingWindow:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, UI_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as KeyBindingWindow
	var window := KeyBindingWindow.new()
	window.layout = Assets.ui_layout(UI_NAME)
	if window.layout != null:
		UiSceneBuilder.build(window.layout, window)
		window.build_extras()
	return window


## Adds the nodes the image doesn't have, so the scene holds them: the view tabs, the key slots and their labels,
## the palette, the held binding and the close button; the image's other pieces are hidden.
func build_extras() -> void:
	for child: Node in get_children():
		(child as CanvasItem).visible = String(child.name) in SHOWN
	var background: SpriteData = layout.get_canvas("backgrnd")
	if background != null:
		size = background.texture.get_size()
	var tabs := _add_group(TABS)
	var tab_at := Vector2(layout.get_vector(TAB_AT))
	for index: int in 2:
		var tab := Control.new()
		tab.name = "Tab%d" % (index + 1)
		tab.position = tab_at + Vector2(TAB_WIDTH * index, 0)
		tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for look: Array in [["Normal", TAB_NORMAL, 1.0], ["Selected", TAB_SELECTED, 0.0]]:
			var frame: SpriteData = layout.get_named_frame(look[1], str(index))
			var rect := TextureRect.new()
			rect.name = look[0]
			rect.texture = frame.texture if frame != null else null
			rect.position = Vector2(0, look[2])
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tab.add_child(rect)
		tabs.add_child(tab)
	var slots := _add_group(SLOTS)
	var labels := _add_group(LABELS)
	for scan: int in SLOT_POSITIONS:
		var slot := KeySlot.new()
		slot.name = "Key%d" % scan
		slot.position = SLOT_POSITIONS[scan]
		slots.add_child(slot)
		var label_frame: SpriteData = layout.get_named_frame(KEY_LABELS, str(LABEL_ALIASES.get(scan, scan)))
		var label := TextureRect.new()
		label.name = "Key%d" % scan
		label.texture = label_frame.texture if label_frame != null else null
		label.position = SLOT_POSITIONS[scan] + (SPACE_LABEL_AT if scan == SPACE else LABEL_AT)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		labels.add_child(label)
	var palette := _add_group(PALETTE)
	for index: int in PALETTE_SIZE:
		var slot := KeySlot.new()
		slot.name = "Slot%d" % index
		@warning_ignore("integer_division")
		slot.position = PALETTE_AT + Vector2(PITCH * (index % PALETTE_COLUMNS), PITCH * (index / PALETTE_COLUMNS))
		palette.add_child(slot)
	var pad_slots := _add_group(PAD_SLOTS)
	for code: int in PAD_SLOT_POSITIONS:
		var pad_slot := KeySlot.new()
		pad_slot.name = "Pad%d" % code
		pad_slot.position = PAD_SLOT_POSITIONS[code]
		pad_slots.add_child(pad_slot)
	var texts := _add_group(PAD_TEXTS)
	for entry: Array in PAD_LABELS:
		var text := UiText.new()
		text.font = Assets.ui_font(int(entry[2]))
		text.font_size = int(entry[2])
		text.text = entry[0]
		text.position = entry[1]
		texts.add_child(text)
	var combo := OptionsComboBox.new()
	combo.name = String(DPAD_COMBO)
	combo.items = DPAD_ITEMS
	combo.position = DPAD_COMBO_AT
	combo.size = Vector2(DPAD_COMBO_WIDTH, OptionsComboBox.HEIGHT)
	combo.font_size = DPAD_COMBO_FONT_SIZE
	combo.text_at = DPAD_COMBO_TEXT_AT
	add_child(combo)
	var held := KeySlot.new()
	held.name = String(HELD)
	held.top_level = true
	held.modulate.a = HELD_ALPHA
	add_child(held)
	var basic: UiLayoutData = Assets.ui_layout(BASIC_UI)
	if basic != null:
		var close: TextureButton = UiSceneBuilder.make_state_button(basic, CLOSE_BUTTON)
		close.name = String(CLOSE)
		close.position = CLOSE_AT
		add_child(close)


func _add_group(path: NodePath) -> Control:
	var group := Control.new()
	group.name = String(path)
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(group)
	return group


func _ready() -> void:
	if layout == null:
		return
	mouse_filter = Control.MOUSE_FILTER_STOP
	for slot: Node in get_node(SLOTS).get_children() + get_node(PALETTE).get_children() + [get_node(HELD)] + get_node(
		PAD_SLOTS
	).get_children():
		(slot as KeySlot).layout = layout
	var combo: OptionsComboBox = get_node(DPAD_COMBO)
	combo.selected.connect(
		func(index: int) -> void:
			_pending_dpad = index,
	)
	visibility_changed.connect(_on_visibility_changed)
	_connect("button:Default", _on_default)
	_connect("button:quickslots", quick_slot_keys_wanted.emit)
	_connect("button:Delete", _ask_clear)
	_connect("button:presetSave", _confirm)
	_connect("button:presetUndo", _ask_cancel)
	for index: int in PRESET_BUTTONS.size():
		_connect(PRESET_BUTTONS[index], _ask_preset.bind(index))
	var close := get_node_or_null(CLOSE) as TextureButton
	if close != null:
		close.pressed.connect(ask_close)


func _connect(path: String, action: Callable) -> void:
	var button := get_node_or_null(UiSceneBuilder.get_node_path(path)) as TextureButton
	if button != null:
		button.pressed.connect(action)


func _on_visibility_changed() -> void:
	if not visible:
		put_back_held()
		return
	# First open at the default table's spot for window id 5 (ui.md 11: k = 12, (15k, 15k)).
	if not _placed:
		_placed = true
		position = DEFAULT_POSITION
	if settings == null:
		return
	shown_preset = settings.active
	_sent = settings.presets[shown_preset].copy()
	_sent_pad = settings.controller.copy()
	_pending_dpad = -1
	(get_node(DPAD_COMBO) as OptionsComboBox).set_index(GameOptions.get_options().get_value(DPAD_OPTION))
	refresh()


## The map shown and edited: the shown preset, or the controller map in the controller view.
func get_key_map() -> KeyMapData:
	if settings == null:
		return null
	return settings.controller if view == View.CONTROLLER else settings.presets[shown_preset]


## Shows [param new_view] (a tab click): the held binding goes back first.
func select_view(new_view: View) -> void:
	if new_view == view:
		return
	# Edits and a carried binding stay across the switch (ui.md "Controller" 7e).
	Sfx.play(self, "UI/Tab")
	view = new_view
	refresh()


## The server made [param preset] the active preset: the window shows it.
func show_preset(preset: int) -> void:
	shown_preset = preset
	if settings != null:
		_sent = settings.presets[preset].copy()
	refresh()


## Shows the shown preset's bindings, the palette and the preset buttons.
func refresh() -> void:
	if not is_node_ready() or settings == null:
		return
	var key_map: KeyMapData = get_key_map()
	var pad: bool = view == View.CONTROLLER
	for child: Node in get_children():
		if String(child.name) in KEYBOARD_ONLY:
			(child as CanvasItem).visible = not pad
		elif String(child.name) in CONTROLLER_ONLY:
			(child as CanvasItem).visible = pad
	for group: NodePath in [SLOTS, LABELS]:
		(get_node(group) as CanvasItem).visible = not pad
	for group: NodePath in [PAD_SLOTS, PAD_TEXTS, DPAD_COMBO]:
		(get_node(group) as CanvasItem).visible = pad
	for slot: Node in get_node(SLOTS).get_children():
		var key_slot := slot as KeySlot
		key_slot.inventory = inventory
		key_slot.stats = stats
		key_slot.binding = (
			key_map.get_binding(int(String(slot.name).trim_prefix("Key")))
			if not pad
			else [KeyMapData.Type.NONE, 0]
		)
	# A layer slot repeating Jump from an earlier code (normally its base button) draws grayed.
	var jump_codes: Array[int] = []
	for code: int in settings.controller.bindings:
		if settings.controller.get_binding(code) == JUMP:
			jump_codes.append(code)
	var first_jump: int = jump_codes.min() if not jump_codes.is_empty() else -1
	for slot: Node in get_node(PAD_SLOTS).get_children():
		var pad_slot := slot as KeySlot
		var code: int = int(String(slot.name).trim_prefix("Pad"))
		pad_slot.inventory = inventory
		pad_slot.stats = stats
		pad_slot.binding = settings.controller.get_binding(code)
		pad_slot.gray_copy = code >= KeyMapData.PAD_LT_LAYER and pad_slot.binding == JUMP and code > first_jump
	for slot: Node in get_node(PALETTE).get_children():
		var index: int = slot.get_index()
		var function: Array = _get_palette_function(index)
		# A function on the cursor isn't back in the palette until it is dropped.
		var bound: bool = function.is_empty() or _held == function or not key_map.find(int(function[0]), int(
				function[1]
			)).is_empty()
		(slot as KeySlot).binding = [KeyMapData.Type.NONE, 0] if bound else function
	for index: int in PRESET_BUTTONS.size():
		var button := get_node_or_null(UiSceneBuilder.get_node_path(PRESET_BUTTONS[index])) as TextureButton
		if button != null:
			# The shown preset's button takes its "checked" look.
			var states: Dictionary = layout.get_button(PRESET_BUTTONS[index])
			var look: SpriteAnimationData = states.get("checked" if index == shown_preset else "normal")
			if look != null and not look.frames.is_empty():
				button.texture_normal = look.frames[0].texture
	(get_node(HELD) as KeySlot).binding = _held if not _held.is_empty() else [KeyMapData.Type.NONE, 0]
	for tab: Node in get_node(TABS).get_children():
		var selected: bool = tab.get_index() == int(view)
		(tab.get_node(^"Selected") as CanvasItem).visible = selected
		(tab.get_node(^"Normal") as CanvasItem).visible = not selected


## Palette slot [param index]'s function ([type, id]): "pid/<index>" ("pid_controller/<index>" in the controller
## view; empty past the list).
func _get_palette_function(index: int) -> Array:
	var ids: String = PAD_PALETTE_IDS if view == View.CONTROLLER else PALETTE_IDS
	var id: Variant = layout.get_value("%s/%d" % [ids, index])
	if id == null:
		return []
	return [_get_function_type(int(id)), int(id)]


## The binding type of function id [param id]: actions 50-54 and 300-303, faces 100-106, the rest menus.
static func _get_function_type(id: int) -> int:
	if (
		(id >= KeyMapData.ACTION_PICK_UP and id <= KeyMapData.ACTION_NPC_CHAT)
		or (id >= KeyMapData.ACTION_LEFT and id <= KeyMapData.ACTION_DOWN)
	):
		return KeyMapData.Type.ACTION
	if id >= KeyMapData.FIRST_FACE and id < KeyMapData.FIRST_FACE + 7:
		return KeyMapData.Type.FACE
	return KeyMapData.Type.MENU


func _process(_delta: float) -> void:
	var held: Control = get_node_or_null(HELD)
	if held != null and held.visible:
		# Centered on the cursor: the slot at the mouse − (16, 16) (a live screenshot of a dragged key).
		held.global_position = get_global_mouse_position() + KeySlot.SIZE * Vector2(-0.5, -0.5)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed:
		var scan: int = _get_key_at(button.position)
		if button.button_index == MOUSE_BUTTON_RIGHT and scan >= 0:
			_unbind(scan)
		elif button.button_index == MOUSE_BUTTON_LEFT:
			_on_left_click(button.position, scan)
		accept_event()
	elif button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_dragging = false
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		position = WindowPlacement.drag(self, motion, _drag_offset)


## A click outside the window while a binding is held drops it there.
func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if _held.is_empty() or button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if get_global_rect().has_point(get_global_mouse_position()):
		return
	get_viewport().set_input_as_handled()
	_drop_held_outside()


func _on_left_click(at: Vector2, scan: int) -> void:
	for tab: Node in get_node(TABS).get_children():
		var rect: TextureRect = tab.get_node(^"Selected")
		if Rect2((tab as Control).position + rect.position, rect.size).has_point(at):
			select_view(tab.get_index() as View)
			return
	var now: int = Time.get_ticks_msec()
	var double: bool = scan >= 0 and scan == _last_click_scan and now - _last_click_ms <= DOUBLE_CLICK_MS
	_last_click_ms = now
	_last_click_scan = scan
	# A double-click on a bound key unbinds it: its first click picked the binding up from this key, so the
	# second leaves it off instead of putting it back. A click that dropped a binding doesn't start one.
	var target: int = int(KeyMapData.SHARED_KEYS.get(scan, scan))
	if double and not _held.is_empty() and _held_from == target:
		_held = []
		_held_from = -1
		_last_click_scan = -1
		_after_edit()
		return
	if scan >= 0 and not _held.is_empty():
		_last_click_scan = -1
	if scan >= 0:
		_click_key(scan)
		return
	var palette: int = _get_palette_at(at)
	if palette >= 0:
		_click_palette(palette)
		return
	if at.y < DRAG_HEIGHT:
		_dragging = true
		_drag_offset = at


func _click_key(scan: int) -> void:
	var key_map: KeyMapData = get_key_map()
	var target: int = int(KeyMapData.SHARED_KEYS.get(scan, scan))
	var current: Array = key_map.get_binding(target)
	# A skill or item carried in from the skill window or the inventory drops like a held binding.
	if _held.is_empty() and KeyDrag.is_carrying():
		# One off the quick slot drops only into the keyboard view (the shown preset is always the active one: a
		# preset button selects it at once, live).
		if KeyDrag.from_key and view != View.KEYBOARD:
			return
		_held = KeyDrag.take()
		_held_from = -1
	if _held.is_empty():
		if int(current[0]) == KeyMapData.Type.NONE:
			return
		_held = current.duplicate()
		_held_from = target
		key_map.bindings.erase(target)
		# Picking a binding up plays DragStart (ui-drawing.md "Key bindings": drag icon).
		Sfx.play(self, ItemWindow.DRAG_START_SOUND)
	else:
		# A trigger-layer slot holding Jump can't be overwritten while its base button is Jump.
		if view == View.CONTROLLER and _is_locked_jump(target):
			return
		# One key per binding: it leaves every other key first.
		for other: int in key_map.find(int(_held[0]), int(_held[1])):
			key_map.bindings.erase(other)
		key_map.bindings[target] = _held.duplicate()
		# Jump on a layered base button also goes on its LT and RT slots.
		if view == View.CONTROLLER and _held == JUMP and target in KeyMapData.PAD_LAYERED:
			for layer: int in [KeyMapData.PAD_LT_LAYER, KeyMapData.PAD_RT_LAYER]:
				key_map.bindings[KeyMapData.get_pad_code(target, layer)] = JUMP.duplicate()
		_held = current.duplicate() if int(current[0]) != KeyMapData.Type.NONE else []
		_held_from = target if not _held.is_empty() else -1
	_after_edit()


func _click_palette(index: int) -> void:
	if KeyDrag.is_carrying():
		KeyDrag.end()
		return
	if not _held.is_empty():
		# Dropped on the palette: unbound.
		_held = []
		_held_from = -1
		_after_edit()
		return
	var slot: KeySlot = get_node(PALETTE).get_child(index)
	if int(slot.binding[0]) == KeyMapData.Type.NONE:
		return
	_held = slot.binding.duplicate()
	_held_from = -1
	Sfx.play(self, ItemWindow.DRAG_START_SOUND)
	_after_edit()


## Esc, closing the window, OK, Cancel and a preset switch: the held binding goes back to the key it came from (any
## kind; one from the palette just goes back there). In CW picking a binding up never unbinds it (ui-windows.md
## "Binding by drag").
func put_back_held() -> void:
	if _held.is_empty():
		return
	if _held_from >= 0:
		get_key_map().bindings[_held_from] = _held.duplicate()
	_held = []
	_held_from = -1
	_after_edit()


## Dropped outside the window: a skill or item is unbound, a function goes back to its key.
func _drop_held_outside() -> void:
	if _held.is_empty():
		return
	var type: int = int(_held[0])
	if type != KeyMapData.Type.SKILL and type != KeyMapData.Type.ITEM and _held_from >= 0:
		get_key_map().bindings[_held_from] = _held.duplicate()
	_held = []
	_held_from = -1
	_after_edit()


func _unbind(scan: int) -> void:
	get_key_map().bindings.erase(int(KeyMapData.SHARED_KEYS.get(scan, scan)))
	_after_edit()


func _after_edit() -> void:
	(get_node(HELD) as CanvasItem).visible = not _held.is_empty()
	GameCursor.dragging = not _held.is_empty()
	bindings_changed.emit()
	refresh()


## The controller codes whose binding differs from what was last sent (type 0 for unbound ones).
func _get_pad_changes() -> Dictionary:
	var changes: Dictionary = { }
	if settings == null or _sent_pad == null:
		return changes
	for code: int in KeySettingsData.CONTROLLER_CODES:
		var now: Array = settings.controller.get_binding(code)
		if now != _sent_pad.get_binding(code):
			changes[code] = now.duplicate()
	return changes


## The keys whose binding differs from what was last sent (type 0 for unbound ones).
func _get_changes() -> Dictionary:
	var changes: Dictionary = { }
	var key_map: KeyMapData = settings.presets[shown_preset] if settings != null else null
	if key_map == null or _sent == null:
		return changes
	for scan: int in ScanCodes.KEYS:
		if KeyMapData.SHARED_KEYS.has(scan):
			continue
		var now: Array = key_map.get_binding(scan)
		if now != _sent.get_binding(scan):
			changes[scan] = now.duplicate()
	return changes


func _confirm() -> void:
	put_back_held()
	var changes: Dictionary = _get_changes()
	if not changes.is_empty():
		changes_confirmed.emit(shown_preset, changes)
	var pad_changes: Dictionary = _get_pad_changes()
	if not pad_changes.is_empty():
		changes_confirmed.emit(KeySettingsData.CONTROLLER_PRESET, pad_changes)
	if not _sent_quick_slot_keys.is_empty():
		quick_slot_keys_confirmed.emit(settings.quick_slot_keys.duplicate())
		_sent_quick_slot_keys = []
	_sent = settings.presets[shown_preset].copy()
	_sent_pad = settings.controller.copy()
	# The D-Pad Slots row applies only on CONFIRM.
	if _pending_dpad >= 0 and _pending_dpad != GameOptions.get_options().get_value(DPAD_OPTION):
		GameOptions.get_options().set_value(DPAD_OPTION, _pending_dpad)
		GameOptions.get_options().apply()
		GameOptions.get_options().save()
	_pending_dpad = -1
	close_requested.emit()


## The Default dialog chose [param default_set]: it replaces the shown preset, and the quick-slot keys when the
## shown preset is the active one.
func apply_default(default_set: int) -> void:
	settings.presets[shown_preset] = KeyMapData.make_default(default_set)
	if shown_preset == settings.active:
		if _sent_quick_slot_keys.is_empty():
			_sent_quick_slot_keys = settings.quick_slot_keys.duplicate()
		settings.quick_slot_keys = KeyMapData.get_default_quick_slots(default_set)
	_after_edit()


## DEFAULT: the Default dialog in the keyboard view; in the controller view a Yes / No, then the client's pad map.
func _on_default() -> void:
	if view != View.CONTROLLER:
		default_wanted.emit()
		return
	question_wanted.emit(
		ASK_PAD_DEFAULT,
		func() -> void:
			settings.controller = KeyMapData.make_pad_default()
			_after_edit(),
		func() -> void:
			pass,
	)


func _ask_cancel() -> void:
	put_back_held()
	if not _has_edits():
		close_requested.emit()
		return
	question_wanted.emit(
		ASK_REVERT,
		_cancel_keyboard,
		func() -> void:
			pass,
	)


## CANCEL's Yes (ui.md 7c): only the shown keyboard preset reverts; if the controller map, the quick-slot keys or
## the D-Pad row still differ, SP 1756 asks to save them (Yes sends them, No reverts them), then it closes.
func _cancel_keyboard() -> void:
	settings.presets[shown_preset] = _sent.copy()
	bindings_changed.emit()
	var others: bool = (
		not _get_pad_changes().is_empty() or not _sent_quick_slot_keys.is_empty()
		or (_pending_dpad >= 0 and _pending_dpad != GameOptions.get_options().get_value(DPAD_OPTION))
	)
	if not others:
		close_requested.emit()
		return
	question_wanted.emit(ASK_SAVE, _confirm, _revert_and_close)


## Whether either view has unsent edits.
func _has_edits() -> bool:
	return (
		not _get_changes().is_empty() or not _get_pad_changes().is_empty() or not _sent_quick_slot_keys.is_empty()
		or (_pending_dpad >= 0 and _pending_dpad != GameOptions.get_options().get_value(DPAD_OPTION))
	)


func _revert_and_close() -> void:
	settings.presets[shown_preset] = _sent.copy()
	settings.controller = _sent_pad.copy()
	_pending_dpad = -1
	if not _sent_quick_slot_keys.is_empty():
		settings.quick_slot_keys = _sent_quick_slot_keys
		_sent_quick_slot_keys = []
	bindings_changed.emit()
	close_requested.emit()


## The close X (and the Set Key shortcut while open): asks to save when something changed; No reverts (live).
func ask_close() -> void:
	put_back_held()
	if not _has_edits():
		close_requested.emit()
		return
	question_wanted.emit(ASK_SAVE, _confirm, _revert_and_close)


## CLEAR ALL: every key in the keyboard view; in the controller view the palette's functions (skills and items
## stay; FuncKeyMapped::ClearPaletteFuncs).
func _ask_clear() -> void:
	question_wanted.emit(
		ASK_CLEAR,
		func() -> void:
			if view != View.CONTROLLER:
				get_key_map().bindings.clear()
			else:
				var functions: Array = []
				for index: int in PALETTE_SIZE:
					var function: Array = _get_palette_function(index)
					if not function.is_empty():
						functions.append(function)
				for code: int in settings.controller.bindings.keys():
					if settings.controller.bindings[code] in functions:
						settings.controller.bindings.erase(code)
			_after_edit(),
		func() -> void:
			pass,
	)


## A preset button: save (or revert) the shown preset's edits, then ask the server for that preset.
func _ask_preset(preset: int) -> void:
	if preset == shown_preset:
		return
	put_back_held()
	if _get_changes().is_empty():
		preset_wanted.emit(preset)
		return
	question_wanted.emit(
		ASK_SAVE,
		func() -> void:
			changes_confirmed.emit(shown_preset, _get_changes())
			_sent = get_key_map().copy()
			preset_wanted.emit(preset),
		func() -> void:
			settings.presets[shown_preset] = _sent.copy()
			bindings_changed.emit()
			preset_wanted.emit(preset),
	)


## Whether pad [param code] is a trigger-layer slot holding Jump under a base button that holds Jump.
func _is_locked_jump(code: int) -> bool:
	var layer: int = KeyMapData.PAD_RT_LAYER if code >= KeyMapData.PAD_RT_LAYER else KeyMapData.PAD_LT_LAYER
	if code < KeyMapData.PAD_LT_LAYER:
		return false
	var base: int = KeyMapData.PAD_LAYERED[code - layer] if code - layer < KeyMapData.PAD_LAYERED.size() else -1
	return base >= 0 and settings.controller.get_binding(code) == JUMP and settings.controller.get_binding(base) == JUMP


## The key (scan code; a pad code in the controller view) whose slot is under [param at], −1 for none.
func _get_key_at(at: Vector2) -> int:
	var positions: Dictionary[int, Vector2] = PAD_SLOT_POSITIONS if view == View.CONTROLLER else SLOT_POSITIONS
	for scan: int in positions:
		if Rect2(positions[scan], KeySlot.SIZE).has_point(at):
			return scan
	return -1


## The palette slot under [param at], −1 for none.
func _get_palette_at(at: Vector2) -> int:
	for slot: Node in get_node(PALETTE).get_children():
		var control := slot as Control
		if Rect2(control.position, KeySlot.SIZE).has_point(at):
			return control.get_index()
	return -1
