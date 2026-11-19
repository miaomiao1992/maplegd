## The quest start and complete checks the client and the server both run (decomp/spec/quests.md "Start check",
## "Complete check"): 0 when a check passes, else the first failing condition's code. The codes the live data
## needs are implemented; conditions no live quest uses pass.
class_name QuestChecks
extends RefCounted

## A check item without a count: 0, "hold none".
const CHECK_ITEM_DEFAULT_COUNT: int = 0
const OK: int = 0
## Start codes.
const START_NO_DATA: int = 4
const START_BLOCKED: int = 3
const START_ALREADY_STARTED: int = 5
const START_NPC: int = 9
## A pool quest done today (daily) or this week (weekly).
const START_DAILY_DONE: int = 19
const START_WEEKLY_DONE: int = 22
const START_NOT_REPEATABLE: int = 25
const START_INTERVAL: int = 26
const START_LEVEL_HIGH: int = 27
const START_LEVEL_LOW: int = 28
const START_FAME: int = 30
const START_TIME_WINDOW: int = 41
const START_JOB: int = 46
const START_ITEM: int = 47
const START_SKILL: int = 56
const START_QUEST: int = 62
const START_CITIZENSHIP: int = 80
## A pool quest (RecurringQuestGroup) the server isn't offering now.
const START_NOT_OFFERED: int = 81
## The permanent event quests: A Strange and Familiar Wood, Beyond the Unknown, The One Who Sealed the Darkness, A
## New Adventure Awaits, Moon Bunny's Rice Cake (500015, with its party quest; by choice), and The Marks We Leave
## Behind with its six pages (600004-600010).
const PERMANENT_EVENTS: Array[int] = [500000, 500001, 500002, 500008, 500015]
const JOURNAL_FIRST: int = 600004
const JOURNAL_LAST: int = 600010
## Event quests held back until their content is in the clone (by choice), never offered or startable: Arwen's chain
## until Forgotten Hollow (A Strange and Familiar Wood 500000, and after it Beyond the Unknown 500001 and The One Who
## Sealed the Darkness 500002), and A New Adventure Awaits (500008, also after 500001) until Ossyria.
const HELD_BACK: Array[int] = [500000, 500001, 500002, 500008]
## The name tag of CW's event quests.
const EVENT_TAG: String = "[Event]"
const FIRST_MONDAY: int = 4 * 86400
const WEEK_SECONDS: int = 7 * 86400
## Complete codes.
const COMPLETE_NPC: int = 1
const COMPLETE_ITEM: int = 2
const COMPLETE_QUEST: int = 3
const COMPLETE_MOB: int = 6
const COMPLETE_LEVEL: int = 17
const COMPLETE_NOT_STARTED: int = 46
## Quests 1200–1399 always fail (quests.md "Complete check").
const EXCLUDED_FROM: int = 1200
const EXCLUDED_TO: int = 1399
## Pass as the NPC to skip the NPC condition (the quest window, self-start quests).
const ANY_NPC: int = -1


## What the checks read about a character: level, job, quest records, items held, skills, and the time.
class Context:
	var level: int = 1
	var job: int = 0
	var fame: int = 0
	var gender: int = 0
	var records: QuestRecords
	## item id → count held.
	var count_item: Callable = func(_item_id: int) -> int:
		return 0
	## skill id → level learned.
	var get_skill_level: Callable = func(_skill_id: int) -> int:
		return 0
	## Unix seconds.
	var now: int = 0
	## The active citizenship town and its grade (0 for none).
	var citizenship_town: int = 0
	var citizenship_grade: int = 0
	## The map the character is on (the quest window hides Maple Island quests elsewhere).
	var map_id: int = 0
	## Whether The Marks We Leave Behind is open to this character: a beta account, and no other character of the
	## account has taken it ([method is_journal]).
	var journal_open: bool = false


## Whether [param quest_id] is one of the event quests the clone keeps as permanent content (by choice;
## docs/roadmap/features.md §18): their 2026 date windows are ignored.
static func is_permanent_event(quest_id: int) -> bool:
	return quest_id in PERMANENT_EVENTS or (quest_id >= JOURNAL_FIRST and quest_id <= JOURNAL_LAST)


## Whether [param quest_id] is never offered or completable (1200–1399, the held-back event quests and the skipped
## events).
static func is_excluded(quest_id: int) -> bool:
	return (
		(quest_id >= EXCLUDED_FROM and quest_id <= EXCLUDED_TO) or quest_id in HELD_BACK or is_skipped_event(quest_id)
	)


## Whether [param quest_id] is one of CW's events the clone skips (by choice): an "[Event]" quest that isn't kept as
## permanent content. Their date windows are live dates, so without this the current ones would show (Halloween Candies,
## The Journey Begins).
static func is_skipped_event(quest_id: int) -> bool:
	if is_permanent_event(quest_id):
		return false
	var quest: QuestData = Assets.quest(quest_id)
	return quest != null and quest.quest_name.contains(EVENT_TAG)


## Whether [param quest_id] is one of The Marks We Leave Behind's quests (600004-600010): beta accounts only, one
## character per account (by choice).
static func is_journal(quest_id: int) -> bool:
	return quest_id >= JOURNAL_FIRST and quest_id <= JOURNAL_LAST


## The start check of [param quest] talking to [param npc_id] ([constant ANY_NPC] to skip that condition).
## [param ignore_pool] skips the pool check (the server choosing what a pool offers).
static func check_start(quest: QuestData, context: Context, npc_id: int, ignore_pool: bool = false) -> int:
	if quest == null:
		return START_NO_DATA
	if int(quest.info.get("blocked", 0)) != 0 or is_excluded(quest.id):
		return START_BLOCKED
	if is_journal(quest.id) and not context.journal_open:
		return START_BLOCKED
	if not ignore_pool and not RecurringQuests.is_offered(quest.id, context.records.ex):
		return START_NOT_OFFERED
	var state: QuestRecords.State = context.records.get_state(quest.id)
	if state == QuestRecords.State.STARTED:
		return START_ALREADY_STARTED
	var check: Dictionary = quest.start_check
	if npc_id != ANY_NPC and check.has("npc") and int(check["npc"]) != npc_id:
		return START_NPC
	if state == QuestRecords.State.COMPLETED:
		var code: int = _check_repeat(quest, context)
		if code != OK:
			return code
	if check.has("lvmax") and context.level > int(check["lvmax"]):
		return START_LEVEL_HIGH
	if check.has("lvmin") and context.level < int(check["lvmin"]):
		return START_LEVEL_LOW
	# Fame ("pop"): at least that much (Phase 3 audit QST-04).
	if check.has("pop") and context.fame < int(check["pop"]):
		return START_FAME
	if not is_permanent_event(quest.id) and not _in_time_window(check, context.now):
		return START_TIME_WINDOW
	if check.has("job") and not is_job_allowed(check["job"], context.job):
		return START_JOB
	for entry: Dictionary in QuestData.get_entries(check, "item"):
		if not _holds(context, entry):
			return START_ITEM
	for entry: Dictionary in QuestData.get_entries(check, "skill"):
		var level: int = int(context.get_skill_level.call(int(entry.get("id", 0))))
		var learned: bool = level > 0
		if learned != (int(entry.get("acquire", 1)) != 0):
			return START_SKILL
		# A learned skill's "level": at least it with levelCondition "or higher", else exactly it (quests.md 1b; the
		# professions' level-gated quests).
		if learned and entry.has("level"):
			var wanted: int = int(entry["level"])
			if (level < wanted) if str(entry.get("levelCondition", "")) == "or higher" else (level != wanted):
				return START_SKILL
	for entry: Dictionary in QuestData.get_entries(check, "quest"):
		if context.records.get_state(int(entry.get("id", 0))) != int(entry.get("state", 2)):
			return START_QUEST
	if (
		check.has("citizenshipTown")
		and (
			context.citizenship_town != int(check["citizenshipTown"])
			or context.citizenship_grade < int(check.get("citizenshipGrade", 0))
		)
	):
		return START_CITIZENSHIP
	return OK


## Whether the character's count of a check item [param entry] passes (quests.md check 2): at least its count, or
## for a count ≤ 0 at most −count held. A missing count reads as 0, "hold none" (Phase 3 audit QST-05, M: the RE
## is confirming).
static func _holds(context: Context, entry: Dictionary) -> bool:
	var need: int = int(entry.get("count", CHECK_ITEM_DEFAULT_COUNT))
	var held: int = context.count_item.call(int(entry.get("id", 0)))
	return held >= need if need > 0 else held <= -need


## The complete check of [param quest] talking to [param npc_id] ([constant ANY_NPC] to skip that condition).
static func check_complete(quest: QuestData, context: Context, npc_id: int) -> int:
	if quest == null or is_excluded(quest.id) or (is_journal(quest.id) and not context.journal_open):
		return START_NO_DATA
	if context.records.get_state(quest.id) != QuestRecords.State.STARTED:
		return COMPLETE_NOT_STARTED
	var check: Dictionary = quest.complete_check
	if npc_id != ANY_NPC and check.has("npc") and int(check["npc"]) != npc_id:
		return COMPLETE_NPC
	for entry: Dictionary in QuestData.get_entries(check, "item"):
		if not _holds(context, entry):
			return COMPLETE_ITEM
	for entry: Dictionary in QuestData.get_entries(check, "quest"):
		if context.records.get_state(int(entry.get("id", 0))) != int(entry.get("state", 2)):
			return COMPLETE_QUEST
	var progress: String = context.records.started.get(quest.id, "")
	var mobs: Array[Dictionary] = QuestData.get_entries(check, "mob")
	for index: int in mobs.size():
		if QuestRecords.get_mob_count(progress, index) < int(mobs[index].get("count", 1)):
			return COMPLETE_MOB
	if check.has("lvmin") and context.level < int(check["lvmin"]):
		return COMPLETE_LEVEL
	return OK


## A completed quest may start again only when it repeats and its wait has passed.
static func _check_repeat(quest: QuestData, context: Context) -> int:
	var check: Dictionary = quest.start_check
	var completed_at: int = context.records.completed.get(quest.id, 0)
	# A pool quest repeats by its group (CheckStartDemand_Impl 0x140783815; audit P56-04): doNotRepeat ones never,
	# daily ones from the next date, weekly ones once a Monday 00:00 has passed.
	var group: Dictionary = RecurringQuests.get_group(quest.id)
	if not group.is_empty():
		if quest.id in (group.get("do_not_repeat", []) as Array):
			return START_NOT_REPEATABLE
		match str(group.get("type", "")):
			"daily":
				return START_DAILY_DONE if _same_date(completed_at, context.now) else OK
			"weekly":
				return OK if get_week(context.now) > get_week(completed_at) else START_WEEKLY_DONE
	if check.has("interval"):
		# Minutes after the last completion.
		return OK if context.now - completed_at >= int(check["interval"]) * 60 else START_INTERVAL
	if int(check.get("dayByDay", 0)) != 0:
		return START_INTERVAL if _same_date(completed_at, context.now) else OK
	if int(check.get("weeklyRepeat", 0)) != 0:
		# Again once a Monday 00:00 has passed since the completion (characters.md "Citizenship" 3).
		return OK if get_week(context.now) > get_week(completed_at) else START_INTERVAL
	return START_NOT_REPEATABLE


## Whether Unix times [param a] and [param b] fall on the same date.
static func _same_date(a: int, b: int) -> bool:
	var first: Dictionary = Time.get_date_dict_from_unix_time(a)
	var second: Dictionary = Time.get_date_dict_from_unix_time(b)
	return first["year"] == second["year"] and first["month"] == second["month"] and first["day"] == second["day"]


## The week [param time] (Unix seconds) falls in, counted from Monday 00:00 (1970-01-05 was a Monday).
static func get_week(time: int) -> int:
	return floori((time - FIRST_MONDAY) / float(WEEK_SECONDS))


## Whether [param now] (Unix seconds) is inside the check's "start" / "end" window ("YYYYMMDDHHmm").
static func _in_time_window(check: Dictionary, now: int) -> bool:
	var stamp: String = Time.get_datetime_string_from_unix_time(now).replace("-", "").replace("T", "").replace(":", "")
	var minute: String = stamp.substr(0, 12)
	if check.has("start") and minute < str(check["start"]).substr(0, 12):
		return false
	if check.has("end") and minute > str(check["end"]).substr(0, 12):
		return false
	return true


## Whether [param job] is in a "job" list (index → job id).
static func is_job_allowed(jobs: Variant, job: int) -> bool:
	if jobs is not Dictionary:
		return true
	for value: Variant in (jobs as Dictionary).values():
		if int(value) == job:
			return true
	return false
