## The inventory window (ui/item_window.gd, Item.tscn) filled with the fixture
## character: its look on every tab, the mesos, the tabs' states and the
## Gather / Sort buttons (disabled while dead).
extends "res://test/fixtures/cw_test.gd"

const UiHelpers: GDScript = preload("res://test/ui/ui_helpers.gd")
const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")

var _character: Dictionary
var _saved_slot_counts: Dictionary[int, int] = { }


func before_all() -> void:
	super()
	UiFixtures.redirect_options()
	_character = UiFixtures.make_character()


func after_all() -> void:
	UiFixtures.restore_options()


func before_each() -> void:
	_saved_slot_counts = ItemWindow.slot_counts.duplicate()
	ItemWindow.slot_counts.clear()
	ItemWindow.scroll_rows.clear()


func after_each() -> void:
	ItemWindow.slot_counts = _saved_slot_counts


func _open() -> ItemWindow:
	var screen: Control = add_child_autofree(UiFixtures.make_screen())
	var window: ItemWindow = ItemWindow.create()
	window.inventory = _character["inventory"]
	window.stats = _character["stats"]
	window.tool_tip_layer = screen
	screen.add_child(window)
	await wait_process_frames(2)
	return window


func test_window_size_and_place() -> void:
	var window: ItemWindow = await _open()
	assert_eq(window.size, Vector2(209, 289), "Item.img backgrnd's size")
	# ui.md 11: window id 0 opens at (30, 30).
	assert_eq(window.position, ItemWindow.DEFAULT_POSITION)


func test_meso_shows_grouped_digits() -> void:
	var window: ItemWindow = await _open()
	assert_true(UiHelpers.shows_text(window, "1,234,567"), "mesos with commas")


func test_every_tab_look() -> void:
	var window: ItemWindow = await _open()
	for tab: int in [
		ItemData.Tab.EQUIP,
		ItemData.Tab.USE,
		ItemData.Tab.SETUP,
		ItemData.Tab.ETC,
		ItemData.Tab.CASH,
		ItemData.Tab.DECO,
	]:
		window.select_tab(tab)
		await wait_process_frames(1)
		assert_eq(window.current_tab, tab)
		assert_snapshot("ui/item_window/tab_%d" % tab, UiHelpers.summarize(window))


func test_stack_count_draws_item_no_digits() -> void:
	var window: ItemWindow = await _open()
	window.select_tab(ItemData.Tab.USE)
	await wait_process_frames(1)
	var summary: String = UiHelpers.summarize(window)
	# Slot 1 (8, 50) holds 50 Red Potions: Basic's ItemNo "5" and "0" glyphs
	# touching at the slot's (0, 20) (ui-windows.md 2).
	assert_string_contains(summary, "8,70 8x11 texture res://assets_cw/ui/Basic.png@391,447,8x11")
	assert_string_contains(summary, "16,70 8x11 texture res://assets_cw/ui/Basic.png@351,447,8x11")


func test_gather_and_sort_disabled_while_dead() -> void:
	var window: ItemWindow = await _open()
	var alive: PackedStringArray = UiHelpers.button_states(window)
	window.is_dead = func() -> bool:
		return true
	window.refresh()
	await wait_process_frames(1)
	var dead: PackedStringArray = UiHelpers.button_states(window)
	assert_eq(alive.size(), dead.size(), "the same buttons show")
	var newly_disabled: int = 0
	for index: int in alive.size():
		if alive[index].ends_with(" enabled") and dead[index].ends_with(" disabled"):
			newly_disabled += 1
	assert_eq(newly_disabled, 2, "Gather and Sort only")
	assert_snapshot("ui/item_window/dead_buttons", "\n".join(dead))


func test_more_slots_scroll() -> void:
	ItemWindow.slot_counts[ItemData.Tab.USE] = 48
	var window: ItemWindow = await _open()
	window.select_tab(ItemData.Tab.USE)
	await wait_process_frames(1)
	assert_snapshot("ui/item_window/use_48_slots", UiHelpers.summarize(window))


func _tab_press(button: MouseButton) -> InputEventMouseButton:
	var press := InputEventMouseButton.new()
	press.button_index = button
	press.pressed = true
	press.position = Vector2(8, 8)
	return press


## A right or middle press on a tab ends the palette's use mode, as a press
## elsewhere in the window does (5b39556: the window gets the tab's non-left
## presses); a left press on a tab only switches tabs and keeps the mode.
func test_non_left_press_on_a_tab_ends_the_palette_mode() -> void:
	var window: ItemWindow = await _open()
	var tabs: Array[Node] = window.get_node(ItemWindow.TABS).get_children()
	for button: MouseButton in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		window.start_palette_mode(1, Palettes.MYSTERY_PALETTE)
		assert_ne(GameCursor.forced_state, -1, "the palette cursor shows")
		(tabs[2] as UiTab).gui_input.emit(_tab_press(button))
		assert_eq(GameCursor.forced_state, -1, "button %d ends the use mode" % button)
	window.start_palette_mode(1, Palettes.MYSTERY_PALETTE)
	(tabs[2] as UiTab).gui_input.emit(_tab_press(MOUSE_BUTTON_LEFT))
	assert_ne(GameCursor.forced_state, -1, "a left press is the tab's own")
	window.end_palette_mode()
	assert_eq(GameCursor.forced_state, -1)


## Every palette's use mode moves the window to the Deco tab, where its targets are (the project owner's choice;
## live keeps the tab it was on).
func test_a_palette_mode_switches_to_the_deco_tab() -> void:
	var window: ItemWindow = await _open()
	for palette_id: int in [Palettes.MYSTERY_PALETTE, Palettes.PREMIUM_PALETTE, Palettes.PALETTE_CLEANSER]:
		window.select_tab(ItemData.Tab.CASH)
		await wait_process_frames(1)
		window.start_palette_mode(1, palette_id)
		await wait_process_frames(1)
		assert_eq(window.current_tab, ItemData.Tab.DECO, "palette %d shows the Deco tab" % palette_id)
		assert_ne(GameCursor.forced_state, -1, "the palette cursor shows")
		window.end_palette_mode()
	assert_eq(GameCursor.forced_state, -1)


## Pushes a mouse wheel step through the viewport at [param at] (window
## coordinates of the root viewport).
func _push_wheel(at: Vector2, down: bool) -> void:
	for pressed: bool in [true, false]:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = pressed
		wheel.position = at
		wheel.global_position = at
		get_viewport().push_input(wheel)


## The wheel over a tab scrolls the window exactly once: the tab doesn't take
## it, Godot passes it up to the window (b57f176 doesn't forward it again).
func test_wheel_over_a_tab_scrolls_once() -> void:
	ItemWindow.slot_counts[ItemData.Tab.USE] = 48
	var window: ItemWindow = await _open()
	window.select_tab(ItemData.Tab.USE)
	await wait_process_frames(1)
	var bar: UiScrollBar = window.get_node(ItemWindow.SCROLL_BAR)
	assert_gt(bar.total, ItemWindow.ROWS, "the tab scrolls")
	assert_eq(bar.first, 0)
	var tab: Control = window.get_node(ItemWindow.TABS).get_child(1)
	var over_tab: Vector2 = get_viewport().get_screen_transform() * tab \
			.get_global_rect() \
			.get_center()
	_push_wheel(over_tab, true)
	await wait_process_frames(1)
	assert_eq(bar.first, 1, "one step, not two")
	_push_wheel(over_tab, false)
	await wait_process_frames(1)
	assert_eq(bar.first, 0)


## The summoned pet's Cash slot has the #BBCCDD fill under its icon, only on the Cash tab (RE 2026-10-28).
func test_summoned_pet_slot_fill() -> void:
	var window: ItemWindow = await _open()
	var frame: Control = window.get_node(ItemWindow.ACTIVE_PET_FILL)
	window.active_pet_slot = 2
	window.select_tab(ItemData.Tab.CASH)
	await wait_process_frames(1)
	assert_true(frame.visible, "on the Cash tab")
	var slot: Control = window.get_node(ItemWindow.SLOTS).get_child(1)
	assert_eq(frame.position, window.get_node(ItemWindow.SLOTS).position + slot.position)
	assert_lt(frame.get_index(), window.get_node(ItemWindow.SLOTS).get_index(), "under the icons")
	window.select_tab(ItemData.Tab.USE)
	await wait_process_frames(1)
	assert_false(frame.visible, "not on other tabs")
	window.active_pet_slot = 0
	window.select_tab(ItemData.Tab.CASH)
	await wait_process_frames(1)
	assert_false(frame.visible, "no pet out")


## Equipment can't be put on during the battle lock (the 5 s after an attack or hit).
func test_no_equipping_during_the_battle_lock() -> void:
	var window: ItemWindow = await _open()
	var equips: Dictionary = window.inventory.get(ItemData.Tab.EQUIP, { })
	var slot: int = 0
	for at: int in equips:
		if at > 0:
			slot = at
			break
	assert_gt(slot, 0, "the fixture has an equip in the bag")
	window.is_battle_locked = func() -> bool:
		return true
	watch_signals(window)
	window.try_equip(slot)
	assert_signal_not_emitted(window, "move_requested", "refused while locked")


## A key bound to pet food feeds the pet, as a double-click does.
func test_a_pet_food_key_feeds_the_pet() -> void:
	var window: ItemWindow = await _open()
	var use_tab: Dictionary = window.inventory[ItemData.Tab.USE]
	var saved: Variant = use_tab.get(24, null)
	use_tab[24] = [Pets.FOOD_FIRST, 5]
	var fed: Array = []
	window.pet_food_used.connect(
		func(slot: int, item_id: int) -> void:
			fed.append([slot, item_id]),
	)
	window.use_item_id(Pets.FOOD_FIRST)
	assert_eq(fed, [[24, Pets.FOOD_FIRST]])
	if saved == null:
		use_tab.erase(24)
	else:
		use_tab[24] = saved


## Each tab comes back where it was scrolled to, also in a window made anew (until the game is closed or a logout).
func test_tabs_remember_their_scroll() -> void:
	ItemWindow.slot_counts[ItemData.Tab.USE] = 48
	ItemWindow.slot_counts[ItemData.Tab.ETC] = 96
	var window: ItemWindow = await _open()
	var bar: UiScrollBar = window.get_node(ItemWindow.SCROLL_BAR)
	window.select_tab(ItemData.Tab.USE)
	bar.set_range(bar.total, ItemWindow.ROWS, 2)
	window.call(&"_show_slots")
	window.select_tab(ItemData.Tab.ETC)
	assert_eq(bar.first, 0, "a tab not scrolled yet starts at the top")
	bar.set_range(bar.total, ItemWindow.ROWS, 7)
	window.call(&"_show_slots")
	window.select_tab(ItemData.Tab.USE)
	assert_eq(bar.first, 2)
	window.select_tab(ItemData.Tab.ETC)
	assert_eq(bar.first, 7)
	var again: ItemWindow = await _open()
	again.select_tab(ItemData.Tab.ETC)
	assert_eq((again.get_node(ItemWindow.SCROLL_BAR) as UiScrollBar).first, 7, "a new window")
	ItemWindow.scroll_rows.clear()
