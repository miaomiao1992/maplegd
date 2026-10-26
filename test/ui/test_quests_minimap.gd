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
## The In Progress rows' icons animate by the clock (QuestWindow redraws them
## from Time): masked out of the snapshots.
const ROW_ICONS: Array[Rect2i] = [Rect2i(24, 60, 22, 300)]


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
	for tab: int in [
		QuestWindow.Tab.AVAILABLE,
		QuestWindow.Tab.IN_PROGRESS,
		QuestWindow.Tab.COMPLETED,
	]:
		if tab != QuestWindow.Tab.AVAILABLE:
			window.cycle_tab(1)
			await wait_process_frames(1)
		assert_snapshot("ui/quests/tab_%d" % tab, UiHelpers.summarize(window, ROW_ICONS))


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
	assert_snapshot("ui/quests/detail_started", UiHelpers.summarize(window, ROW_ICONS))


func test_quest_helper_look() -> void:
	var helper: QuestHelper = QuestHelper.create(_make_quests())
	await UiFixtures.show(self, helper)
	assert_true(helper.add_quest(STARTED_QUEST, false), "a started quest can be listed")
	helper.refresh()
	await wait_process_frames(1)
	assert_eq(helper.listed, [STARTED_QUEST] as Array[int])
	assert_snapshot("ui/quests/helper", UiHelpers.summarize(helper))


func test_minimap_states() -> void:
	for state: MinimapWindow.State in [
		MinimapWindow.State.MAX,
		MinimapWindow.State.MIN,
		MinimapWindow.State.TITLE,
	]:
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
