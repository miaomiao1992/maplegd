## The equipment window (ui/equipment_window.gd, Equipment.tscn) on the
## fixture character: the Equip, Deco and Beauty pages, the worn items in
## their slots, the wearDisabled overlay of an unusable item, the Deco tab's
## EFFECTS button and the Effects Settings window it opens
## (ui/effect_settings_window.gd, EffectSettingsWindow.tscn).
extends "res://test/fixtures/cw_test.gd"

const UiHelpers: GDScript = preload("res://test/ui/ui_helpers.gd")
const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")

var _character: Dictionary


func before_all() -> void:
	super()
	UiFixtures.redirect_options()


func after_all() -> void:
	UiFixtures.restore_options()


func before_each() -> void:
	_character = UiFixtures.make_character()


func _open() -> EquipmentWindow:
	var window: EquipmentWindow = EquipmentWindow.create()
	window.inventory = _character["inventory"]
	window.stats = _character["stats"]
	await UiFixtures.show(self, window)
	window.refresh()
	await wait_process_frames(1)
	return window


func test_every_page_look() -> void:
	var window: EquipmentWindow = await _open()
	assert_eq(window.size, Vector2(174, 308), "backgrnd's size")
	for tab: int in EquipmentWindow.TAB_NAMES.size():
		window.select_tab(tab)
		await wait_process_frames(1)
		assert_eq(window.current_tab, tab)
		assert_snapshot("ui/equipment_window/page_%d" % tab, UiHelpers.summarize(window))


func test_worn_items_draw_their_icons() -> void:
	var window: EquipmentWindow = await _open()
	var summary: String = UiHelpers.summarize(window)
	for item_id: int in UiFixtures.EQUIPMENT:
		assert_string_contains(summary, "item/0%d.png" % item_id)


func test_unusable_item_shows_wear_disabled() -> void:
	# Below the hat's level 5 the worn hat gets the wearDisabled overlay
	# (items.md "Equipment" 8).
	var stats: CharacterStats = _character["stats"]
	var before: String = UiHelpers.summarize(await _open())
	stats.level = 3
	stats.compute_worn(_character["inventory"])
	assert_true(1002001 in stats.unusable_ids, "the hat is unusable now")
	var window: EquipmentWindow = await _open()
	var after: String = UiHelpers.summarize(window)
	assert_ne(before, after)
	assert_snapshot("ui/equipment_window/unusable_hat", after)


func test_effects_button_is_on_the_deco_tab_only() -> void:
	var window: EquipmentWindow = await _open()
	var button: TextureButton = window.get_node(EquipmentWindow.EFFECTS_BUTTON)
	assert_eq(button.position, Vector2(6, 286))
	assert_eq(button.size, Vector2(42, 16))
	watch_signals(window)
	for tab: int in EquipmentWindow.TAB_NAMES.size():
		window.select_tab(tab)
		assert_eq(button.is_visible_in_tree(), tab == EquipmentWindow.DECO_TAB, "tab %d" % tab)
	window.select_tab(EquipmentWindow.DECO_TAB)
	button.pressed.emit()
	assert_signal_emit_count(window, "effects_wanted", 1)


func test_effect_settings_window_look() -> void:
	var window: EffectSettingsWindow = EffectSettingsWindow.create()
	await UiFixtures.show(self, window)
	assert_eq(window.size, Vector2(229, 255), "effects/backgrnd's size")
	assert_snapshot("ui/equipment_window/effect_settings", UiHelpers.summarize(window))
	# Wearing two flags off.
	window.options = EffectOptions.with_flag(
		EffectOptions.with_flag(EffectOptions.ALL_ON, EffectOptions.Flag.WP_JUMP, false),
		EffectOptions.Flag.CAP,
		false,
	)
	await wait_process_frames(1)
	assert_snapshot("ui/equipment_window/effect_settings_two_off", UiHelpers.summarize(window))


func test_effect_settings_check_boxes_edit_a_copy() -> void:
	var window: EffectSettingsWindow = EffectSettingsWindow.create()
	await UiFixtures.show(self, window)
	var checks: Array[Node] = window.get_node(EffectSettingsWindow.CHECKS).get_children()
	assert_eq(checks.size(), EffectOptions.COUNT)
	# Each box sits in the middle of its check:… box, in flag order (the Hat row is above the Cape row).
	assert_eq(
		checks.map(
			func(check: Control) -> Vector2:
				return check.position,
		),
		[Vector2(177, 50), Vector2(177, 75), Vector2(177, 100), Vector2(177, 159), Vector2(177, 134)],
	)
	for flag: EffectOptions.Flag in EffectOptions.Flag.values():
		assert_true((checks[flag] as UiCheckBox).checked, "all on at first")
	watch_signals(window)
	# A click on a box toggles only that flag.
	(checks[EffectOptions.Flag.CAPE] as UiCheckBox).clicked.emit()
	assert_false(window.is_checked(EffectOptions.Flag.CAPE))
	assert_false((checks[EffectOptions.Flag.CAPE] as UiCheckBox).checked)
	for flag: EffectOptions.Flag in [
		EffectOptions.Flag.WP_NORMAL,
		EffectOptions.Flag.WP_JUMP,
		EffectOptions.Flag.WP_PARTICLE,
		EffectOptions.Flag.CAP,
	]:
		assert_true((checks[flag] as UiCheckBox).checked, "flag %d stays on" % flag)
	(checks[EffectOptions.Flag.WP_NORMAL] as UiCheckBox).clicked.emit()
	(checks[EffectOptions.Flag.CAPE] as UiCheckBox).clicked.emit()
	assert_eq(window.options, EffectOptions.with_flag(EffectOptions.ALL_ON, EffectOptions.Flag.WP_NORMAL, false))
	assert_signal_not_emitted(window, "confirmed")
	# OK hands over the edited copy; Cancel and the close button only ask to close.
	(window.get_node(EffectSettingsWindow.OK) as TextureButton).pressed.emit()
	assert_signal_emitted_with_parameters(window, "confirmed", [window.options])
	assert_signal_not_emitted(window, "close_requested")
	(window.get_node(EffectSettingsWindow.CANCEL) as TextureButton).pressed.emit()
	(window.get_node(EffectSettingsWindow.CLOSE) as TextureButton).pressed.emit()
	assert_signal_emit_count(window, "close_requested", 2)
	assert_signal_emit_count(window, "confirmed", 1)
