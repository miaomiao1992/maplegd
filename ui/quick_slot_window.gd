## The quick slot (decomp/spec/ui-drawing.md "Quick slot", ui-windows.md 34; UI/QuickSlot.img), on its scene
## (res://ui/<client>/QuickSlot.tscn): the image's backgrounds plus the nodes [method build_extras] adds (twelve
## [KeySlot]s and their key labels). It sits at the status bar's origin + "vector:offset", behind the bar, and shows
## the active preset's bindings of the character's quick-slot keys: in 2-row mode slots 0-7 at
## (65 + 35(i % 4), 41 + 34(i / 4)) on "layer:backgrnd"; in 3-row mode (the Quick Slot Keys dialog's option) slots
## 0-11 on "layer:3row_background", data row r drawn at visual row (r + 1) % 3 (so slots 8-11 are on top, at y 7).
## Each key's label ("key/<code>", the right-hand keys reusing the left-hand labels) is at the slot + (2, 2). An item
## the inventory has none of is grayed, a skill the character can't use shows its disabled icon. It is shown by
## default; the Quick Slot function, the bar's QuickSlot button (show) and QuickSlotD button (hide) slide it in and
## out over "hideAnimDuration" (200 ms; assumed: down behind the bar), a toggle mid-slide being ignored.
## Skills on their server cooldown show the sweep and the time left ([KeySlot]). In the cross style (ui.md
## "Controller" 6: a pad active and D-Pad Slots Always Cross-Style, or not Always Standard in controller mode) it
## shows "layer:controller_background" instead, with eight pad slots in two diamonds (D-pad up (37, 12), down
## (37, 44), left (3, 28), right (71, 28); Y (140, 12), A (140, 44), X (106, 28), B (174, 28); the slots' top-left at
## the background's point − (0, 10)) holding the current trigger layer's bindings, no key labels, and "LT" / "RT"
## ("-" with neither) centered on "vector:trigger", part of the background (under the icons). Not yet: the
## cooldown's ending effect and the Final Attack highlight ("triggerEffect").
class_name QuickSlotWindow
extends Control

## It started sliding in ([param is_shown]) or out.
signal shown_changed(is_shown: bool)
## A carried skill or item was dropped on a slot: bind these keys in the active preset (sent at once).
signal bindings_dropped(changes: Dictionary)
## The same on a cross-style pad slot: these controller-map codes (sent at once).
signal pad_bindings_dropped(changes: Dictionary)

const UI_NAME: String = "QuickSlot"
const SHOWN: Array[String] = ["layer_backgrnd", "layer_3row_background"]
const TWO_ROWS_BACKGROUND: NodePath = ^"layer_backgrnd"
const THREE_ROWS_BACKGROUND: NodePath = ^"layer_3row_background"
const SLOTS: NodePath = ^"Slots"
const LABELS: NodePath = ^"Labels"
const OFFSET: String = "vector:offset"
const SECOND_ROW_OFFSET: String = "2ndRowOffset"
const HIDE_DURATION: String = "hideAnimDuration"
const SLOT_ORIGIN := Vector2(65, 7)
const SLOT_PITCH := Vector2(35, 34)
const COLUMNS: int = 4
const TWO_ROW_SLOTS: int = 8
const THREE_ROW_SLOTS: int = 12
const LABEL_AT := Vector2(2, 2)
const LABEL_ALIASES: Dictionary[int, int] = { 54: 42, 89: 29, 90: 56 }
const KEY_LABELS: String = "key"
const KEY_BINDINGS_UI: String = "KeyBindings"
const WINDOW_SIZE := Vector2(209, 114)
const CONTROLLER_BACKGROUND: NodePath = ^"layer_controller_background"
const PAD_SLOTS: NodePath = ^"PadSlots"
const TRIGGER_TEXT: NodePath = ^"TriggerText"
## The cross style's slots: pad button → its point from the background's top-left.
const PAD_SLOT_AT: Dictionary[int, Vector2] = {
	KeyMapData.Pad.UP: Vector2(37, 12),
	KeyMapData.Pad.DOWN: Vector2(37, 44),
	KeyMapData.Pad.LEFT: Vector2(3, 28),
	KeyMapData.Pad.RIGHT: Vector2(71, 28),
	KeyMapData.Pad.Y: Vector2(140, 12),
	KeyMapData.Pad.A: Vector2(140, 44),
	KeyMapData.Pad.X: Vector2(106, 28),
	KeyMapData.Pad.B: Vector2(174, 28),
}
## The slots sit this far from their points over the background (fitted to a live 2x capture, M).
const PAD_SLOT_SHIFT := Vector2(0, -10)
const TRIGGER_POINT: String = "vector:trigger"
## The trigger names shown for the LT / RT layers (the pad's own: [method ControllerInput.get_trigger_names]).
var trigger_names: Array = ["LT", "RT"]
## The trigger label (fType 11): #FF9900 Arial 12, centered on the trigger point; "-" with no layer.
const TRIGGER_COLOR := UiColors.HIGHLIGHT
const NO_TRIGGER: String = "-"
const TRIGGER_FONT_SIZE: int = 12
## A hovered slot's tooltip sits at the cursor + this, kept on the screen (as the skill window's).
const TOOL_TIP_FROM_MOUSE := Vector2(0, 20)

@export var layout: UiLayoutData
var settings: KeySettingsData
var inventory: Dictionary[int, Dictionary] = { }
var stats: CharacterStats
## Skills on their server cooldown (the field's; see [member KeySlot.cooldowns]).
var cooldowns: Dictionary[int, Array] = { }
## Items on their cooldown (the inventory's; see [member KeySlot.item_cooldowns]).
var item_cooldowns: Dictionary[int, Array] = { }
var three_rows: bool = false
## The cross style is shown (controller mode with D-Pad Slots Auto-Switch, or Always Cross-Style).
var cross_style: bool = false
## The trigger layer the pad slots show (0, [constant KeyMapData.PAD_LT_LAYER] or [constant KeyMapData.PAD_RT_LAYER]).
var pad_layer: int = 0
## Shown (or sliding in).
var shown: bool = true
## Where the hovered slot's skill or item tooltip goes (the HUD's popups).
var tool_tip_layer: Control
var _tool_tip: Control
var _tool_tip_binding: Array = []

## The slide's progress: 0 fully in, 1 fully out.
var _slide: float = 0.0


static func create() -> QuickSlotWindow:
	var window := UiSceneBuilder.instantiate(UI_NAME) as QuickSlotWindow
	if window != null:
		return window
	window = QuickSlotWindow.new()
	window.layout = Assets.ui_layout(UI_NAME)
	if window.layout != null:
		UiSceneBuilder.build(window.layout, window)
		window.build_extras()
	return window


## Adds the nodes the image doesn't have, so the scene holds them: twelve key slots and their labels; the image's
## other pieces (the controller background, cooldown and trigger art, key labels) are hidden.
func build_extras() -> void:
	for child: Node in get_children():
		(child as CanvasItem).visible = String(child.name) in SHOWN
	size = WINDOW_SIZE
	var slots := Control.new()
	slots.name = String(SLOTS)
	slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(slots)
	var labels := Control.new()
	labels.name = String(LABELS)
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(labels)
	for index: int in THREE_ROW_SLOTS:
		var slot := KeySlot.new()
		slot.name = "Slot%d" % index
		slot.quick_slot = true
		slots.add_child(slot)
		var label := TextureRect.new()
		label.name = "Slot%d" % index
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		labels.add_child(label)
	var pad_slots := Control.new()
	pad_slots.name = String(PAD_SLOTS)
	pad_slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad_slots.visible = false
	add_child(pad_slots)
	var background: SpriteData = layout.get_canvas("layer:controller_background") if layout != null else null
	var corner: Vector2 = -Vector2(background.origin) if background != null else Vector2.ZERO
	for button: int in PAD_SLOT_AT:
		var slot := KeySlot.new()
		slot.name = "Pad%d" % button
		slot.quick_slot = true
		slot.position = corner + PAD_SLOT_AT[button] + PAD_SLOT_SHIFT
		pad_slots.add_child(slot)
	var trigger_at := Vector2(layout.get_vector(TRIGGER_POINT)) if layout != null else Vector2.ZERO
	var text := UiText.new()
	text.name = String(TRIGGER_TEXT)
	text.font = Assets.ui_font(TRIGGER_FONT_SIZE)
	text.font_size = TRIGGER_FONT_SIZE
	text.color = TRIGGER_COLOR
	text.position = corner + trigger_at
	pad_slots.add_child(text)
	# Part of the background: under the slots' icons.
	pad_slots.move_child(text, 0)


## The cursor over the quick slot (decomp/spec/ui.md 29): the item-slot hand over a filled slot.
func get_cursor_state(at: Vector2) -> int:
	for node: Node in get_node(SLOTS).get_children() + get_node(PAD_SLOTS).get_children():
		var slot := node as KeySlot
		if (
			slot != null and slot.is_visible_in_tree() and Rect2(slot.position, KeySlot.SIZE).has_point(at)
			and int(slot.binding[0]) != KeyMapData.Type.NONE
		):
			return GameCursor.ITEM_SLOT
	return GameCursor.NORMAL


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_exited.connect(_hide_tool_tip)
	visibility_changed.connect(_hide_tool_tip)
	tree_exiting.connect(_hide_tool_tip)
	var key_bindings: UiLayoutData = Assets.ui_layout(KEY_BINDINGS_UI)
	for slot: Node in get_node(SLOTS).get_children() + get_node(PAD_SLOTS).get_children():
		if slot is KeySlot:
			(slot as KeySlot).layout = key_bindings
			# Not kept in the scene (a plain property).
			(slot as KeySlot).quick_slot = true
	refresh()


## Shows the cross style ([param cross]) with trigger layer [param layer]'s bindings, or the key style.
func show_pad(cross: bool, layer: int, names: Array = ["LT", "RT"]) -> void:
	trigger_names = names
	cross_style = cross
	pad_layer = layer
	refresh()


## The bar's origin; the window keeps "vector:offset" from it.
func place(bar_origin: Vector2) -> void:
	position = bar_origin + Vector2(layout.get_vector(OFFSET)) + Vector2(0, _slide * WINDOW_SIZE.y)


## Slides in ([param slide_in]) or out; ignored while a slide runs.
func set_shown(slide_in: bool) -> void:
	if _slide > 0.0 and _slide < 1.0:
		return
	shown = slide_in
	set_process(true)
	shown_changed.emit(shown)


## Shows or hides the window at once (no slide: a loaded setting).
func set_shown_at_once(slide_in: bool) -> void:
	var target: float = 0.0 if slide_in else 1.0
	position.y += (target - _slide) * WINDOW_SIZE.y
	_slide = target
	visible = _slide < 1.0
	set_process(false)
	if slide_in != shown:
		shown = slide_in
		shown_changed.emit(shown)


func toggle() -> void:
	set_shown(not shown)


func _process(delta: float) -> void:
	var duration: float = float(layout.get_value(HIDE_DURATION, 200)) / 1000.0
	var target: float = 0.0 if shown else 1.0
	var before: float = _slide
	_slide = move_toward(_slide, target, delta / duration)
	if _slide != before:
		position.y += (_slide - before) * WINDOW_SIZE.y
	visible = _slide < 1.0
	if _slide == target:
		set_process(false)


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		_update_tool_tip(motion.position)
		return
	var button := event as InputEventMouseButton
	if button == null:
		return
	_hide_tool_tip()
	# Right-click (on button up) unbinds a filled slot at once.
	if not button.pressed and button.button_index == MOUSE_BUTTON_RIGHT and not KeyDrag.is_carrying():
		var code: int = _get_code_at(button.position)
		if code >= 0 and int(_get_map().get_binding(code)[0]) != KeyMapData.Type.NONE:
			_unbind(code, cross_style)
			accept_event()
		return
	if not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if not KeyDrag.is_carrying():
		# A press on a filled slot picks its binding up; it stays on its key until dropped.
		var code: int = _get_code_at(button.position)
		# A locked Jump copy picks up its base button's Jump (the user, live 2026-11-02).
		if cross_style and KeyMapData.is_locked_jump(settings.controller, code):
			code = KeyMapData.get_base_code(code)
		if code >= 0 and int(_get_map().get_binding(code)[0]) != KeyMapData.Type.NONE:
			_pick_up(_get_map().get_binding(code), code, cross_style)
			accept_event()
		return
	if cross_style:
		for slot: Node in get_node(PAD_SLOTS).get_children():
			var pad_slot := slot as KeySlot
			if pad_slot != null and Rect2(pad_slot.position, KeySlot.SIZE).has_point(button.position):
				_drop_on_pad(int(String(pad_slot.name).trim_prefix("Pad")))
				accept_event()
				return
		return
	for slot: Node in get_node(SLOTS).get_children():
		var control := slot as Control
		if control.visible and Rect2(control.position, KeySlot.SIZE).has_point(button.position):
			_drop_on(control.get_index())
			accept_event()
			return


## The key (a scan code, or a pad code in cross style) of the slot under [param at], −1 for none.
func _get_code_at(at: Vector2) -> int:
	if cross_style:
		for slot: Node in get_node(PAD_SLOTS).get_children():
			var pad_slot := slot as KeySlot
			if pad_slot != null and Rect2(pad_slot.position, KeySlot.SIZE).has_point(at):
				return KeyMapData.get_pad_code(int(String(pad_slot.name).trim_prefix("Pad")), pad_layer)
		return -1
	for slot: Node in get_node(SLOTS).get_children():
		var control := slot as Control
		if control.visible and Rect2(control.position, KeySlot.SIZE).has_point(at):
			var key: int = settings.quick_slot_keys[control.get_index()]
			return int(KeyMapData.SHARED_KEYS.get(key, key))
	return -1


## The map the slots show: the controller map in cross style, else the active preset.
func _get_map() -> KeyMapData:
	return settings.controller if cross_style else settings.get_active()


## Carries [param binding] off key [param code] (of the controller map with [param pad]); dropped off any key, it
## unbinds from there.
func _pick_up(binding: Array, code: int, pad: bool) -> void:
	Sfx.play(self, ItemWindow.DRAG_START_SOUND)
	KeyDrag.start(
		binding,
		func() -> void:
			if not KeyDrag.taken:
				var map: KeyMapData = settings.controller if pad else settings.get_active()
				if map.get_binding(code) == binding:
					_unbind(code, pad),
		true,
	)


## Unbinds key [param code] (of the controller map with [param pad]) and sends it at once.
func _unbind(code: int, pad: bool) -> void:
	var map: KeyMapData = settings.controller if pad else settings.get_active()
	map.bindings.erase(code)
	if pad:
		pad_bindings_dropped.emit({ code: [KeyMapData.Type.NONE, 0] })
	else:
		bindings_dropped.emit({ code: [KeyMapData.Type.NONE, 0] })
	refresh()


## Binds the carried skill or item to quick slot [param index]'s key in the active preset (one key per binding); the
## key's old binding is picked up.
func _drop_on(index: int) -> void:
	var key_map: KeyMapData = settings.get_active()
	var carried: Array = KeyDrag.take()
	var changes: Dictionary = { }
	for other: int in key_map.find(int(carried[0]), int(carried[1])):
		if not KeyMapData.SHARED_KEYS.has(other):
			key_map.bindings.erase(other)
			changes[other] = [KeyMapData.Type.NONE, 0]
	var scan: int = int(KeyMapData.SHARED_KEYS.get(settings.quick_slot_keys[index], settings.quick_slot_keys[index]))
	var old: Array = key_map.get_binding(scan)
	key_map.bindings[scan] = carried
	changes[scan] = carried.duplicate()
	bindings_dropped.emit(changes)
	refresh()
	if int(old[0]) != KeyMapData.Type.NONE and old != carried:
		_pick_up(old, scan, false)


## Binds the carried skill or item to pad [param button] in the shown trigger layer (one button per binding in
## the controller map, sent at once as controller-map changes).
func _drop_on_pad(button: int) -> void:
	var pad_map: KeyMapData = settings.controller
	# A layer slot holding Jump under a Jump base button refuses the drop (ui.md "Controller" 7f).
	if KeyMapData.is_locked_jump(pad_map, KeyMapData.get_pad_code(button, pad_layer)):
		return
	var carried: Array = KeyDrag.take()
	var changes: Dictionary = { }
	for other: int in pad_map.find(int(carried[0]), int(carried[1])):
		pad_map.bindings.erase(other)
		changes[other] = [KeyMapData.Type.NONE, 0]
	var code: int = KeyMapData.get_pad_code(button, pad_layer)
	var old: Array = pad_map.get_binding(code)
	pad_map.bindings[code] = carried
	changes[code] = carried.duplicate()
	# Jump on a base button also goes on its LT and RT slots (ui.md "Controller" 7f; the user, 2026-11-02).
	if pad_layer == 0 and carried == [KeyMapData.Type.ACTION, KeyMapData.ACTION_JUMP]:
		for copy: int in KeyMapData.put_jump_copies(pad_map, button):
			changes[copy] = carried.duplicate()
	pad_bindings_dropped.emit(changes)
	refresh()
	if int(old[0]) != KeyMapData.Type.NONE and old != carried:
		_pick_up(old, code, true)


## Shows the active preset's quick-slot bindings (or the cross style's pad bindings).
func refresh() -> void:
	if not is_node_ready() or settings == null:
		return
	(get_node(PAD_SLOTS) as CanvasItem).visible = cross_style
	(get_node(CONTROLLER_BACKGROUND) as CanvasItem).visible = cross_style
	(get_node(SLOTS) as CanvasItem).visible = not cross_style
	(get_node(LABELS) as CanvasItem).visible = not cross_style
	if cross_style:
		(get_node(TWO_ROWS_BACKGROUND) as CanvasItem).visible = false
		(get_node(THREE_ROWS_BACKGROUND) as CanvasItem).visible = false
		_refresh_pad()
		return
	var key_map: KeyMapData = settings.get_active()
	var count: int = THREE_ROW_SLOTS if three_rows else TWO_ROW_SLOTS
	(get_node(TWO_ROWS_BACKGROUND) as CanvasItem).visible = not three_rows
	(get_node(THREE_ROWS_BACKGROUND) as CanvasItem).visible = three_rows
	var row_offset: float = 0.0 if three_rows else float(layout.get_value(SECOND_ROW_OFFSET, 34))
	for index: int in THREE_ROW_SLOTS:
		var slot: KeySlot = get_node(SLOTS).get_child(index)
		var label: TextureRect = get_node(LABELS).get_child(index)
		var used: bool = index < count and index < settings.quick_slot_keys.size()
		slot.visible = used
		label.visible = used
		if not used:
			continue
		@warning_ignore("integer_division")
		var row: int = index / COLUMNS
		var visual_row: int = (row + 1) % 3 if three_rows else row
		slot.position = SLOT_ORIGIN + Vector2(SLOT_PITCH.x * (index % COLUMNS), SLOT_PITCH.y * visual_row + row_offset)
		var scan: int = settings.quick_slot_keys[index]
		slot.inventory = inventory
		slot.stats = stats
		slot.cooldowns = cooldowns
		slot.item_cooldowns = item_cooldowns
		slot.binding = key_map.get_binding(scan)
		var label_frame: SpriteData = layout.get_named_frame(KEY_LABELS, str(LABEL_ALIASES.get(scan, scan)))
		label.texture = label_frame.texture if label_frame != null else null
		label.position = slot.position + LABEL_AT


## The cross style's slots: the shown layer's bindings; the trigger label ("-" with no layer).
func _refresh_pad() -> void:
	for button: int in PAD_SLOT_AT:
		var slot: KeySlot = get_node(PAD_SLOTS).get_node("Pad%d" % button)
		slot.inventory = inventory
		slot.stats = stats
		slot.cooldowns = cooldowns
		slot.item_cooldowns = item_cooldowns
		var code: int = KeyMapData.get_pad_code(button, pad_layer)
		slot.binding = settings.controller.get_binding(code)
		slot.gray_copy = KeyMapData.is_gray_jump(settings.controller, code)
	var text: UiText = get_node(PAD_SLOTS).get_node(TRIGGER_TEXT)
	match pad_layer:
		KeyMapData.PAD_LT_LAYER:
			text.text = str(trigger_names[0])
		KeyMapData.PAD_RT_LAYER:
			text.text = str(trigger_names[1])
		_:
			text.text = NO_TRIGGER
	# Centered on the trigger point's x (live), its top at the point.
	var center: Vector2 = _get_trigger_point()
	var width: float = (
		text.font.get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TRIGGER_FONT_SIZE).x
		if text.font != null
		else 0.0
	)
	text.position = Vector2(center.x - floorf(width / 2.0), center.y)


## "vector:trigger" in the window (from the background's top-left).
func _get_trigger_point() -> Vector2:
	var background: SpriteData = layout.get_canvas("layer:controller_background")
	var corner: Vector2 = -Vector2(background.origin) if background != null else Vector2.ZERO
	return corner + Vector2(layout.get_vector(TRIGGER_POINT))


## Shows the tooltip of the skill or item bound to the slot under [param at] (the user, live 2026-10-30), at the
## cursor; nothing while carrying a binding.
func _update_tool_tip(at: Vector2) -> void:
	var code: int = _get_code_at(at)
	var binding: Array = _get_map().get_binding(code) if code >= 0 and not KeyDrag.is_carrying() else []
	if binding != _tool_tip_binding:
		_hide_tool_tip()
		_tool_tip_binding = binding
		_tool_tip = _make_tool_tip(binding)
		if _tool_tip != null:
			tool_tip_layer.add_child(_tool_tip)
	if is_instance_valid(_tool_tip):
		_place_tool_tip()


func _make_tool_tip(binding: Array) -> Control:
	if tool_tip_layer == null or binding.is_empty():
		return null
	match int(binding[0]):
		KeyMapData.Type.SKILL:
			var skill: SkillData = Assets.skill(int(binding[1]))
			if skill != null:
				var level: int = int(stats.skills.get(skill.id, 0)) if stats != null else 0
				return SkillToolTip.show_skill(skill, level)
		KeyMapData.Type.ITEM:
			var item: ItemData = Assets.item(int(binding[1]))
			if item != null:
				return ItemToolTip.show_item(item, { }, stats)
	return null


## Puts the tooltip at the cursor + (0, 20), kept on the screen (CUIToolTip's clamp).
func _place_tool_tip() -> void:
	var screen: Vector2 = tool_tip_layer.get_viewport_rect().size
	var at: Vector2 = tool_tip_layer.get_local_mouse_position() + TOOL_TIP_FROM_MOUSE
	at = Vector2(
		clampf(at.x, 0.0, maxf(screen.x - _tool_tip.size.x - 1.0, 0.0)),
		clampf(at.y, 0.0, maxf(screen.y - _tool_tip.size.y - 1.0, 0.0)),
	)
	_tool_tip.position = at.floor()


func _hide_tool_tip() -> void:
	if is_instance_valid(_tool_tip):
		_tool_tip.queue_free()
	_tool_tip = null
	_tool_tip_binding = []
