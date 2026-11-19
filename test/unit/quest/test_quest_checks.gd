## QuestChecks.check_start / check_complete on real CW quests with a Context
## built like ServerQuests builds it (fixed Unix times): NPC, levels, fame,
## jobs, items, skills, prerequisite quests, citizenship, date windows and
## permanent events, repeats (interval, dayByDay, weeklyRepeat), pool quests
## (offered, daily / weekly, doNotRepeat), mob progress and excluded quests.
extends "res://test/fixtures/cw_test.gd"

## Monday 2026-10-26 12:00 UTC.
var _now: int = 0


func before_all() -> void:
	super()
	_now = _unix("2026-10-26T12:00:00")


func _unix(stamp: String) -> int:
	return Time.get_unix_time_from_datetime_string(stamp)


func _context(level: int = 1, job: int = 0) -> QuestChecks.Context:
	var context := QuestChecks.Context.new()
	context.level = level
	context.job = job
	context.records = QuestRecords.new()
	context.now = _now
	return context


func _quest(start: Dictionary, complete: Dictionary = { }, id: int = 99999) -> QuestData:
	var quest := QuestData.new()
	quest.id = id
	quest.start_check = start
	quest.complete_check = complete
	return quest


func test_missing_or_blocked_quest() -> void:
	assert_eq(QuestChecks.check_start(null, _context(), 1), QuestChecks.START_NO_DATA)
	var blocked: QuestData = _quest({ })
	blocked.info = { "blocked": 1 }
	assert_eq(QuestChecks.check_start(blocked, _context(), 1), QuestChecks.START_BLOCKED)


func test_npc_and_job() -> void:
	# 1000 Borrowing Sera's Mirror: NPC 1, level 1+, beginners.
	var quest: QuestData = Assets.quest(1000)
	assert_eq(QuestChecks.check_start(quest, _context(), 1), QuestChecks.OK)
	assert_eq(QuestChecks.check_start(quest, _context(), 2), QuestChecks.START_NPC)
	assert_eq(QuestChecks.check_start(quest, _context(), QuestChecks.ANY_NPC), QuestChecks.OK)
	assert_eq(QuestChecks.check_start(quest, _context(10, 100), 1), QuestChecks.START_JOB)


func test_started_and_completed_once_only() -> void:
	var quest: QuestData = Assets.quest(1000)
	var context: QuestChecks.Context = _context()
	context.records.apply(1000, QuestRecords.State.STARTED, "")
	assert_eq(QuestChecks.check_start(quest, context, 1), QuestChecks.START_ALREADY_STARTED)
	context.records.apply(1000, QuestRecords.State.COMPLETED, _now - 86400 * 30)
	assert_eq(QuestChecks.check_start(quest, context, 1), QuestChecks.START_NOT_REPEATABLE)


func test_level_bounds() -> void:
	# 10000 Olaf's First Training: level 8+.
	var quest: QuestData = Assets.quest(10000)
	assert_eq(QuestChecks.check_start(quest, _context(7), 107), QuestChecks.START_LEVEL_LOW)
	assert_eq(QuestChecks.check_start(quest, _context(8), 107), QuestChecks.OK)
	var capped: QuestData = _quest({ "lvmax": 20 })
	assert_eq(QuestChecks.check_start(capped, _context(21), 0), QuestChecks.START_LEVEL_HIGH)
	assert_eq(QuestChecks.check_start(capped, _context(20), 0), QuestChecks.OK)


func test_prerequisite_quest() -> void:
	# 10003 Jane's First Challenge needs 10002 completed.
	var quest: QuestData = Assets.quest(10003)
	var context: QuestChecks.Context = _context(44, 300)
	assert_eq(QuestChecks.check_start(quest, context, 103), QuestChecks.START_QUEST)
	context.records.apply(10002, QuestRecords.State.STARTED, "")
	assert_eq(QuestChecks.check_start(quest, context, 103), QuestChecks.START_QUEST)
	context.records.apply(10002, QuestRecords.State.COMPLETED, _now)
	assert_eq(QuestChecks.check_start(quest, context, 103), QuestChecks.OK)


func test_fame() -> void:
	# 10401 needs 10 fame (and 10400 done).
	var quest: QuestData = Assets.quest(10401)
	var context: QuestChecks.Context = _context(48)
	context.records.apply(10400, QuestRecords.State.COMPLETED, _now)
	context.fame = 9
	assert_eq(QuestChecks.check_start(quest, context, 501), QuestChecks.START_FAME)
	context.fame = 10
	assert_eq(QuestChecks.check_start(quest, context, 501), QuestChecks.OK)


func test_date_window() -> void:
	# 10429 Red Eyes Below opens 2026-12-09 00:00.
	var quest: QuestData = Assets.quest(10429)
	var context: QuestChecks.Context = _context(58)
	context.records.apply(10428, QuestRecords.State.COMPLETED, _now)
	assert_eq(QuestChecks.check_start(quest, context, 502), QuestChecks.START_TIME_WINDOW)
	context.now = _unix("2026-12-08T23:59:59")
	assert_eq(QuestChecks.check_start(quest, context, 502), QuestChecks.START_TIME_WINDOW)
	context.now = _unix("2026-12-09T00:00:00")
	assert_eq(QuestChecks.check_start(quest, context, 502), QuestChecks.OK)


func test_end_minute_is_inclusive() -> void:
	var quest: QuestData = _quest({ "end": "202610261200" })
	var context: QuestChecks.Context = _context()
	context.now = _unix("2026-10-26T12:00:59")
	assert_eq(QuestChecks.check_start(quest, context, 0), QuestChecks.OK)
	context.now = _unix("2026-10-26T12:01:00")
	assert_eq(QuestChecks.check_start(quest, context, 0), QuestChecks.START_TIME_WINDOW)


func test_permanent_events_ignore_their_window() -> void:
	# 600004 runs 2026-10-21..11-19; the clone keeps it.
	assert_true(QuestChecks.is_permanent_event(500008))
	assert_false(QuestChecks.is_permanent_event(500015))
	assert_true(QuestChecks.is_permanent_event(600007))
	assert_false(QuestChecks.is_permanent_event(500005))
	var context: QuestChecks.Context = _context(25)
	context.journal_open = true
	context.now = _unix("2026-12-01T00:00:00")
	assert_eq(QuestChecks.check_start(Assets.quest(600004), context, 205), QuestChecks.OK)
	# 500005 Gathering Leaves is not permanent: a skipped event, blocked whatever its window.
	assert_eq(QuestChecks.check_start(Assets.quest(500005), _context(10), 9010000), QuestChecks.START_BLOCKED)


## A New Adventure Awaits is held back (until Ossyria); Arwen's dropped chain is skipped like any other event.
func test_held_back_events_are_never_offered() -> void:
	for quest_id: int in [500000, 500001, 500002, 500008]:
		assert_false(quest_id != 500008 and QuestChecks.is_permanent_event(quest_id))
		assert_true(QuestChecks.is_excluded(quest_id))
		assert_eq(
			QuestChecks.check_start(Assets.quest(quest_id), _context(30), QuestChecks.ANY_NPC),
			QuestChecks.START_BLOCKED,
		)


## The Marks We Leave Behind starts only where the context says it's open (a beta account's one character).
func test_journal_needs_it_open() -> void:
	var quest: QuestData = Assets.quest(600004)
	var context: QuestChecks.Context = _context(30)
	assert_eq(QuestChecks.check_start(quest, context, 205), QuestChecks.START_BLOCKED)
	context.journal_open = true
	assert_eq(QuestChecks.check_start(quest, context, 205), QuestChecks.OK)
	context.records.apply(600004, QuestRecords.State.STARTED, "")
	context.journal_open = false
	assert_eq(QuestChecks.check_complete(quest, context, QuestChecks.ANY_NPC), QuestChecks.START_NO_DATA)


func test_day_by_day_repeats_from_the_next_date() -> void:
	# 7707 Midnight Rest Quest: dayByDay, no window.
	var quest: QuestData = Assets.quest(7707)
	var context: QuestChecks.Context = _context()
	context.records.apply(7707, QuestRecords.State.COMPLETED, _unix("2026-10-26T00:00:00"))
	assert_eq(QuestChecks.check_start(quest, context, 9010000), QuestChecks.START_INTERVAL)
	context.records.apply(7707, QuestRecords.State.COMPLETED, _unix("2026-10-25T23:59:59"))
	assert_eq(QuestChecks.check_start(quest, context, 9010000), QuestChecks.OK)


func test_interval_in_minutes() -> void:
	# 10200 Arwen and the Glass Shoe: interval 0 repeats at once.
	var arwen: QuestData = Assets.quest(10200)
	var context: QuestChecks.Context = _context(29)
	context.records.apply(10200, QuestRecords.State.COMPLETED, _now)
	assert_eq(QuestChecks.check_start(arwen, context, 304), QuestChecks.OK)
	var hourly: QuestData = _quest({ "interval": 60 })
	context.records.apply(99999, QuestRecords.State.COMPLETED, _now - 3599)
	assert_eq(QuestChecks.check_start(hourly, context, 0), QuestChecks.START_INTERVAL)
	context.records.apply(99999, QuestRecords.State.COMPLETED, _now - 3600)
	assert_eq(QuestChecks.check_start(hourly, context, 0), QuestChecks.OK)


func test_weekly_repeat_after_monday() -> void:
	var weekly: QuestData = _quest({ "weeklyRepeat": 1 })
	var context: QuestChecks.Context = _context()
	context.records.apply(99999, QuestRecords.State.COMPLETED, _unix("2026-10-25T23:59:59"))
	assert_eq(QuestChecks.check_start(weekly, context, 0), QuestChecks.OK, "Sunday -> Monday")
	context.records.apply(99999, QuestRecords.State.COMPLETED, _unix("2026-10-26T00:00:00"))
	assert_eq(QuestChecks.check_start(weekly, context, 0), QuestChecks.START_INTERVAL)


func test_week_numbers_start_monday() -> void:
	assert_eq(QuestChecks.get_week(QuestChecks.FIRST_MONDAY), 0)
	assert_eq(QuestChecks.get_week(QuestChecks.FIRST_MONDAY - 1), -1)
	var monday: int = _unix("2026-10-26T00:00:00")
	assert_eq(QuestChecks.get_week(monday), QuestChecks.get_week(monday - 1) + 1)
	assert_eq(QuestChecks.get_week(monday + 7 * 86400 - 1), QuestChecks.get_week(monday))


func test_check_item_without_count_means_hold_none() -> void:
	# 500009 Growing Leaf lists two items with no count (and a window).
	var quest: QuestData = _quest(Assets.quest(500009).start_check.duplicate(true))
	quest.start_check.erase("end")
	quest.start_check.erase("start")
	quest.start_check.erase("dayByDay")
	var context: QuestChecks.Context = _context(10)
	assert_eq(QuestChecks.check_start(quest, context, 9010000), QuestChecks.OK)
	context.count_item = func(item_id: int) -> int:
		return 1 if item_id == 3994011 else 0
	assert_eq(QuestChecks.check_start(quest, context, 9010000), QuestChecks.START_ITEM)


func test_negative_item_count_caps_holding() -> void:
	var quest: QuestData = _quest({ "item": { "0": { "id": 4000000, "count": -2 } } })
	var context: QuestChecks.Context = _context()
	context.count_item = func(_item_id: int) -> int:
		return 2
	assert_eq(QuestChecks.check_start(quest, context, 0), QuestChecks.OK)
	context.count_item = func(_item_id: int) -> int:
		return 3
	assert_eq(QuestChecks.check_start(quest, context, 0), QuestChecks.START_ITEM)


func test_skill_levels() -> void:
	var exact: QuestData = _quest({ "skill": { "0": { "id": 92000000, "level": 3, "acquire": 1 } } })
	var context: QuestChecks.Context = _context()
	var levels: Array[int] = [0]
	context.get_skill_level = func(_skill_id: int) -> int:
		return levels[0]
	var results: Array[int] = []
	for level: int in [0, 2, 3, 4]:
		levels[0] = level
		results.append(QuestChecks.check_start(exact, context, 0))
	assert_eq(results, [56, 56, 0, 56] as Array[int], "exactly level 3")
	var unlearned: QuestData = _quest({ "skill": { "0": { "id": 92000000, "acquire": 0 } } })
	levels[0] = 0
	assert_eq(QuestChecks.check_start(unlearned, context, 0), QuestChecks.OK)
	levels[0] = 1
	assert_eq(QuestChecks.check_start(unlearned, context, 0), QuestChecks.START_SKILL)


func test_crafting_weekly_pool_and_skill() -> void:
	# 80010 Silas Irons in Need of Help: crafting weekly pool, Smithing 2+.
	var quest: QuestData = Assets.quest(80010)
	var context: QuestChecks.Context = _context(15)
	context.records.apply(80008, QuestRecords.State.COMPLETED, _now)
	assert_eq(QuestChecks.check_start(quest, context, 504), QuestChecks.START_NOT_OFFERED)
	assert_ne(QuestChecks.check_start(quest, context, 504, true), QuestChecks.START_NOT_OFFERED)
	context.records.ex[90007] = "craftingWeekly=80013|80010"
	var levels: Array[int] = [1]
	context.get_skill_level = func(_skill_id: int) -> int:
		return levels[0]
	assert_eq(QuestChecks.check_start(quest, context, 504), QuestChecks.START_SKILL)
	levels[0] = 2
	assert_eq(QuestChecks.check_start(quest, context, 504), QuestChecks.OK)
	levels[0] = 9
	assert_eq(QuestChecks.check_start(quest, context, 504), QuestChecks.OK, "or higher")
	context.records.apply(80010, QuestRecords.State.COMPLETED, _unix("2026-10-26T01:00:00"))
	assert_eq(QuestChecks.check_start(quest, context, 504), QuestChecks.START_WEEKLY_DONE)
	context.records.apply(80010, QuestRecords.State.COMPLETED, _unix("2026-10-25T01:00:00"))
	assert_eq(QuestChecks.check_start(quest, context, 504), QuestChecks.OK)


func test_citizenship_daily_pool() -> void:
	# 506001 / 506002: Henesys dailies for grade 1+ citizens; 506001 never
	# repeats.
	var first: QuestData = Assets.quest(506001)
	var second: QuestData = Assets.quest(506002)
	var context: QuestChecks.Context = _context(12)
	context.records.ex[510001] = "q1_d=506001|506002"
	assert_eq(QuestChecks.check_start(first, context, 235), QuestChecks.START_CITIZENSHIP)
	context.citizenship_town = Citizenship.KERNING
	context.citizenship_grade = 5
	assert_eq(QuestChecks.check_start(first, context, 235), QuestChecks.START_CITIZENSHIP)
	context.citizenship_town = Citizenship.HENESYS
	context.citizenship_grade = 1
	assert_eq(QuestChecks.check_start(first, context, 235), QuestChecks.OK)
	context.records.apply(506001, QuestRecords.State.COMPLETED, _now - 86400 * 3)
	assert_eq(QuestChecks.check_start(first, context, 235), QuestChecks.START_NOT_REPEATABLE)
	context.records.apply(506002, QuestRecords.State.COMPLETED, _unix("2026-10-26T00:30:00"))
	assert_eq(QuestChecks.check_start(second, context, 235), QuestChecks.START_DAILY_DONE)
	context.records.apply(506002, QuestRecords.State.COMPLETED, _unix("2026-10-25T23:30:00"))
	assert_eq(QuestChecks.check_start(second, context, 235), QuestChecks.OK)


func test_complete_mob_progress() -> void:
	# 10000 Olaf's First Training: 8 Stumps and 8 Slimes, to NPC 107.
	var quest: QuestData = Assets.quest(10000)
	var context: QuestChecks.Context = _context(8)
	assert_eq(QuestChecks.check_complete(quest, context, 107), QuestChecks.COMPLETE_NOT_STARTED)
	context.records.apply(10000, QuestRecords.State.STARTED, "008007")
	assert_eq(QuestChecks.check_complete(quest, context, 107), QuestChecks.COMPLETE_MOB)
	assert_eq(QuestChecks.check_complete(quest, context, 1), QuestChecks.COMPLETE_NPC)
	context.records.apply(10000, QuestRecords.State.STARTED, "008008")
	assert_eq(QuestChecks.check_complete(quest, context, 107), QuestChecks.OK)
	context.records.apply(10000, QuestRecords.State.STARTED, "")
	assert_eq(QuestChecks.check_complete(quest, context, 107), QuestChecks.COMPLETE_MOB)


func test_complete_items_quests_and_level() -> void:
	# 10002 Jane and the Mushroom: 15 + 15 items, 30 + 30 mobs.
	var jane: QuestData = Assets.quest(10002)
	var context: QuestChecks.Context = _context(30)
	context.records.apply(10002, QuestRecords.State.STARTED, "030030")
	var held: Array[int] = [14]
	context.count_item = func(_item_id: int) -> int:
		return held[0]
	assert_eq(QuestChecks.check_complete(jane, context, 103), QuestChecks.COMPLETE_ITEM)
	held[0] = 15
	assert_eq(QuestChecks.check_complete(jane, context, 103), QuestChecks.OK)
	# 10001 Phil's Call completes at level 10.
	var phil: QuestData = Assets.quest(10001)
	context = _context(9)
	context.records.apply(10001, QuestRecords.State.STARTED, "")
	assert_eq(QuestChecks.check_complete(phil, context, 101), QuestChecks.COMPLETE_LEVEL)
	context.level = 10
	assert_eq(QuestChecks.check_complete(phil, context, 101), QuestChecks.OK)
	var chained: QuestData = _quest({ }, { "quest": { "0": { "id": 1000, "state": 2 } } })
	context.records.apply(99999, QuestRecords.State.STARTED, "")
	assert_eq(QuestChecks.check_complete(chained, context, 0), QuestChecks.COMPLETE_QUEST)


func test_quests_1200_to_1399_are_excluded() -> void:
	assert_true(QuestChecks.is_excluded(1200))
	assert_true(QuestChecks.is_excluded(1399))
	assert_false(QuestChecks.is_excluded(1400))


## Every "[Event]" quest but the permanent ones is skipped, whatever its date window (by choice).
func test_skipped_events_are_excluded() -> void:
	for quest_id: int in [500010, 500011, 600000, 600002, 500005, 500006, 500009]:
		assert_true(QuestChecks.is_excluded(quest_id), "%d is skipped" % quest_id)
	for quest_id: int in [600004, 600005, 600010]:
		assert_false(QuestChecks.is_excluded(quest_id), "%d is kept" % quest_id)
	assert_false(QuestChecks.is_skipped_event(10617), "a dated content quest isn't an event")
	var excluded: QuestData = _quest({ }, { }, 1250)
	var context: QuestChecks.Context = _context()
	context.records.apply(1250, QuestRecords.State.STARTED, "")
	assert_eq(QuestChecks.check_complete(excluded, context, 0), QuestChecks.START_NO_DATA)
	assert_eq(QuestChecks.check_complete(null, context, 0), QuestChecks.START_NO_DATA)


func test_start_codes_over_real_quests() -> void:
	# Every converted quest's start code for a fresh level-30 beginner at
	# any NPC: pins how the checks read the whole live data set.
	var context: QuestChecks.Context = _context(30)
	var codes: Dictionary = { }
	for file: String in DirAccess.get_files_at("res://assets_cw/quest"):
		if not file.ends_with(".tres") or not file.get_basename().is_valid_int():
			continue
		var quest: QuestData = Assets.quest(int(file.get_basename()))
		if quest != null:
			codes[quest.id] = QuestChecks.check_start(quest, context, QuestChecks.ANY_NPC)
	var ids: Array = codes.keys()
	ids.sort()
	var table: Array = []
	for id: int in ids:
		table.append([id, codes[id]])
	assert_gt(table.size(), 300)
	assert_snapshot("quest/start_codes_beginner_30", table)
