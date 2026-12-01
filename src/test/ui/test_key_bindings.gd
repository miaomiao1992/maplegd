## The key binding windows on the Classic default key map: the Keyboard
## Settings window (ui/key_binding_window.gd, KeyBindings.tscn) in both views,
## the quick slot (ui/quick_slot_window.gd, QuickSlot.tscn) in two and three
## rows, the Quick Slot Keys dialog and the Default Key Setting dialog.
extends "res://test/fixtures/cw_test.gd"

const UiHelpers: GDScript = preload("res://test/ui/ui_helpers.gd")
const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")

var _character: Dictionary


func before_all() -> void:
	super()
	UiFixtures.redirect_options()
	_character = UiFixtures.make_character()


func after_all() -> void:
	UiFixtures.restore_options()


func _open_bindings() -> KeyBindingWindow:
	var window: KeyBindingWindow = KeyBindingWindow.create()
	window.inventory = _character["inventory"]
	window.stats = _character["stats"]
	window.settings = KeySettingsData.classic()
	await UiFixtures.show(self, window)
	window.refresh()
	await wait_process_frames(1)
	return window


func test_keyboard_view_look() -> void:
	var window: KeyBindingWindow = await _open_bindings()
	assert_eq(window.view, KeyBindingWindow.View.KEYBOARD)
	assert_snapshot("ui/key_bindings/keyboard", UiHelpers.summarize(window))


func test_controller_view_look() -> void:
	var window: KeyBindingWindow = await _open_bindings()
	window.select_view(KeyBindingWindow.View.CONTROLLER)
	await wait_process_frames(1)
	assert_eq(window.get_key_map(), window.settings.controller)
	assert_snapshot("ui/key_bindings/controller", UiHelpers.summarize(window))


func test_other_preset_shows_its_map() -> void:
	var window: KeyBindingWindow = await _open_bindings()
	window.show_preset(1)
	await wait_process_frames(1)
	assert_eq(window.get_key_map(), window.settings.presets[1])


func _open_quick_slot(three_rows: bool) -> QuickSlotWindow:
	var window: QuickSlotWindow = QuickSlotWindow.create()
	window.inventory = _character["inventory"]
	window.stats = _character["stats"]
	window.settings = KeySettingsData.classic()
	window.three_rows = three_rows
	await UiFixtures.show(self, window)
	window.refresh()
	await wait_process_frames(1)
	return window


func test_quick_slot_two_rows() -> void:
	var window: QuickSlotWindow = await _open_quick_slot(false)
	assert_snapshot("ui/key_bindings/quick_slot_2_rows", UiHelpers.summarize(window))


func test_quick_slot_three_rows() -> void:
	var window: QuickSlotWindow = await _open_quick_slot(true)
	assert_snapshot("ui/key_bindings/quick_slot_3_rows", UiHelpers.summarize(window))


func test_quick_slot_keys_dialog() -> void:
	var dialog: QuickSlotKeysDialog = QuickSlotKeysDialog.create()
	dialog.visible = false
	await UiFixtures.show(self, dialog)
	dialog.open(KeySettingsData.classic().quick_slot_keys, false)
	await wait_process_frames(1)
	assert_true(dialog.visible)
	assert_eq(dialog.position, ((UiFixtures.SCREEN - dialog.size) / 2.0).floor(), "centered")
	assert_snapshot("ui/key_bindings/quick_slot_keys_2_rows", UiHelpers.summarize(dialog))
	dialog.open(KeySettingsData.classic().quick_slot_keys, true)
	await wait_process_frames(1)
	assert_snapshot("ui/key_bindings/quick_slot_keys_3_rows", UiHelpers.summarize(dialog))


func test_default_key_dialog() -> void:
	var dialog: DefaultKeyDialog = DefaultKeyDialog.create()
	await UiFixtures.show(self, dialog)
	assert_snapshot("ui/key_bindings/default_key_dialog", UiHelpers.summarize(dialog))


## An item on its cooldown shows the sweep and the seconds left on the quick slot, looked up by its shared group
## (live: "24" over a potion).
func test_quick_slot_item_shows_its_cooldown() -> void:
	var slot := KeySlot.new()
	slot.quick_slot = true
	slot.inventory = { ItemData.Tab.USE: { 1: [2000006, 5] } } as Dictionary[int, Dictionary]
	slot.item_cooldowns = { 2000004: [Time.get_ticks_msec() + 24500, 30000] } as Dictionary[int, Array]
	slot.binding = [KeyMapData.Type.ITEM, 2000006]
	add_child_autofree(slot)
	await wait_process_frames(2)
	assert_true(slot._sweep.visible, "the sweep")
	var shown: int = slot._number_digits.filter(
		func(digit: TextureRect) -> bool:
			return digit.visible,
	).size()
	assert_eq(shown, 2, "two seconds digits")


## The quick slot's key label is drawn over the icon and the count and under the cooldown's sweep and digits
## (ui-drawing.md "Quick Slot", draw order); an empty slot shows it too.
func test_quick_slot_key_label_sits_under_the_cooldown() -> void:
	var slot := KeySlot.new()
	slot.quick_slot = true
	slot.key_label = Assets.ui_layout("QuickSlot").get_named_frame("key", "79").texture
	add_child_autofree(slot)
	await wait_process_frames(2)
	assert_true(slot._label.visible, "an empty slot shows its key")
	assert_eq(slot._label.position, KeySlot.KEY_LABEL_AT)
	slot.inventory = { ItemData.Tab.USE: { 1: [2000006, 5] } } as Dictionary[int, Dictionary]
	slot.item_cooldowns = { 2000004: [Time.get_ticks_msec() + 24500, 30000] } as Dictionary[int, Array]
	slot.binding = [KeyMapData.Type.ITEM, 2000006]
	await wait_process_frames(2)
	assert_true(slot._label.visible)
	assert_gt(slot._label.get_index(), slot._icon.get_index(), "over the icon")
	assert_gt(slot._label.get_index(), slot._count_digits[-1].get_index(), "over the count")
	assert_lt(slot._label.get_index(), slot._sweep.get_index(), "under the sweep")
	assert_lt(slot._label.get_index(), slot._number_digits[0].get_index(), "under the digits")


## Hovering a quick slot shows its skill's or item's tooltip, and leaving hides it (live).
func test_quick_slot_shows_tool_tips() -> void:
	var window: QuickSlotWindow = await _open_quick_slot(false)
	var layer: Control = add_child_autofree(UiFixtures.make_screen())
	window.tool_tip_layer = layer
	var first: KeySlot = window.get_node(QuickSlotWindow.SLOTS).get_child(0)
	var second: KeySlot = window.get_node(QuickSlotWindow.SLOTS).get_child(1)
	var map: KeyMapData = window.settings.get_active()
	map.bindings[window.call(&"_get_code_at", first.position + Vector2(5, 5))] = [KeyMapData.Type.SKILL, 1001000]
	map.bindings[window.call(&"_get_code_at", second.position + Vector2(5, 5))] = [KeyMapData.Type.ITEM, 2000000]
	var motion := InputEventMouseMotion.new()
	motion.position = first.position + Vector2(5, 5)
	window.call(&"_gui_input", motion)
	assert_is(layer.get_child(0), SkillToolTip, "the skill's")
	motion.position = second.position + Vector2(5, 5)
	window.call(&"_gui_input", motion)
	await wait_process_frames(1)
	assert_eq(layer.get_child_count(), 1)
	assert_is(layer.get_child(0), ItemToolTip, "the item's")
	window.mouse_exited.emit()
	await wait_process_frames(1)
	assert_eq(layer.get_child_count(), 0, "gone on leaving")


## Cross style: LT / RT copies of Jump draw gray and stay locked; taking Jump off A and putting it back keeps them
## (ui.md "Controller" 7f).
func test_quick_slot_jump_copies() -> void:
	var window: QuickSlotWindow = await _open_quick_slot(false)
	var pad: KeyMapData = window.settings.controller
	var jump: Array = [KeyMapData.Type.ACTION, KeyMapData.ACTION_JUMP]
	var lt_a: int = KeyMapData.get_pad_code(KeyMapData.Pad.A, KeyMapData.PAD_LT_LAYER)
	assert_eq(pad.get_binding(lt_a), jump, "precondition: LT+A is Jump by default")
	window.show_pad(true, KeyMapData.PAD_LT_LAYER)
	var slot: KeySlot = window.get_node(QuickSlotWindow.PAD_SLOTS).get_node("Pad%d" % KeyMapData.Pad.A)
	assert_true(slot.gray_copy, "the LT copy is gray")
	window.show_pad(true, 0)
	KeyDrag.start(jump.duplicate())
	window.call(&"_drop_on_pad", KeyMapData.Pad.A)
	KeyDrag.end()
	assert_eq(pad.get_binding(KeyMapData.Pad.A), jump)
	assert_eq(pad.get_binding(lt_a), jump, "the LT copy stays")
	assert_eq(pad.get_binding(KeyMapData.get_pad_code(KeyMapData.Pad.A, KeyMapData.PAD_RT_LAYER)), jump, "and RT")
	assert_true(KeyMapData.is_locked_jump(pad, lt_a), "locked under its base")
	# Pressing the gray copy picks up the base button's Jump (live).
	window.show_pad(true, KeyMapData.PAD_LT_LAYER)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = slot.position + Vector2(5, 5)
	window.call(&"_gui_input", press)
	assert_true(KeyDrag.is_carrying(), "picked up")
	window.show_pad(true, 0)
	window.call(&"_drop_on_pad", KeyMapData.Pad.B)
	KeyDrag.end()
	assert_eq(pad.get_binding(KeyMapData.Pad.B), jump, "moved to B")
	assert_eq(pad.get_binding(KeyMapData.Pad.A), [KeyMapData.Type.NONE, 0], "off A, the base")
