## The quest windows and the minimap on Henesys for the fixture character
## (level 30 Fighter): the quest list's three tabs with one started and one
## completed quest, a quest's detail panel, the quest helper with a quest in
## it, and the minimap in each state. The minimap's state is set before it
## enters the tree: in the tree set_state saves it to user://ui_windows.cfg.
extends "res://test/fixtures/cw_test.gd"

const UiHelpers: GDScript = preload("res://test/ui/ui_helpers.gd")
const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")
## Olaf's Second Training (started; a hunting quest, so the quest helper
## takes it) and Olaf's First Training (completed). Maple Island quests would
## be hidden in Henesys.
const STARTED_QUEST: int = 10009
const COMPLETED_QUEST: int = 10000
## The rows' icons animate by the clock (QuestWindow picks their frame at
## Time.get_ticks_msec()), so they are masked out of the snapshots by their
## top-left corner: x 11 (QuestWindow.ICON_X), or 26 on the In Progress tab,
## where a quest-helper checkbox takes x 11 and rows shift right 15 px. The row
## titles and checkboxes stay pinned.
const ROW_ICONS: Array[Rect2i] = [Rect2i(11, 60, 1, 340)]
const IN_PROGRESS_ROW_ICONS: Array[Rect2i] = [Rect2i(26, 60, 1, 340)]


func before_all() -> void:
	super()
	UiFixtures.redirect_options()


func after_all() -> void:
	UiFixtures.restore_options()


func _make_quests() -> ClientQuests:
	var quests := ClientQuests.new()
	quests.context.level = 30
	quests.context.job = 110
	quests.context.map_id = ServerHarness.HENESYS
	quests.records.apply(STARTED_QUEST, QuestRecords.State.STARTED, "")
	quests.records.apply(COMPLETED_QUEST, QuestRecords.State.COMPLETED, 0)
	return quests


func _open_quest_window() -> QuestWindow:
	var window: QuestWindow = QuestWindow.create(_make_quests())
	window.text_context = func() -> Dictionary:
		return { "name": "Tester" }
	await UiFixtures.show(self, window)
	window.refresh()
	await wait_process_frames(1)
	return window


func test_quest_tabs_look() -> void:
	var window: QuestWindow = await _open_quest_window()
	for tab: int in [QuestWindow.Tab.AVAILABLE, QuestWindow.Tab.IN_PROGRESS, QuestWindow.Tab.COMPLETED]:
		if tab != QuestWindow.Tab.AVAILABLE:
			window.cycle_tab(1)
			await wait_process_frames(1)
		var masks: Array[Rect2i] = (IN_PROGRESS_ROW_ICONS if tab == QuestWindow.Tab.IN_PROGRESS else ROW_ICONS)
		assert_snapshot("ui/quests/tab_%d" % tab, UiHelpers.summarize(window, masks))


func test_started_quest_listed_in_progress() -> void:
	# Grouped under its area (Lith Harbor) by its chain's name.
	var window: QuestWindow = await _open_quest_window()
	window.cycle_tab(1)
	await wait_process_frames(1)
	assert_true(UiHelpers.shows_text(window, "Lith Harbor (1)"), "the area header")
	assert_true(UiHelpers.shows_text(window, "Olaf's Training"), "the chain's row")


func test_quest_detail_look() -> void:
	var window: QuestWindow = await _open_quest_window()
	window.show_quest_detail(STARTED_QUEST)
	await wait_process_frames(2)
	assert_true(window.info_window.visible, "the detail panel opens")
	# The detail opens on the In Progress tab, where the row icons sit at x 26.
	assert_snapshot("ui/quests/detail_started", UiHelpers.summarize(window, IN_PROGRESS_ROW_ICONS))


func test_quest_helper_look() -> void:
	var helper: QuestHelper = QuestHelper.create(_make_quests())
	await UiFixtures.show(self, helper)
	assert_true(helper.add_quest(STARTED_QUEST, false), "a started quest can be listed")
	helper.refresh()
	await wait_process_frames(1)
	assert_eq(helper.listed, [STARTED_QUEST] as Array[int])
	assert_snapshot("ui/quests/helper", UiHelpers.summarize(helper))


func test_minimap_states() -> void:
	for state: MinimapWindow.State in [MinimapWindow.State.MAX, MinimapWindow.State.MIN, MinimapWindow.State.TITLE]:
		var minimap: MinimapWindow = MinimapWindow.create()
		minimap.set_state(state)
		minimap.get_user_position = func() -> Vector2i:
			return Vector2i(0, 0)
		await UiFixtures.show(self, minimap)
		minimap.set_map(Assets.map(ServerHarness.HENESYS))
		await wait_process_frames(1)
		assert_eq(minimap.state, state)
		var summary: String = "size %dx%d\n" % [minimap.size.x, minimap.size.y]
		assert_snapshot("ui/minimap/henesys_%d" % state, summary + UiHelpers.summarize(minimap))


## The open detail is the window's saved option, so the next session opens it again; BtDetail clears it.
func test_open_detail_is_remembered() -> void:
	var window: QuestWindow = await _open_quest_window()
	window.show_quest_detail(STARTED_QUEST)
	assert_eq(window.get_saved_option(), STARTED_QUEST)
	var next_session: QuestWindow = await _open_quest_window()
	next_session.apply_saved_option(STARTED_QUEST)
	assert_true(next_session.info_window.visible, "opened again")
	assert_eq(next_session.info_window.quest.id, STARTED_QUEST)
	# Closing the list and opening it again keeps the detail open.
	next_session.visible = false
	next_session.visible = true
	next_session.refresh()
	assert_true(next_session.info_window.visible, "opened again with the list")
	assert_eq(next_session.info_window.quest.id, STARTED_QUEST)
	next_session.call(&"_close_details")
	assert_eq(next_session.get_saved_option(), 0)
	next_session.visible = false
	next_session.visible = true
	assert_false(next_session.info_window.visible, "closed by BtDetail: stays closed")


## A repeatable quest done before (Arwen's Glass Shoe, 10200 at NPC 304) still starts from its NPC's menu but shows
## no bulb and isn't in the Available tab (by choice).
func test_a_repeat_done_before_shows_no_bulb() -> void:
	var quests: ClientQuests = _make_quests()
	quests.context.level = 30
	quests.context.now = 2_000_000_000
	assert_has(quests.get_npc_lists(304)[ClientQuests.Kind.STARTABLE], 10200, "startable the first time")
	assert_ne(quests.get_npc_icon(304), -1, "the bulb the first time")
	quests.records.apply(10200, QuestRecords.State.COMPLETED, 1_000_000_000)
	assert_has(quests.get_npc_lists(304)[ClientQuests.Kind.STARTABLE], 10200, "the menu still offers it")
	assert_does_not_have(quests.get_shown_startable([10200]), 10200)
	var window: QuestWindow = QuestWindow.create(quests)
	await UiFixtures.show(self, window)
	assert_false(window.call(&"_is_startable", Assets.quest(10200)), "not in Available")


## The Community Board's (NPC 235) weekly Donating to Henesys (506019, a pool quest) keeps showing however often it
## was done, until the character holds Henesys' highest grade: then one done before shows no bulb and isn't in the
## Available tab, though the board's menu still offers it (by choice). One never done still shows.
func test_a_maxed_citizen_sees_no_done_community_board_quest() -> void:
	var quests: ClientQuests = _make_quests()
	quests.context.now = 2_000_000_000
	quests.context.citizenship_town = 1
	quests.context.citizenship_grade = Citizenship.MAX_GRADE - 1
	quests.records.ex[510002] = QuestRecords.format_ex({ "q1_w": "506019" })
	quests.records.apply(506019, QuestRecords.State.COMPLETED, 1_000_000_000)
	assert_has(quests.get_shown_startable([506019]), 506019, "below the highest grade it keeps showing")
	quests.context.citizenship_grade = Citizenship.MAX_GRADE
	assert_has(quests.get_npc_lists(235)[ClientQuests.Kind.STARTABLE], 506019, "the board's menu still offers it")
	assert_does_not_have(quests.get_shown_startable([506019]), 506019)
	assert_eq(quests.get_npc_icon(235), -1, "no bulb over the board")
	var window: QuestWindow = QuestWindow.create(quests)
	await UiFixtures.show(self, window)
	assert_false(window.call(&"_is_startable", Assets.quest(506019)), "not in Available")
	# Another town's grade doesn't count, and a quest never done still shows.
	quests.context.citizenship_town = 2
	assert_false(quests.is_repeat_done(506019))
	var fresh: ClientQuests = _make_quests()
	fresh.context.citizenship_town = 1
	fresh.context.citizenship_grade = Citizenship.MAX_GRADE
	assert_has(fresh.get_shown_startable([506019]), 506019, "never done: it shows")


## Where a completed quest that can start again lists (quests.md "Quest window" 4, CW v2.1.0): the weekly Donating to
## Henesys (506019, a pool quest) after the week rolled over only in Available, not in Completed.
func test_a_reset_pool_quest_lists_only_in_available() -> void:
	var quests: ClientQuests = _make_quests()
	quests.context.now = 2_000_000_000
	quests.context.citizenship_town = 1
	quests.context.citizenship_grade = 1
	quests.records.ex[510002] = QuestRecords.format_ex({ "q1_w": "506019" })
	quests.records.apply(506019, QuestRecords.State.COMPLETED, 1_000_000_000)
	var window: QuestWindow = QuestWindow.create(quests)
	await UiFixtures.show(self, window)
	assert_true(window.call(&"_is_startable", Assets.quest(506019)), "it can start again")
	assert_eq(QuestWindow._completed_tabs(Assets.quest(506019)), QuestWindow.AVAILABLE_ONLY)
	window.set(&"_tab", QuestWindow.Tab.AVAILABLE)
	assert_not_null(window.call(&"_quest_row", Assets.quest(506019)), "in Available")
	window.set(&"_tab", QuestWindow.Tab.COMPLETED)
	assert_null(window.call(&"_quest_row", Assets.quest(506019)), "not in Completed")
