## The client's quests (decomp/spec/quests.md "Records", "NPC quest icons and lists"): the records the server's
## updates build, each NPC's three lists (startable, in progress, completable) from the client's own checks, the
## icon over each NPC, and the "Quest Complete!" notice when a started quest becomes completable.
class_name ClientQuests
extends RefCounted

## Emitted when a started quest newly passes its complete check (quests.md "Records" 7).
signal quest_completable(quest_id: int)

## NPC list kinds, also the icon order: the lowest kind present wins.
enum Kind { STARTABLE = 0, IN_PROGRESS = 1, COMPLETABLE = 2 }

const ICON_UI: String = "QuestIcon"
## The kinds that show an icon over the NPC: only in-progress quests show none (live).
const ICON_KINDS: Array[Kind] = [Kind.STARTABLE, Kind.COMPLETABLE]
## The icon's anchor relative to the NPC: x + 20, y − 15 − the NPC's height (quests.md 3).
const ICON_OFFSET := Vector2(20, -15)
## The icon numbers of the three kinds (every QuestCategory group uses these).
const KIND_ICONS: Array[int] = [0, 1, 2]

var records := QuestRecords.new()
## The checks' view of the character, refreshed before each use.
var context := QuestChecks.Context.new()
## Quests that passed their complete check at the last look.
var _completable: Dictionary[int, bool] = {}


func _init() -> void:
	context.records = records


## The quests [param npc_id] offers or takes back, by kind: {Kind → Array of quest ids}.
func get_npc_lists(npc_id: int) -> Dictionary:
	var lists: Dictionary = {Kind.STARTABLE: [], Kind.IN_PROGRESS: [], Kind.COMPLETABLE: []}
	var index: QuestIndexData = Assets.quest_index()
	if index == null:
		return lists
	for quest_id: int in index.npc_quests.get(npc_id, []):
		if QuestChecks.is_excluded(quest_id):
			continue
		var quest: QuestData = Assets.quest(quest_id)
		if quest == null:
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


## The icon [param npc_id] shows (−1 for none): of its startable and completable kinds, the lower; in-progress quests
## alone show nothing.
func get_npc_icon(npc_id: int) -> int:
	var lists: Dictionary = get_npc_lists(npc_id)
	for kind: Kind in ICON_KINDS:
		if not (lists[kind] as Array).is_empty():
			return KIND_ICONS[kind]
	return -1



## Puts the right icon over each of [param npcs] (or none).
func update_npc_icons(npcs: Array[Npc]) -> void:
	var icons: UiLayoutData = Assets.ui_layout(ICON_UI)
	for npc: Npc in npcs:
		if not is_instance_valid(npc):
			continue
		var icon: int = get_npc_icon(npc.template_id)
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
	if state != QuestRecords.State.STARTED:
		_completable.erase(quest_id)
		return
	refresh_completable([quest_id])


## Re-runs the complete check of [param quest_ids] (every started quest when empty), noting the newly completable.
func refresh_completable(quest_ids: Array = []) -> void:
	for quest_id: int in quest_ids if not quest_ids.is_empty() else records.started.keys():
		var quest: QuestData = Assets.quest(quest_id)
		var done: bool = quest != null and QuestChecks.check_complete(quest, context, QuestChecks.ANY_NPC) == QuestChecks.OK
		if done and not _completable.get(quest_id, false):
			quest_completable.emit(quest_id)
		_completable[quest_id] = done
