## The client's quests (decomp/spec/quests.md "Records", "NPC quest icons and lists"): the records the server's
## updates build, each NPC's three lists (startable, in progress, completable) from the client's own checks, the
## icon over each NPC, and the "Quest Complete!" notice when a started quest becomes completable.
class_name ClientQuests
extends RefCounted

## Emitted when a started quest newly passes its complete check (quests.md "Records" 7).
signal quest_completable(quest_id: int)
## A completed quest's linked quest goes to the quest helper (quests.md 7).
signal linked_alarm(quest_id: int)

## NPC list kinds (the icon's priority is [constant ICON_KINDS]).
enum Kind {
	STARTABLE = 0,
	IN_PROGRESS = 1,
	COMPLETABLE = 2,
}

const ICON_UI: String = "QuestIcon"
## The quest icons controller mode swaps (ui.md "Controller" 6).
const CONTROLLER_ICONS: Dictionary[int, int] = { 0: 40, 12: 41, 2: 42 }
## The kinds that show an icon over the NPC, in priority order: a quest to hand in, then a new one, then one in progress
## (live 2026-10-28; quests.md 365 read new first; in progress shows the open book, live-confirmed 2026-10-23).
const ICON_KINDS: Array[Kind] = [Kind.COMPLETABLE, Kind.STARTABLE, Kind.IN_PROGRESS]
## The icon's anchor relative to the NPC: x + 20, y − 15 − the NPC's height (quests.md 3).
const ICON_OFFSET := Vector2(20, -15)
## The icon numbers of the three kinds (every QuestCategory group uses these).
const KIND_ICONS: Array[int] = [0, 1, 2]
## The gray startable icon: every startable quest is 10+ levels below the character and in an area of QuestCategory's
## lowPrestartIcon (live: the Community Board's area-20 dailies show it; the spec read the list as the exception).
const LOW_LEVEL_ICON: int = 27
const LOW_LEVEL_GAP: int = 10
const LOW_LEVEL_AREAS_KEY: String = "lowPrestartIcon"
## autoStart announcements are at most this often (quests.md 14).
const ANNOUNCE_GAP_MS: int = 3000

var records := QuestRecords.new()
## The checks' view of the character, refreshed before each use.
var context := QuestChecks.Context.new()
## Quests that passed their complete check at the last look.
var _completable: Dictionary[int, bool] = { }
## autoStart quests already announced this session (until they stop being startable).
var _announced: Dictionary[int, bool] = { }
## When the last announcement played (engine ms).
var _last_announced_ms: int = -ANNOUNCE_GAP_MS


func _init() -> void:
	context.records = records


## The quests [param npc_id] offers or takes back, by kind: {Kind → Array of quest ids}.
func get_npc_lists(npc_id: int) -> Dictionary:
	var lists: Dictionary = { Kind.STARTABLE: [], Kind.IN_PROGRESS: [], Kind.COMPLETABLE: [] }
	var index: QuestIndexData = Assets.quest_index()
	if index == null:
		return lists
	for quest_id: int in index.npc_quests.get(npc_id, []):
		if QuestChecks.is_excluded(quest_id):
			continue
		var quest: QuestData = Assets.quest(quest_id)
		# disableAtNPC quests stay out of NPC menus and icons (event quests and 7707, which start without an NPC).
		if quest == null or int(quest.info.get("disableAtNPC", 0)) != 0:
			continue
		var state: QuestRecords.State = records.get_state(quest_id)
		if state == QuestRecords.State.STARTED:
			# Every started quest of the NPC: completable here, else in progress (at its start NPC the npc check
			# fails); selfComplete quests aren't listed in progress.
			var done: bool = QuestChecks.check_complete(quest, context, npc_id) == QuestChecks.OK
			if done or int(quest.info.get("selfComplete", 0)) == 0:
				(lists[Kind.COMPLETABLE if done else Kind.IN_PROGRESS] as Array).append(quest_id)
		elif quest.get_start_npc() == npc_id and QuestChecks.check_start(quest, context, npc_id) == QuestChecks.OK:
			(lists[Kind.STARTABLE] as Array).append(quest_id)
	return lists


## The selfStart quests the character can start now (quests.md 14a): they pass the full start check and aren't
## straightStart or autoAccept. The head bulb shows while there is one.
func get_self_start_quests() -> Array:
	var found: Array = []
	var index: QuestIndexData = Assets.quest_index()
	if index == null:
		return found
	for quest_id: int in index.quest_ids:
		var quest: QuestData = Assets.quest(quest_id)
		if (
			quest == null or int(quest.info.get("selfStart", 0)) == 0
			or int(quest.info.get("autoAccept", 0)) != 0 or int(quest.info.get("straightStart", 0)) != 0
		):
			continue
		if (
			records.get_state(quest_id) == QuestRecords.State.NOT_STARTED
			and QuestChecks.check_start(quest, context, QuestChecks.ANY_NPC) == QuestChecks.OK
		):
			found.append(quest_id)
	return found


## The selfStart quests started and not yet done (the bulb menu's in-progress section).
func get_self_started_quests() -> Array:
	var found: Array = []
	for quest_id: int in records.started:
		var quest: QuestData = Assets.quest(quest_id)
		if quest != null and int(quest.info.get("selfStart", 0)) != 0:
			found.append(quest_id)
	return found


## The autoStart quests that newly became startable (quests.md 14), as {"accept": ids to start with no dialog,
## "announce": ids to announce with a chat line and the QuestAlert sound}. Each is announced once a session (until
## it stops being startable), at most one every 3000 ms ([param now_ms], engine ms); selfStart quests get nothing.
func take_auto_start(now_ms: int) -> Dictionary:
	var found: Dictionary = { "accept": [], "announce": [] }
	var index: QuestIndexData = Assets.quest_index()
	if index == null:
		return found
	for quest_id: int in index.quest_ids:
		var quest: QuestData = Assets.quest(quest_id)
		if quest == null or int(quest.info.get("autoStart", 0)) == 0:
			continue
		var startable: bool = (
			records.get_state(quest_id) == QuestRecords.State.NOT_STARTED
			and QuestChecks.check_start(quest, context, QuestChecks.ANY_NPC) == QuestChecks.OK
		)
		if not startable:
			_announced.erase(quest_id)
			continue
		if _announced.has(quest_id):
			continue
		if int(quest.info.get("autoAccept", 0)) != 0:
			_announced[quest_id] = true
			(found["accept"] as Array).append(quest_id)
		elif now_ms - _last_announced_ms >= ANNOUNCE_GAP_MS:
			_announced[quest_id] = true
			_last_announced_ms = now_ms
			(found["announce"] as Array).append(quest_id)
	return found


## The icon [param npc_id] shows (−1 for none): the lowest kind its quests have (startable, in progress,
## completable).
func get_npc_icon(npc_id: int) -> int:
	var lists: Dictionary = get_npc_lists(npc_id)
	lists[Kind.STARTABLE] = get_shown_startable(lists[Kind.STARTABLE])
	for kind: Kind in ICON_KINDS:
		if not (lists[kind] as Array).is_empty():
			if kind == Kind.STARTABLE and _all_low_level(lists[kind]):
				return LOW_LEVEL_ICON
			return KIND_ICONS[kind]
	return -1


## [param quest_ids] without the repeatable quests done before: they still start from their NPC's menu, but show no
## bulb and stay out of the quest window's Available tab (by choice: e.g. Arwen's Glass Shoe, and the Community
## Board's dailies and weeklies for a citizen of the highest grade).
func get_shown_startable(quest_ids: Array) -> Array:
	return quest_ids.filter(
		func(quest_id: int) -> bool:
			return not is_repeat_done(quest_id),
	)


## Whether [param quest_id] repeats and was completed before. A pool quest doesn't count (the citizenship dailies
## and weeklies are picked anew each period and keep showing), until the character holds the highest grade in the
## quest's town: its contribution then counts for nothing, so one done before is left to the Community Board's menu
## (by choice).
func is_repeat_done(quest_id: int) -> bool:
	if records.get_state(quest_id) != QuestRecords.State.COMPLETED:
		return false
	return RecurringQuests.get_group(quest_id).is_empty() or _is_citizenship_maxed(quest_id)


## Whether [param quest_id] is a citizenship quest of the town where the character holds the highest grade
## ([member context] is the caller's, refreshed).
func _is_citizenship_maxed(quest_id: int) -> bool:
	var quest: QuestData = Assets.quest(quest_id)
	return (
		quest != null and quest.start_check.has("citizenshipTown")
		and int(quest.start_check["citizenshipTown"]) == context.citizenship_town
		and context.citizenship_grade >= Citizenship.MAX_GRADE
	)


## Whether every quest of [param quest_ids] is 10+ levels below the character and in a lowPrestartIcon area.
func _all_low_level(quest_ids: Array) -> bool:
	var index: QuestIndexData = Assets.quest_index()
	var areas: Array = (index.categories.get(LOW_LEVEL_AREAS_KEY, { }) as Dictionary).values() if index != null else []
	return quest_ids.all(
		func(quest_id: int) -> bool:
			var quest: QuestData = Assets.quest(quest_id)
			return (
				quest != null and context.level >= int(quest.start_check.get("lvmin", 0)) + LOW_LEVEL_GAP
				and int(quest.info.get("area", 0)) in areas
			),
	)


## Puts the right icon over each of [param npcs] (or none).
func update_npc_icons(npcs: Array[Npc]) -> void:
	var icons: UiLayoutData = Assets.ui_layout(ICON_UI)
	for npc: Npc in npcs:
		if not is_instance_valid(npc):
			continue
		var icon: int = get_npc_icon(npc.template_id)
		# Controller mode's variants (ui.md "Controller" 6): 0 → 40, 12 → 41, 2 → 42.
		if ControllerInput.mode:
			icon = CONTROLLER_ICONS.get(icon, icon)
		var player: SpriteAnimationPlayer = npc.get_node_or_null(^"QuestIcon") as SpriteAnimationPlayer
		var animation: SpriteAnimationData = icons.get_animation(str(icon)) if icons != null and icon >= 0 else null
		if animation == null:
			if player != null:
				player.queue_free()
			continue
		if player == null:
			player = SpriteAnimationPlayer.new()
			player.name = "QuestIcon"
			npc.add_child(player)
		if player.animation != animation:
			player.animation = animation
		player.position = ICON_OFFSET - Vector2(0, npc.get_frame_top())
		# The icon stays upright when the NPC faces the other way.
		player.scale.x = signf(npc.scale.x) if npc.scale.x != 0.0 else 1.0


## Applies a record update; a progress change re-runs the complete check, and a quest that newly passes emits
## [signal quest_completable].
func apply_record(quest_id: int, state: QuestRecords.State, value: Variant) -> void:
	records.apply(quest_id, state, value)
	# The client's ApplyQuestRecord (quests.md 7) has two kinds of link, chosen by the state.
	if state == QuestRecords.State.STARTED:
		# Progress: the quest and the started quests whose Check infoNumber is it.
		refresh_completable([quest_id] + get_info_linked(quest_id))
		return
	_completable.erase(quest_id)
	if state == QuestRecords.State.COMPLETED:
		# Completion: the started quests whose complete check needs it, re-checked and put in the quest helper (M).
		var linked: Array = get_quest_linked(quest_id)
		if not linked.is_empty():
			refresh_completable(linked)
		for linked_id: int in linked:
			linked_alarm.emit(linked_id)


## The started quests whose Check "infoNumber" is [param quest_id] (live only 500011 → 510006).
func get_info_linked(quest_id: int) -> Array:
	return _started_where(
		quest_id,
		func(quest: QuestData) -> bool:
			return (
				int(quest.complete_check.get("infoNumber", 0)) == quest_id
				or int(quest.start_check.get("infoNumber", 0)) == quest_id
			),
	)


## The started quests whose complete check names [param quest_id] in its "quest" entries.
func get_quest_linked(quest_id: int) -> Array:
	return _started_where(
		quest_id,
		func(quest: QuestData) -> bool:
			return QuestData.get_entries(quest.complete_check, "quest").any(
				func(entry: Dictionary) -> bool:
					return int(entry.get("id", 0)) == quest_id,
			),
	)


## The started quests other than [param quest_id] for which [param linked] is true.
func _started_where(quest_id: int, linked: Callable) -> Array:
	var found: Array = []
	for started_id: int in records.started:
		var quest: QuestData = Assets.quest(started_id)
		if started_id != quest_id and quest != null and linked.call(quest):
			found.append(started_id)
	return found


## Re-runs the complete check of [param quest_ids] (every started quest when empty), noting the newly completable.
## [param silent]: take the current state without announcing anything (the records arriving at login: quests already
## completable then don't pop "Quest Complete!"; Phase 3 audit QST-07).
func refresh_completable(quest_ids: Array = [], silent: bool = false) -> void:
	for quest_id: int in quest_ids if not quest_ids.is_empty() else records.started.keys():
		var quest: QuestData = Assets.quest(quest_id)
		var done: bool = (
			quest != null and QuestChecks.check_complete(quest, context, QuestChecks.ANY_NPC) == QuestChecks.OK
		)
		if done and not _completable.get(quest_id, false) and not silent:
			quest_completable.emit(quest_id)
		_completable[quest_id] = done
