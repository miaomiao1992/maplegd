## The chat log's tabs (social.md "Chat tabs: All and Social"; ui.md 44, 45,
## 48, 49a): the Social tab's filter, the tab strip and the resize bar on the
## expanded log, a press on a tab, the saved tab, and the collapsed preview.
extends "res://test/fixtures/cw_test.gd"

const UiHelpers: GDScript = preload("res://test/ui/ui_helpers.gd")
const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")

## The line types the Social tab hides, as the client's table lists them.
const HIDDEN_ON_SOCIAL: Array[int] = [12, 13, 15, 16, 17, 18, 19, 20, 23, 25, 26, 27, 37, 38, 39, 40, 41]


func before_each() -> void:
	UiFixtures.redirect_options()


func after_each() -> void:
	UiFixtures.restore_options()


func _open(chat_log: ChatLog = ChatLog.new()) -> StatusBar:
	var bar: StatusBar = StatusBar.create()
	await UiFixtures.show(self, bar)
	bar.chat_log = chat_log
	bar.set_chat_expanded(true)
	await wait_process_frames(2)
	return bar


func _view(bar: StatusBar) -> ChatLogView:
	return bar.get_node(StatusBar.CHAT_LOG_VIEW)


## A map chat line, a megaphone, a party line, an item megaphone and a system
## line, in that order.
func _fill(chat_log: ChatLog) -> void:
	chat_log.add_line("Tester : hello", ChatType.NORMAL)
	chat_log.add_line("Mega : selling", ChatType.MEGAPHONE)
	chat_log.add_line("Friend : party", ChatType.PARTY)
	chat_log.add_line("Mega : an item", ChatType.ITEM_MEGAPHONE)
	chat_log.add_line("A system line.", ChatType.SYSTEM)


func _press(view: ChatLogView, at: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = at
	view._gui_input(press)


func _shown_lines(bar: StatusBar) -> Array[String]:
	var shown: Array[String] = []
	for text: String in UiHelpers.visible_texts(_view(bar)):
		if text not in ChatLog.TAB_NAMES:
			shown.append(text)
	return shown


func test_social_hides_the_megaphone_family_only() -> void:
	for type: int in range(0, 42):
		assert_true(ChatLog.is_in_tab(ChatLog.TAB_ALL, type), "All shows type %d" % type)
		assert_eq(
			ChatLog.is_in_tab(ChatLog.TAB_SOCIAL, type),
			type not in HIDDEN_ON_SOCIAL,
			"Social and type %d" % type,
		)
	assert_true(ChatLog.is_in_tab(ChatLog.TAB_SOCIAL, ChatLog.SYSTEM_VARIANT + 3), "a system line variant")


func test_social_keeps_the_lines_and_all_shows_them_again() -> void:
	var chat_log := ChatLog.new()
	_fill(chat_log)
	chat_log.select_tab(ChatLog.TAB_SOCIAL)
	var social: Array[String] = []
	for line: Array in chat_log.get_tab_lines():
		social.append(line[1])
	assert_eq(social, ["Tester : hello", "Friend : party", "A system line."] as Array[String])
	assert_eq(chat_log.lines.size(), 5, "nothing is dropped")
	chat_log.select_tab(ChatLog.TAB_ALL)
	assert_eq(chat_log.get_tab_lines().size(), 5)


func test_the_log_window_shows_the_selected_tabs_lines() -> void:
	var bar: StatusBar = await _open()
	_fill(bar.chat_log)
	bar.chat_log.select_tab(ChatLog.TAB_SOCIAL)
	await wait_process_frames(2)
	assert_eq(_shown_lines(bar), ["Tester : hello", "Friend : party", "A system line."] as Array[String])
	# A megaphone arriving on Social is kept for All and changes nothing here.
	bar.chat_log.add_line("Mega : later", ChatType.SUPER_MEGAPHONE)
	await wait_process_frames(2)
	assert_eq(_shown_lines(bar).size(), 3)
	assert_snapshot("ui/status_bar/chat_social_tab", UiHelpers.summarize(bar))
	bar.chat_log.select_tab(ChatLog.TAB_ALL)
	await wait_process_frames(2)
	# The default log shows four rows: the newest four of the six.
	assert_eq(
		_shown_lines(bar),
		["Friend : party", "Mega : an item", "A system line.", "Mega : later"] as Array[String],
	)


func test_the_strip_and_the_resize_bar_sit_on_the_window() -> void:
	var bar: StatusBar = await _open()
	var view: ChatLogView = _view(bar)
	var resize_art: TextureRect = view.get_node(^"Canvas/ResizeArt")
	assert_true(resize_art.is_visible_in_tree(), "the resize bar always shows")
	assert_eq(Rect2(resize_art.position, resize_art.size), Rect2(0, 13, 566, 3))
	var first: Control = view.get_node(^"Canvas/Tabs/Tab0")
	var second: Control = view.get_node(^"Canvas/Tabs/Tab1")
	assert_eq(first.position, Vector2(2, 0))
	assert_eq(second.position, Vector2(77, 0))
	# All is selected: its 17 px piece; Social's 16 px one. Both end at y 13.
	var selected: TextureRect = first.get_node(^"Selected")
	var normal: TextureRect = second.get_node(^"Normal")
	assert_true(selected.is_visible_in_tree())
	assert_false((first.get_node(^"Normal") as CanvasItem).visible)
	assert_eq(Rect2(selected.position, selected.size), Rect2(0, -4, 74, 17))
	assert_true(normal.is_visible_in_tree())
	assert_eq(Rect2(normal.position, normal.size), Rect2(0, -3, 74, 16))
	var all_label: UiText = first.get_node(^"Label")
	var social_label: UiText = second.get_node(^"Label")
	assert_eq(all_label.text, "All")
	assert_eq(all_label.color, Color.WHITE)
	assert_eq(social_label.text, "Social")
	assert_eq(social_label.color, Color8(0xDB, 0xDB, 0xDB))
	assert_eq(all_label.font, Assets.ui_font(12, true, "arial", true), "bold and antialiased")
	# The chat edit starts at y 13 (ui.md 44).
	assert_eq(bar.chat_input.position, Vector2(93, 13))
	assert_eq(bar.chat_input.size, Vector2(420, 14))
	# Collapsed, the window and its tabs are hidden.
	bar.set_chat_expanded(false)
	assert_false(selected.is_visible_in_tree())
	assert_false(resize_art.is_visible_in_tree())


func test_a_press_on_a_tab_selects_it_and_shows_its_newest_line() -> void:
	var bar: StatusBar = await _open()
	var view: ChatLogView = _view(bar)
	for index: int in 12:
		bar.chat_log.add_line("line %d" % index, ChatType.NORMAL)
	bar.chat_log.add_line("Mega : last", ChatType.MEGAPHONE)
	await wait_process_frames(2)
	var scroll_bar: UiScrollBar = view.get_node(^"ScrollBar")
	scroll_bar.set_range(scroll_bar.total, scroll_bar.page, 0)
	# Above the window's top edge, inside Social's piece (x 77-150, y −3-12).
	assert_true(view._has_point(Vector2(100, -3)), "the tab's top rows take the mouse")
	assert_false(view._has_point(Vector2(100, -4)))
	assert_false(view._has_point(Vector2(76, -2)), "the 1 px gap between the tabs")
	_press(view, Vector2(100, -2))
	await wait_process_frames(2)
	assert_eq(bar.chat_log.selected_tab, ChatLog.TAB_SOCIAL)
	assert_eq(GameOptions.get_options().get_value(GameOptions.CHAT_TAB), ChatLog.TAB_SOCIAL)
	assert_eq(scroll_bar.total, 12, "the megaphone line has no row on Social")
	assert_eq(scroll_bar.first, scroll_bar.get_last_first(), "at the newest line")
	assert_eq(_shown_lines(bar)[-1], "line 11")
	assert_true((view.get_node(^"Canvas/Tabs/Tab1/Selected") as CanvasItem).visible)
	assert_true((view.get_node(^"Canvas/Tabs/Tab0/Normal") as CanvasItem).visible)
	# All's selected piece was a row taller; its normal one starts at y −3.
	assert_false(view._has_point(Vector2(10, -4)))
	scroll_bar.set_range(scroll_bar.total, scroll_bar.page, 0)
	_press(view, Vector2(10, 12))
	await wait_process_frames(2)
	assert_eq(bar.chat_log.selected_tab, ChatLog.TAB_ALL)
	assert_eq(scroll_bar.total, 13)
	assert_eq(_shown_lines(bar)[-1], "Mega : last")
	assert_false(view._resizing, "a tab press in the resize band's first row starts no resize")
	# Beside the tabs the band still resizes; over a tab the cursor stays normal.
	assert_eq(view.get_cursor_state(Vector2(300, 12)), ChatLogView.RESIZE_CURSOR)
	assert_eq(view.get_cursor_state(Vector2(100, 12)), GameCursor.NORMAL)


func test_the_selected_tab_is_saved_and_restored() -> void:
	var bar: StatusBar = await _open()
	assert_eq(bar.chat_log.selected_tab, ChatLog.TAB_ALL, "All by default")
	bar.chat_log.select_tab(ChatLog.TAB_SOCIAL)
	# The options as a new session loads them, and a new log window.
	GameOptions.instance = null
	assert_eq(GameOptions.get_options().get_value(GameOptions.CHAT_TAB), ChatLog.TAB_SOCIAL)
	var again: StatusBar = await _open()
	assert_eq(again.chat_log.selected_tab, ChatLog.TAB_SOCIAL)
	assert_true((_view(again).get_node(^"Canvas/Tabs/Tab1/Selected") as CanvasItem).visible)
	# An index past the tabs falls back to All.
	GameOptions.get_options().set_value(GameOptions.CHAT_TAB, 5)
	var fallback := ChatLog.new()
	fallback.restore_tab()
	assert_eq(fallback.selected_tab, ChatLog.TAB_ALL)


func test_the_collapsed_preview_follows_the_selected_tab() -> void:
	var bar: StatusBar = await _open()
	bar.set_chat_expanded(false)
	bar.chat_log.add_line("Tester : hello", ChatType.NORMAL)
	bar.chat_log.add_line("Mega : selling", ChatType.MEGAPHONE)
	var line: UiText = bar.get_node(StatusBar.CHAT_LINE)
	assert_eq(line.text, "Mega : selling")
	bar.chat_log.select_tab(ChatLog.TAB_SOCIAL)
	assert_eq(line.text, "Tester : hello")
	bar.chat_log.add_line("Mega : again", ChatType.MEGAPHONE)
	assert_eq(line.text, "Tester : hello", "a hidden line doesn't show")
	bar.chat_log.select_tab(ChatLog.TAB_ALL)
	assert_eq(line.text, "Mega : again")
