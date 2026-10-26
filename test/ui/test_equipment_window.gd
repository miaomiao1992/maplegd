## The equipment window (ui/equipment_window.gd, Equipment.tscn) on the
## fixture character: the Equip, Deco and Beauty pages, the worn items in
## their slots, and the wearDisabled overlay of an unusable item.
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
	assert_eq(window.size, Vector2(175, 289), "backgrnd's size")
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
