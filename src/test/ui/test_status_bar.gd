## The status bar (ui/status_bar.gd, StatusBar.tscn) on the fixture
## character: the level, name and job, the HP / MP / EXP gauges and numbers,
## the AP / SP alerts, the new-mail alert and the expanded chat log.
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


func _open() -> StatusBar:
	var bar: StatusBar = StatusBar.create()
	await UiFixtures.show(self, bar)
	bar.chat_log = ChatLog.new()
	bar.stats = _character["stats"]
	bar.exp_table = UiFixtures.exp_table()
	# The bar redraws every 200 ms and slides the gauges over 240 ms.
	await wait_seconds(0.4)
	return bar


func test_bar_look() -> void:
	var bar: StatusBar = await _open()
	assert_snapshot("ui/status_bar/filled", UiHelpers.summarize(bar))


func test_name_and_job() -> void:
	var bar: StatusBar = await _open()
	assert_true(UiHelpers.shows_text(bar, "Tester"))
	assert_true(UiHelpers.shows_text(bar, "Fighter"))


func test_gauge_numbers() -> void:
	var bar: StatusBar = await _open()
	var stats: CharacterStats = _character["stats"]
	var texts: PackedStringArray = UiHelpers.visible_texts(bar)
	assert_has(texts, "[%d/%d]" % [stats.hp, stats.total_max_hp])
	assert_has(texts, "[%d/%d]" % [stats.mp, stats.total_max_mp])
	assert_has(texts, "30", "the level digits")


func test_exp_text_never_shows_a_full_level() -> void:
	# ui.md 33: the EXP shown stops one short of the next level, never 100%.
	var stats: CharacterStats = _character["stats"]
	stats.experience = UiFixtures.exp_table().get_exp_to_next(stats.level) + 50
	var bar: StatusBar = await _open()
	var exp_line: String = ""
	for text: String in UiHelpers.visible_texts(bar):
		if text.ends_with("%]"):
			exp_line = text
	assert_string_contains(exp_line, "[99.99%]")


func test_unread_mail_alert() -> void:
	var bar: StatusBar = await _open()
	bar.set_unread_mail(3)
	await wait_process_frames(1)
	assert_has(UiHelpers.visible_texts(bar), "3", "the mail count digits")
	assert_snapshot("ui/status_bar/mail_3", UiHelpers.summarize(bar))
	bar.set_unread_mail(0)
	await wait_process_frames(1)
	assert_does_not_have(UiHelpers.visible_texts(bar), "3")


func test_expanded_chat_with_lines() -> void:
	var bar: StatusBar = await _open()
	bar.chat_log.add_line("Hello, Maple World!", 0)
	bar.chat_log.add_line("Tester : hi", 0)
	bar.set_chat_expanded(true)
	await wait_process_frames(2)
	assert_true(bar.chat_expanded)
	assert_snapshot("ui/status_bar/chat_expanded", UiHelpers.summarize(bar))


## Hovering the EXP gauge shows "EXP: %s / %s" (ui.md 35): the EXP shown and the next level's need, grouped.
func test_exp_gauge_hover_box() -> void:
	var stats: CharacterStats = _character["stats"]
	stats.experience = 12345
	var bar: StatusBar = await _open()
	var hover: Control = bar.get_node(^"gauge/ExpHover")
	assert_eq(hover.position, Vector2(bar.layout.get_vector(StatusBar.EXP_HOVER_LT)))
	var motion := InputEventMouseMotion.new()
	hover.gui_input.emit(motion)
	await wait_process_frames(1)
	var needed: int = UiFixtures.exp_table().get_exp_to_next(stats.level)
	var text: String = StatusBar.EXP_TIP % [TextFormat.group_digits(12345), TextFormat.group_digits(needed)]
	assert_true(UiHelpers.shows_text(bar, text), "the EXP box")
	hover.mouse_exited.emit()
	await wait_process_frames(1)
	assert_false(UiHelpers.shows_text(bar, text), "gone on leaving")
