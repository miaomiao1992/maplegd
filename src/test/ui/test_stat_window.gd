## The stat window (ui/stat_window.gd, CharacterStat.tscn) on the fixture
## character: the Main page's texts, the AP buttons (enabled only with AP
## left), the Detail page and the first-show centering.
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
	# Fresh stats per test: some tests spend the AP.
	_character = UiFixtures.make_character()


func _open() -> StatWindow:
	var window: StatWindow = StatWindow.create()
	window.stats = _character["stats"]
	window.exp_table = UiFixtures.exp_table()
	window.get_weapon_id = func() -> int:
		return 1302000
	# Added hidden and then shown, as the HUD does.
	window.visible = false
	await UiFixtures.show(self, window)
	window.visible = true
	window.refresh()
	await wait_process_frames(1)
	return window


func test_main_page_look() -> void:
	var window: StatWindow = await _open()
	assert_snapshot("ui/stat_window/main", UiHelpers.summarize(window))


func test_main_page_texts() -> void:
	var window: StatWindow = await _open()
	var stats: CharacterStats = _character["stats"]
	for text: String in [
		"Tester",
		"30",
		"%d/%d" % [stats.hp, stats.total_max_hp],
		"%d/%d" % [stats.mp, stats.total_max_mp],
		"7",
		"5",
	]:
		assert_true(UiHelpers.shows_text(window, text), "shows %s" % text)


func test_centered_on_first_show() -> void:
	var window: StatWindow = await _open()
	var expected: Vector2 = ((UiFixtures.SCREEN - window.size) / 2.0).floor()
	assert_eq(window.position, expected)


func test_ap_buttons_disabled_without_ap() -> void:
	var window: StatWindow = await _open()
	var with_ap: PackedStringArray = UiHelpers.button_states(window)
	(_character["stats"] as CharacterStats).ap = 0
	window.refresh()
	await wait_process_frames(1)
	var without_ap: PackedStringArray = UiHelpers.button_states(window)
	var enabled_before: int = 0
	var enabled_after: int = 0
	for line: String in with_ap:
		enabled_before += int(line.ends_with(" enabled"))
	for line: String in without_ap:
		enabled_after += int(line.ends_with(" enabled"))
	assert_gt(enabled_before, enabled_after, "AP buttons turn off")
	assert_snapshot("ui/stat_window/no_ap_buttons", "\n".join(without_ap))


func test_detail_page_look() -> void:
	var window: StatWindow = await _open()
	window.toggle_detail()
	await wait_process_frames(1)
	var attack: Vector2i = window.get_attack_range()
	assert_true(UiHelpers.shows_text(window, "%d - %d" % [attack.x, attack.y]), "the attack range line")
	assert_snapshot("ui/stat_window/detail", UiHelpers.summarize(window))
	window.toggle_detail()
	await wait_process_frames(1)
	assert_false(UiHelpers.shows_text(window, "%d - %d" % [attack.x, attack.y]), "closed")


## The Detail page's state is the window's saved option (uiOpt2): left open, it opens again next time.
func test_detail_page_state_is_the_saved_option() -> void:
	var window: StatWindow = await _open()
	assert_eq(window.get_saved_option(), false)
	window.apply_saved_option(true)
	assert_true(window.get_node(StatWindow.DETAIL).visible, "reopened as it was left")
	assert_eq(window.get_saved_option(), true)
	window.apply_saved_option(null)
	assert_true(window.get_node(StatWindow.DETAIL).visible, "nothing saved: kept")


## STR..LUK show the AP stat and the bonus, black for an equipment bonus (ui-drawing.md "Stats"; live "163 (157+6)").
func test_ability_shows_the_base_and_bonus() -> void:
	var window: StatWindow = await _open()
	var stats: CharacterStats = _character["stats"]
	stats.strength = 157
	stats.total_strength = 163
	stats.dexterity = 30
	stats.total_dexterity = 30
	window.refresh()
	var str_text: UiText = window.get_node(^"Main/Texts/Str")
	assert_eq(str_text.text, "163 (157+6)")
	assert_eq(str_text.color, Color.BLACK, "an equipment bonus stays black")
	assert_eq((window.get_node(^"Main/Texts/Dex") as UiText).text, "30")
	stats.total_strength = 150
	window.refresh()
	assert_eq(str_text.text, "150 (157-7)")
