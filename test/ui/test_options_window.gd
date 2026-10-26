## The Options window (ui/options_window.gd, Options.tscn) on the default
## options (read from a temporary file, never the user's options.cfg): each
## tab's look, the tab strip and the resolution rows' names.
extends "res://test/fixtures/cw_test.gd"

const UiHelpers: GDScript = preload("res://test/ui/ui_helpers.gd")
const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")


func before_each() -> void:
	UiFixtures.redirect_options()


func after_each() -> void:
	UiFixtures.restore_options()


func _open() -> OptionsWindow:
	var window: OptionsWindow = OptionsWindow.create()
	await UiFixtures.show(self, window)
	return window


func test_opens_on_the_graphic_tab() -> void:
	var window: OptionsWindow = await _open()
	assert_eq(window.tab, 0)


func test_every_tab_look() -> void:
	var window: OptionsWindow = await _open()
	for index: int in OptionsWindow.TABS.size():
		window.show_tab(index)
		await wait_process_frames(1)
		assert_eq(window.tab, index)
		var summary: String = "size %dx%d\n" % [window.size.x, window.size.y]
		assert_snapshot(
			"ui/options_window/tab_" + OptionsWindow.TABS[index],
			summary + UiHelpers.summarize(window),
		)


func test_cycle_tab_wraps() -> void:
	var window: OptionsWindow = await _open()
	window.cycle_tab(-1)
	assert_eq(window.tab, OptionsWindow.TABS.size() - 1, "left of the first is the last")
	window.cycle_tab(1)
	assert_eq(window.tab, 0)


func test_resolution_names() -> void:
	# SP 5447 / 5448: every resolution windowed, then full screen.
	var names: PackedStringArray = OptionsWindow.get_resolution_names()
	assert_eq(names.size(), ScreenResolution.RESOLUTIONS.size() * 2)
	assert_snapshot("ui/options_window/resolution_names", "\n".join(names))


func test_window_does_not_save_on_open() -> void:
	await _open()
	assert_false(FileAccess.file_exists(UiFixtures.OPTIONS_PATH), "opening writes nothing")
