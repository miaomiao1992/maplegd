## The character's quests on the field (quests.md): the records the server sends (held back outside towns and applied
## once a second), the quest results and their notices, the checks' view of the character, the NPCs' quest icons
## and the head bulb, autoStart quests, the progress notices, the quest effects and item lines, the client-local
## quest dialogs and the quest window's text and forfeits. The records themselves live in [member Field.quests].
class_name QuestClient
extends FieldClient

## How often record updates held back outside towns are applied (quests.md 6).
const RECORD_FLUSH_MS: int = 1000
## StringPool 2801.
const QUEST_ARRIVED: String = "A quest has arrived! Please click the light bulb icon on your screen."
## Quest result notices (13, 15, 16, 18, 19, 26).
const QUEST_RESULT_TEXTS: Dictionary[int, String] = {
	13: "The quest has ended\r\ndue to an unknown error.",
	15: "You don't have enough Mesos.",
	16: "You've reached your meso cap. Try again.",
	18: "Unable to retrieve it due to the equipment\r\n currently being worn by the character.",
	19: "You may not possess more than \r\none of this item.",
	26: "Item cannot be obtained when incapacitated.",
}
## Quest results 14 and 20 (SP 2231, 2232, 3076, 2812).
const QUEST_INVENTORY_FULL: String = "%s item inventory is full."
const QUEST_OR: String = " or "
const QUEST_MONEY_OR: String = "Either you don't have enough Mesos or %s"
const QUEST_EXPIRED: String = "The [%s] quest expired because the time limit ended"
## Effect/Quest.img: the quest effect art (user effect 8's effect form).
const QUEST_EFFECT: String = "quest"
const TAB_NAMES: Dictionary = {
	ItemData.Tab.EQUIP: "Equip",
	ItemData.Tab.USE: "Use",
	ItemData.Tab.SETUP: "Setup",
	ItemData.Tab.ETC: "Etc",
	ItemData.Tab.DECO: "Dec.",
	ItemData.Tab.CASH: "Cash",
}
const ITEM_EARNED: String = "%s x%d earned. (%s)"
const ITEM_LOST: String = "%s x%d has been lost. (%s)"

## Quest record updates held back outside towns (quests.md 6), and when they were last applied.
var _deferred_records: Array[Dictionary] = []
var _records_flushed_ms: int = 0


func register(router: MessageRouter) -> void:
	router.on(Packet.QUEST_EX, _on_quest_ex)
	router.on(Packet.QUEST_RECORDS, _on_quest_records)
	router.on(Packet.QUEST_RECORD, _on_quest_record)
	router.on(Packet.QUEST_RESULT, _on_quest_result)


## The quest window's text and forfeits, and linked quests added to the quest helper.
func bind_hud() -> void:
	field.quests.linked_alarm.connect(
		func(quest_id: int) -> void:
			if hud.quest_helper != null:
				hud.quest_helper.add_quest(quest_id, true),
	)
	hud.quest_window.text_context = get_dialog_context
	hud.quest_window.forfeit_requested.connect(
		func(quest_id: int) -> void:
			hud.ask_yes_no(
				QuestInfoWindow.FORFEIT_QUESTION,
				func() -> void:
					send(QuestPackets.quest_action(QuestPackets.FORFEIT, quest_id)),
			),
	)


## Applies the record updates held back outside towns once [constant RECORD_FLUSH_MS] has passed since the last
## flush (quests.md 6).
func flush_if_due() -> void:
	if field.time_ms - _records_flushed_ms >= RECORD_FLUSH_MS:
		_flush_quest_records()


## Hooks the quest dialogs up to the HUD's NPC dialog and the server.
func set_up_dialogs() -> void:
	field.quest_dialogs.quests = field.quests
	field.quest_dialogs.show_dialog = _show_quest_dialog
	field.quest_dialogs.send = send
	field.quest_dialogs.get_position = func() -> Vector2i:
		return (
			Vector2i(int(field.player.controller.x), int(field.player.controller.y))
			if field.player != null
			else Vector2i.ZERO
		)
	field.quest_dialogs.talk_to_script = func(npc_id: int) -> void:
		if field.connection != null and field.player != null:
			field.connection.send(
				NpcPackets.npc_talk(npc_id, int(field.player.controller.x), int(field.player.controller.y))
			)


## Opens the quest dialogs' NPC dialog on the HUD; [param on_answer] gets the answer.
func _show_quest_dialog(npc_id: int, type: int, text: String, extra: Dictionary, on_answer: Callable) -> void:
	var dialog := NpcDialog.create(npc_id, type, text, extra, get_dialog_context())
	hud.show_npc_dialog(dialog, on_answer)


## The dialog text's substitutions: the character's name, item counts and quest progress ("#a").
func get_dialog_context() -> Dictionary:
	return {
		"name": field.player.stats.character_name if field.player != null else "",
		# The player speaker's look ([constant NpcDialogs.PARAM_PLAYER_LEFT]).
		"look": field.player.look if field.player != null else [],
		"count": _count_item,
		"quest_progress": func(quest_id: int, entry: int) -> String:
			var quest: QuestData = Assets.quest(quest_id)
			var targets: Array[Dictionary] = QuestData.get_entries(quest.complete_check, "mob") if quest != null else []
			if entry >= targets.size():
				return ""
			var killed: int = QuestRecords.get_mob_count(field.quests.records.started.get(quest_id, ""), entry)
			return "%d / %d" % [killed, int(targets[entry].get("count", 1))],
	}


## The held counts of every item in [param tab]'s changed [param slots], before and after the change.
func count_touched(tab: int, slots: Dictionary) -> Dictionary[int, int]:
	var held: Dictionary[int, int] = { }
	var tab_slots: Dictionary = field.inventory.get(tab, { })
	for slot: Variant in slots:
		for entry: Variant in [tab_slots.get(slot), slots[slot]]:
			if entry is Array and not (entry as Array).is_empty() and int(entry[0]) != 0:
				held[int(entry[0])] = _count_item(int(entry[0]))
	return held


## The item quest notices (quests.md "Quest progress notice" 1): for each started quest whose complete check needs
## a changed item, when its count changed and was below the need before.
func show_item_progress(held_before: Dictionary[int, int]) -> void:
	for item_id: int in held_before:
		var now_held: int = _count_item(item_id)
		var before: int = held_before[item_id]
		if now_held == before:
			continue
		for quest_id: int in field.quests.records.started:
			var quest: QuestData = Assets.quest(quest_id)
			if quest == null or int(quest.info.get("disableScreenMessage", 0)) != 0:
				continue
			for entry: Dictionary in QuestData.get_entries(quest.complete_check, "item"):
				var needed: int = int(entry.get("count", 0))
				if int(entry.get("id", 0)) == item_id and needed > 0 and before < needed:
					hud.quest_notices.show_item(quest_id, item_id, now_held, needed)


## The mob quest notices (quests.md "Quest progress notice" 2): each mob entry of the quest's complete check whose
## count changed (or had none before), when the new count and the need aren't 0.
func _show_mob_progress(quest_id: int, old_progress: Variant, progress: String) -> void:
	var quest: QuestData = Assets.quest(quest_id)
	if quest == null or int(quest.info.get("disableScreenMessage", 0)) != 0:
		return
	var targets: Array[Dictionary] = QuestData.get_entries(quest.complete_check, "mob")
	for index: int in targets.size():
		var count: int = QuestRecords.get_mob_count(progress, index)
		var needed: int = int(targets[index].get("count", 0))
		var had: bool = old_progress != null and str(old_progress).length() >= (index + 1) * 3
		if count == 0 or needed == 0 or (had and QuestRecords.get_mob_count(str(old_progress), index) == count):
			continue
		hud.quest_notices.show_mob(quest_id, index, int(targets[index].get("id", 0)), count, needed)


## How many of [param item_id] the character holds ("#c").
func _count_item(item_id: int) -> int:
	var held: int = 0
	for entry: Variant in field.inventory.get(ItemData.get_tab(item_id), { }).values():
		if entry is Array and int(entry[0]) == item_id:
			held += int(entry[1])
	return held


## The quest checks' view of the character: its level, job, items, skills and the time.
func refresh_context() -> void:
	if field.player_stats == null:
		return
	var context: QuestChecks.Context = field.quests.context
	var citizenship: String = field.quests.records.ex.get(Citizenship.RECORD, "")
	context.citizenship_town = Citizenship.get_active_town(citizenship)
	context.citizenship_grade = Citizenship.get_active_grade(citizenship)
	context.level = field.player_stats.level
	context.fame = field.player_stats.fame
	context.gender = field.player_stats.gender
	context.job = field.player_stats.job
	context.get_skill_level = func(skill_id: int) -> int:
		return int(field.player_stats.skills.get(skill_id, 0))
	context.count_item = func(item_id: int) -> int:
		var total: int = 0
		var slots: Dictionary = field.inventory.get(ItemData.get_tab(item_id), { })
		for slot: int in slots:
			if slot > 0 and int(slots[slot][0]) == item_id:
				total += int(slots[slot][1])
		return total
	context.now = int(Time.get_unix_time_from_system())
	# An instanced map counts as its template for quest map checks (field.md "Ships and instanced maps" 1).
	context.map_id = Assets.get_map_template(field.map_id)


## Applies one quest record update: the records, the complete checks, the NPC icons and the quest helper.
func _apply_quest_record(message: Dictionary) -> void:
	refresh_context()
	var quest_id: int = int(message["quest_id"])
	var old_progress: Variant = field.quests.records.started.get(quest_id)
	field.quests.apply_record(quest_id, int(message["state"]) as QuestRecords.State, message["value"])
	if int(message["state"]) == QuestRecords.State.STARTED:
		_show_mob_progress(quest_id, old_progress, str(message["value"]))
	_update_quest_icons()
	field.refresh_portal_gates()
	if hud.quest_helper != null:
		hud.quest_helper.on_record(int(message["quest_id"]), int(message["state"]) as QuestRecords.State)


## Applies the record updates held back outside towns, in arrival order.
func _flush_quest_records() -> void:
	_records_flushed_ms = field.time_ms
	var waiting: Array[Dictionary] = _deferred_records
	_deferred_records = []
	for message: Dictionary in waiting:
		_apply_quest_record(message)


## Re-runs the started quests' complete checks (items or stats changed) and the NPC icons.
func refresh() -> void:
	refresh_context()
	field.quests.refresh_completable()
	_update_quest_icons()
	_run_auto_start()


## autoStart quests that became startable (quests.md 14): autoAccept ones start with no dialog, the others get the
## gray "A quest has arrived!" line (SP 2801) and the QuestAlert sound (the head bulb is for selfStart quests).
func _run_auto_start() -> void:
	var found: Dictionary = field.quests.take_auto_start(Time.get_ticks_msec())
	for quest_id: int in found["accept"]:
		if field.connection != null and field.player != null:
			var quest: QuestData = Assets.quest(quest_id)
			var action: int = (
				QuestPackets.START_SCRIPT
				if quest != null and quest.start_check.has("startscript")
				else QuestPackets.START
			)
			field.connection.send(
				QuestPackets.quest_action(
					action,
					quest_id,
					0,
					int(field.player.controller.x),
					int(field.player.controller.y),
				)
			)
	if not (found["announce"] as Array).is_empty():
		hud.chat_log.add_line(QUEST_ARRIVED, ChatType.GRAY)
		Sfx.play(field, "Game/QuestAlert")


func on_controller_mode(_on: bool) -> void:
	field.quests.update_npc_icons(field.npcs)


func _update_quest_icons() -> void:
	field.quests.update_npc_icons(field.npcs)
	if hud.quest_window != null and hud.quest_window.visible:
		hud.quest_window.refresh()
	if hud.quest_helper != null:
		hud.quest_helper.expire(Time.get_ticks_msec())
		hud.quest_helper.refresh()
	# The head bulb: while a selfStart quest can start, except on "No Quest Alert" maps.
	if field.player != null:
		var limit: int = field.get_field_limit()
		field.player.set_quest_bulb(
			not field.quests.get_self_start_quests().is_empty() and not limit & MapInfoData.FieldLimit.NO_QUEST_ALERT
		)
	if hud.minimap != null:
		hud.minimap.refresh_npc_markers()


## A started quest just became completable: the fading "Quest Complete!" notice (quests.md 16).
func on_quest_completable(quest_id: int) -> void:
	var quest: QuestData = Assets.quest(quest_id)
	hud.show_quest_complete(quest.quest_name if quest != null else "")


## Result 14's notice (quests.md result 14; Phase 3 audit QST-07): "%s item inventory is full." with the tabs of the
## act's items for the character joined with " or " (SP 2231 / 2232), wrapped in SP 3076 when the act takes mesos.
func _get_quest_full_text(quest_id: int) -> String:
	var quest: QuestData = Assets.quest(quest_id)
	if quest == null:
		return ""
	var started: bool = field.quests.records.get_state(quest_id) == QuestRecords.State.STARTED
	var act: Dictionary = quest.complete_act if started else quest.start_act
	var tabs: PackedStringArray = []
	for entry: Dictionary in QuestData.get_entries(act, "item"):
		if (
			int(entry.get("count", 1)) <= 0
			or not QuestData.fits_entry(entry, field.player_stats.job, field.player_stats.gender)
		):
			continue
		var tab: String = TAB_NAMES.get(ItemData.get_tab(int(entry.get("id", 0))), "")
		if not tab in tabs:
			tabs.append(tab)
	var text: String = QUEST_INVENTORY_FULL % QUEST_OR.join(tabs)
	return QUEST_MONEY_OR % text if int(act.get("money", 0)) < 0 else text


## User effect 8's effect form (quests.md 1c): [param text] in the side messages, Effect/Quest.img/[param effect] as a
## free effect on the character (z 398500: above balloons, under damage numbers; no sound). It follows the character:
## the client hands Effect_General the user's own position vector (Phase 3 check VER-08, L-M).
func show_quest_effect(text: String, effect: int) -> void:
	if not text.is_empty():
		hud.side_messages.add_line(text)
	var art: SpriteAnimationSetData = Assets.effect(QUEST_EFFECT) if effect >= 0 else null
	if art == null or field.player == null:
		return
	var shown: OneShotEffect = OneShotEffect.play(
		field.free_effect_layer,
		art.get_animation(str(effect)),
		Vector2(field.player.shown_position),
	)
	if shown == null:
		return
	var follow := RemoteTransform2D.new()
	follow.update_rotation = false
	follow.update_scale = false
	field.player.add_child(follow)
	follow.remote_path = follow.get_path_to(shown)
	shown.tree_exiting.connect(follow.queue_free)


## The items a quest gave and took, one gray chat line each: "%s x%d earned. (%s)" / "%s x%d has been lost. (%s)"
## with the item's tab (SP 234 / 237; the tab names Equip / Use / Setup / Etc / Dec. / Cash, quests.md 1a).
func show_quest_items(entries: Array) -> void:
	for entry: Array in entries:
		var item_id: int = int(entry[0])
		var count: int = int(entry[1])
		var item: ItemData = Assets.item(item_id)
		var item_name: String = item.item_name if item != null else str(item_id)
		var tab: String = TAB_NAMES.get(ItemData.get_tab(item_id), "")
		var line: String = (
			(ITEM_EARNED % [item_name, count, tab])
			if count > 0
			else (ITEM_LOST % [item_name, -count, tab])
		)
		hud.chat_log.add_line(line, ChatType.GRAY)


func _on_quest_ex(message: Dictionary) -> void:
	field.quests.records.ex[int(message["quest_id"])] = str(message["value"])
	refresh_context()
	refresh()
	# A journal portal's find taken closes it.
	field.refresh_portal_gates()


func _on_quest_records(message: Dictionary) -> void:
	field.quests.context.journal_open = bool(message.get("journal_open", false))
	for quest_id: Variant in message.get("ex", { }):
		field.quests.records.ex[int(quest_id)] = str(message["ex"][quest_id])
	for quest_id: int in message["started"]:
		field.quests.records.apply(quest_id, QuestRecords.State.STARTED, message["started"][quest_id])
	for quest_id: int in message["completed"]:
		field.quests.records.apply(quest_id, QuestRecords.State.COMPLETED, message["completed"][quest_id])
	refresh_context()
	field.quests.refresh_completable([], true)
	refresh()


func _on_quest_record(message: Dictionary) -> void:
	# Applied at once everywhere: live, a kill's progress notice (and the quest-done notice) shows as the last hit is
	# queued (the user, 2026-10-27), not at the next 1000 ms flush quests.md 6 reads outside towns.
	_apply_quest_record(message)


func _on_quest_result(message: Dictionary) -> void:
	_flush_quest_records()
	if int(message["code"]) == QuestPackets.SUCCESS:
		field.quest_dialogs.on_success(int(message["quest_id"]), int(message.get("next_quest", 0)))
	var text: String = QUEST_RESULT_TEXTS.get(int(message["code"]), "")
	match int(message["code"]):
		QuestPackets.INVENTORY_FULL:
			text = _get_quest_full_text(int(message["quest_id"]))
		QuestPackets.EXPIRED:
			var expired: QuestData = Assets.quest(int(message["quest_id"]))
			hud.chat_log.add_line(QUEST_EXPIRED % (expired.quest_name if expired != null else ""), ChatType.GRAY)
	if not text.is_empty():
		hud.show_notice(text)
	_update_quest_icons()
