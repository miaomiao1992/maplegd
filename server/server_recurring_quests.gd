## The server's picks for the recurring quest pools ([RecurringQuests]; characters.md "Citizenship" 8): each group
## offers one quest per day (dailies) or per week from Monday 00:00 (weeklies), written into its quest-ex record with
## the period it was picked for. A resident's greetings come in pairs: "First Greeting" (doNotRepeat, once) until it
## is done, then its "Asking After" (the next id); a done First Greeting is never offered again (all live-confirmed).
## The pick is random among the quests the character could start (any of the group when none could, assumed), made
## when it enters the game or a map. A pick the character hasn't taken up (started, done or able to start) is made
## again once another of the group can start (the user, 2026-10-28: reaching crafting level 2 mid-week showed no "in
## Need of Help" quest).
class_name ServerRecurringQuests
extends RefCounted

const PERIOD_KEY: String = "period"


## Refreshes every pool for [param session]'s character whose period has passed.
static func refresh(session: ClientSession, random: RandomNumberGenerator) -> void:
	var character: ServerCharacter = session.character
	var now: int = int(GameServer.get_unix_time())
	for group: Variant in RecurringQuests.get_groups():
		var pool: Dictionary = group
		var qr_id: int = int(pool["qr_id"])
		var values: Dictionary = QuestRecords.parse_ex(character.quests.ex.get(qr_id, ""))
		var period: String = _get_period(pool, now)
		var key: String = str(pool["qr_key"])
		var picked: Array
		if str(values.get(PERIOD_KEY, "")) == period and values.has(key):
			var current: int = int(values[key]) if str(values[key]).is_valid_int() else 0
			if current != 0 and _is_taken_up(session, current):
				continue
			# Only a pool with a startable quest picks again (so the seeded generator isn't drawn on every entry).
			picked = _pick(session, pool, random, true)
			if picked.is_empty():
				continue
		else:
			picked = _pick(session, pool, random)
		values[key] = str(picked[0]) if int(picked[0]) != 0 else ""
		values[PERIOD_KEY] = period
		character.quests.ex[qr_id] = QuestRecords.format_ex(values)
		session.send_to_client(QuestPackets.quest_ex(qr_id, character.quests.ex[qr_id]))


## Whether [param quest_id] (the current pick) was started or done, or can start now: it stays.
static func _is_taken_up(session: ClientSession, quest_id: int) -> bool:
	if session.character.quests.get_state(quest_id) != QuestRecords.State.NOT_STARTED:
		return true
	var context: QuestChecks.Context = ServerQuests.make_context(session)
	return QuestChecks.check_start(Assets.quest(quest_id), context, QuestChecks.ANY_NPC, true) == QuestChecks.OK


## The period a pick holds for: the date for dailies, the week (from Monday 00:00) for weeklies.
static func _get_period(pool: Dictionary, now: int) -> String:
	if str(pool["type"]) == "weekly":
		return "w%d" % QuestChecks.get_week(now)
	return Time.get_date_string_from_unix_time(now).replace("-", "")


## A pick for [param pool]: [quest id (0 for none)], any of the group when none could start; with
## [param startable_only], [] then instead.
static func _pick(
	session: ClientSession,
	pool: Dictionary,
	random: RandomNumberGenerator,
	startable_only: bool = false,
) -> Array:
	var records: QuestRecords = session.character.quests
	var first_greetings: Array = pool["do_not_repeat"]
	var candidates: Array[int] = []
	var list: Array = pool["list"]
	for index: int in list.size():
		var quest_id: int = int(list[index])
		if quest_id in first_greetings:
			# A resident: the first greeting until it's done, then the pair's "Asking After".
			if records.get_state(quest_id) != QuestRecords.State.COMPLETED:
				candidates.append(quest_id)
			elif index + 1 < list.size():
				candidates.append(int(list[index + 1]))
		elif first_greetings.is_empty():
			candidates.append(quest_id)
	if candidates.is_empty():
		return [] if startable_only else [0]
	var context: QuestChecks.Context = ServerQuests.make_context(session)
	var startable: Array[int] = candidates.filter(
		func(quest_id: int) -> bool:
			return (
				QuestChecks.check_start(Assets.quest(quest_id), context, QuestChecks.ANY_NPC, true) == QuestChecks.OK
			),
	)
	if startable.is_empty() and startable_only:
		return []
	var from: Array[int] = startable if not startable.is_empty() else candidates
	return [from[random.randi() % from.size()]]
