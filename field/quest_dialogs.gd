## The client-local quest dialogs (decomp/spec/quests.md "Dialog flow (client-local)"): talking to an NPC with quests
## opens its quest menu, and picking a quest runs its start, completion or in-progress dialogs from the quest's Say
## lines; only the actions go to the server. Esc or the close button aborts and sends nothing.
class_name QuestDialogs
extends RefCounted

## A dialog answer arrived (the host's NPC dialog closed with it).
signal _answered(answer: Variant)

## The menu's section headers (UI/UtilDlgEx.img list art) and the script entry.
const TURN_IN_HEADER: String = "\r\n\r\n#fUI/UtilDlgEx.img/UtilDlgEx/list3#\r\n"
const AVAILABLE_HEADER: String = "\r\n\r\n#fUI/UtilDlgEx.img/UtilDlgEx/list1#\r\n"
const IN_PROGRESS_HEADER: String = "\r\n\r\n#fUI/UtilDlgEx.img/UtilDlgEx/list0#\r\n"
const ETC_HEADER: String = "\r\n\r\n#fUI/UtilDlgEx.img/UtilDlgEx/list2#\r\n"
const QUEST_LINE: String = "#d#L%d# %s#l#k\r\n"
const TALK_LINE: String = "#d#L%d# Talk to %s#l#k\r\n"
const IN_PROGRESS_SUFFIX: String = " (In Progress)"
const COMPLETE_SUFFIX: String = " (Complete)"
const NO_LINES_REWARDS: String = "#b#eYou will receive the following rewards:#k#n"
## The bulb menu's speaker and header (SP 2822).
const SELF_MENU_NPC: int = 9010000
const SELF_MENU_HEADER: String = "I feel this itch... Like there's something calling me. Something I've got to do."
## The order of the in-progress stop keys: the first failing check's key wins.
const STOP_KEYS: Dictionary[int, String] = {
	QuestChecks.COMPLETE_NPC: "npc",
	QuestChecks.COMPLETE_ITEM: "item",
	QuestChecks.COMPLETE_QUEST: "quest",
	QuestChecks.COMPLETE_MOB: "mob",
	QuestChecks.COMPLETE_LEVEL: "level",
}

var quests: ClientQuests
## Shows an NPC dialog and calls back with its answer: (npc_id, type, text, extra, on_answer).
var show_dialog: Callable
## Sends a request to the server.
var send: Callable
## The character's position (for the start / complete requests).
var get_position: Callable = func() -> Vector2i:
	return Vector2i.ZERO
## Sends the NPC's talk request (its script).
var talk_to_script: Callable

## The quest waiting for the server's success result: [quest id, npc, "0" start or "1" complete].
var _pending: Array = []


## Talks to [param npc_id]: its quest menu, or false when the NPC has no quests (the caller sends the talk request).
func talk(npc_id: int) -> bool:
	var index: QuestIndexData = Assets.quest_index()
	var tied: Array = index.npc_quests.get(npc_id, []) if index != null else []
	if tied.is_empty():
		return false
	var npc: NpcData = Assets.npc(npc_id)
	var has_script: bool = npc != null and npc.info.has("script")
	var lists: Dictionary = quests.get_npc_lists(npc_id)
	var startable: Array = _sorted(lists[ClientQuests.Kind.STARTABLE], true)
	var in_progress: Array = _sorted(lists[ClientQuests.Kind.IN_PROGRESS], false)
	var completable: Array = _sorted(lists[ClientQuests.Kind.COMPLETABLE], false)
	var header: String = npc.dialog_lines.get("d0", "") if npc != null else ""
	if startable.is_empty() and in_progress.is_empty() and completable.is_empty():
		if has_script:
			return false
		var all_done: bool = tied.all(
			func(quest_id: int) -> bool:
				return quests.records.get_state(quest_id) == QuestRecords.State.COMPLETED,
		)
		var line: String = npc.dialog_lines.get("d1", header) if all_done and npc != null else header
		if not line.is_empty():
			_say_chain(npc_id, PackedStringArray([line]))
		return true
	var text: String = header
	var picks: Array = []
	for section: Array in [
		[completable, TURN_IN_HEADER, COMPLETE_SUFFIX],
		[startable, AVAILABLE_HEADER, ""],
		[in_progress, IN_PROGRESS_HEADER, IN_PROGRESS_SUFFIX],
	]:
		if (section[0] as Array).is_empty():
			continue
		text += section[1]
		for quest_id: int in section[0]:
			text += QUEST_LINE % [picks.size(), _quest_label(quest_id) + section[2]]
			picks.append(quest_id)
	if has_script:
		text += ETC_HEADER + TALK_LINE % [picks.size(), npc.npc_name]
	_run_menu(npc_id, text, picks)
	return true


## The head bulb's menu (quests.md 15, mode 1): NPC 9010000 says SP 2822 over the startable selfStart quests,
## then the started ones; a single quest starts without the menu.
func talk_self() -> void:
	var startable: Array = _sorted(quests.get_self_start_quests(), true)
	var in_progress: Array = _sorted(quests.get_self_started_quests(), false)
	if startable.size() + in_progress.size() == 1:
		open_quest(int((startable + in_progress)[0]), SELF_MENU_NPC)
		return
	if startable.is_empty() and in_progress.is_empty():
		return
	var text: String = SELF_MENU_HEADER
	var picks: Array = []
	for section: Array in [[startable, AVAILABLE_HEADER, ""], [in_progress, IN_PROGRESS_HEADER, IN_PROGRESS_SUFFIX]]:
		if (section[0] as Array).is_empty():
			continue
		text += section[1]
		for quest_id: int in section[0]:
			text += QUEST_LINE % [picks.size(), _quest_label(quest_id) + section[2]]
			picks.append(quest_id)
	_run_menu(SELF_MENU_NPC, text, picks)


func _run_menu(npc_id: int, text: String, picks: Array) -> void:
	var choice: Variant = await _ask(npc_id, NpcDialogs.ASK_MENU, text, { })
	if choice == null or int(choice) < 0:
		return
	if int(choice) >= picks.size():
		talk_to_script.call(npc_id)
		return
	open_quest(int(picks[int(choice)]), npc_id)


## Runs [param quest_id]'s dialog with [param npc_id]: start, complete or in progress, by its state.
func open_quest(quest_id: int, npc_id: int) -> void:
	var quest: QuestData = Assets.quest(quest_id)
	if quest == null:
		return
	if quests.records.get_state(quest_id) != QuestRecords.State.STARTED:
		_start(quest, npc_id)
	elif QuestChecks.check_complete(quest, quests.context, npc_id) == QuestChecks.OK:
		_complete(quest, npc_id)
	else:
		_show_in_progress(quest, npc_id)


## Rule 6: Say/0's lines as Says, the last an Accept / Decline; Accept sends the start, Decline shows Say/0/no.
func _start(quest: QuestData, npc_id: int) -> void:
	if quest.start_check.has("startscript"):
		_send_action(QuestPackets.START_SCRIPT, quest, npc_id, -1)
		return
	if int(quest.info.get("autoAccept", 0)) != 0:
		_send_action(QuestPackets.START, quest, npc_id, -1)
		return
	if not quest.say.has("0"):
		return
	var lines: PackedStringArray = QuestData.get_lines(quest.say["0"])
	if lines.is_empty():
		_send_action(QuestPackets.START, quest, npc_id, -1)
		return
	if not await _say_or_quiz(npc_id, quest.say["0"], lines.slice(0, lines.size() - 1)):
		return
	var answer: Variant = await _ask(npc_id, NpcDialogs.ACCEPT, lines[lines.size() - 1], { })
	if answer == null or int(answer) == NpcDialogs.CLOSED:
		return
	if int(answer) == NpcDialogs.YES:
		_send_action(QuestPackets.START, quest, npc_id, -1)
	else:
		await _say_chain(npc_id, QuestData.get_lines((quest.say["0"] as Dictionary).get("no", { })))


## Rule 10: Say/1's lines, the last with the reward blocks (an AskMenu when an item is to be chosen).
func _complete(quest: QuestData, npc_id: int) -> void:
	if quest.complete_check.has("endscript"):
		_send_action(QuestPackets.END_SCRIPT, quest, npc_id, -1)
		return
	var lines: PackedStringArray = QuestData.get_lines(quest.say.get("1", { }))
	var choices: Array[Dictionary] = _get_choice_items(quest)
	var citizenship: String = quests.records.ex.get(Citizenship.RECORD, "")
	var grades: Dictionary = { }
	for town: int in Citizenship.TOWNS:
		grades[town] = int(Citizenship.get_town(citizenship, town)["grade"])
	var rewards: String = reward_text(quest, choices, quests.context.job, quests.context.gender, grades)
	var act: Dictionary = quest.complete_act
	var has_rewards: bool = (
		not QuestData.get_entries(act, "item").is_empty() or int(act.get("exp", 0)) > 0
		or int(act.get("money", 0)) > 0 or int(act.get("pop", 0)) > 0
		or act.has("citizenshipContr") or not QuestData.get_entries(act, "skill").is_empty()
	)
	if lines.is_empty() and not has_rewards:
		_send_action(QuestPackets.COMPLETE, quest, npc_id, -1)
		return
	if not await _say_or_quiz(npc_id, quest.say.get("1", { }), lines.slice(0, maxi(lines.size() - 1, 0))):
		return
	var last: String = lines[lines.size() - 1] if not lines.is_empty() else NO_LINES_REWARDS
	if not choices.is_empty():
		var pick: Variant = await _ask(npc_id, NpcDialogs.ASK_MENU, last + rewards, { })
		if pick != null and int(pick) >= 0:
			_send_action(QuestPackets.COMPLETE, quest, npc_id, int(pick))
		return
	var ok: Variant = await _ask(npc_id, NpcDialogs.SAY, last + rewards, { "prev": false, "next": false })
	if ok != null and int(ok) != NpcDialogs.CLOSED:
		_send_action(QuestPackets.COMPLETE, quest, npc_id, -1)


## Rule 12: only the first failing check's stop line (stop/<key>, then stop/default, then the NPC's d0).
func _show_in_progress(quest: QuestData, npc_id: int) -> void:
	if quest.complete_check.has("failscript"):
		_send_action(QuestPackets.FAIL_SCRIPT, quest, npc_id, -1)
		return
	var code: int = QuestChecks.check_complete(quest, quests.context, npc_id)
	var stops: Dictionary = (
		(quest.say.get("1", { }) as Dictionary).get("stop", { }) if quest.say.get("1") is Dictionary else { }
	)
	# Rule 13: at the start NPC, with a start item lost, the "lost" lines, then the lost-items request.
	var lost := (
		QuestData.get_lines((quest.say.get("1", { }) as Dictionary).get("lost", { }))
		if quest.say.get("1") is Dictionary
		else PackedStringArray()
	)
	if code == QuestChecks.COMPLETE_NPC and not lost.is_empty() and _is_start_item_lost(quest):
		if await _say_chain(npc_id, lost):
			send.call(
				QuestPackets.quest_action(
					QuestPackets.RESTORE_ITEM,
					quest.id,
					npc_id,
					get_position.call().x,
					get_position.call().y,
				)
			)
		return
	var lines := QuestData.get_lines(stops.get(STOP_KEYS.get(code, "default"), { }))
	if lines.is_empty():
		lines = QuestData.get_lines(stops.get("default", { }))
	if lines.is_empty():
		var npc: NpcData = Assets.npc(npc_id)
		var d0: String = npc.dialog_lines.get("d0", "") if npc != null else ""
		if not d0.is_empty():
			lines = PackedStringArray([d0])
	await _say_chain(npc_id, lines)


## The server's success result: the quest's "yes" lines, then the success acknowledgment (action 7); a next quest
## opens its start dialog right away (rules 8, 11).
func on_success(quest_id: int, next_quest: int) -> void:
	if _pending.is_empty() or int(_pending[0]) != quest_id:
		return
	var npc_id: int = _pending[1]
	var part: String = _pending[2]
	_pending.clear()
	var quest: QuestData = Assets.quest(quest_id)
	var node: Variant = quest.say.get(part, { }) if quest != null else { }
	await _say_chain(npc_id, QuestData.get_lines((node as Dictionary).get("yes", { }) if node is Dictionary else { }))
	send.call(QuestPackets.quest_action(QuestPackets.SUCCESS_ACK, quest_id))
	if next_quest > 0:
		var next: QuestData = Assets.quest(next_quest)
		if next != null and QuestChecks.check_start(next, quests.context, npc_id) == QuestChecks.OK:
			_start(next, npc_id)


func _send_action(action: int, quest: QuestData, npc_id: int, selection: int) -> void:
	var at: Vector2i = get_position.call()
	# Starts (plain or scripted) say Say/0's lines on success, completions Say/1's.
	var starting: bool = action == QuestPackets.START or action == QuestPackets.START_SCRIPT
	_pending = [quest.id, npc_id, "0" if starting else "1"]
	send.call(QuestPackets.quest_action(action, quest.id, npc_id, at.x, at.y, selection))


## Whether a quest item [param quest]'s start gave is no longer held (quests.md 13).
func _is_start_item_lost(quest: QuestData) -> bool:
	for entry: Dictionary in QuestData.get_entries(quest.start_act, "item"):
		var need: int = int(entry.get("count", 1))
		if (
			need > 0 and int(entry.get("prop", 0)) == 0
			and quests.context.count_item.call(int(entry.get("id", 0))) < need
		):
			return true
	return false


## The Says before the last line, or for a quiz ([param node] "ask" = 1; quests.md 7) AskMenus of each line's own
## options: a pick with a stop/<line>/<pick> text shows it and ends the flow. False when closed or stopped.
func _say_or_quiz(npc_id: int, node: Variant, lines: PackedStringArray) -> bool:
	if node is not Dictionary or int((node as Dictionary).get("ask", 0)) != 1:
		return await _say_lines(npc_id, lines)
	var stops: Dictionary = (node as Dictionary).get("stop", { })
	for index: int in lines.size():
		var pick: Variant = await _ask(npc_id, NpcDialogs.ASK_MENU, lines[index], { })
		if pick == null or int(pick) < 0:
			return false
		var wrong: Dictionary = stops.get(str(index), { }) if stops.get(str(index)) is Dictionary else { }
		var text: String = str(wrong.get(str(int(pick)), ""))
		if not text.is_empty():
			await _say_chain(npc_id, PackedStringArray([text]))
			return false
	return true


## Shows [param lines] as Says with Prev from the second on and always Next; false when closed (Prev is treated
## as going back a line).
func _say_lines(npc_id: int, lines: PackedStringArray) -> bool:
	var index: int = 0
	while index < lines.size():
		var answer: Variant = await _ask(npc_id, NpcDialogs.SAY, lines[index], { "prev": index > 0, "next": true })
		if answer == null or int(answer) == NpcDialogs.CLOSED:
			return false
		index = index - 1 if int(answer) == NpcDialogs.PREV else index + 1
	return true


## Shows [param lines] as a Say chain with OK on the last.
func _say_chain(npc_id: int, lines: PackedStringArray) -> bool:
	for index: int in lines.size():
		var last: bool = index == lines.size() - 1
		var answer: Variant = await _ask(npc_id, NpcDialogs.SAY, lines[index], { "prev": index > 0, "next": not last })
		if answer == null or int(answer) == NpcDialogs.CLOSED:
			return false
	return true


func _ask(npc_id: int, type: int, text: String, extra: Dictionary) -> Variant:
	# The bulb's menu and the selfStart quests' lines are the player's (RE 2026-10-28, quests.md 15).
	if npc_id == SELF_MENU_NPC:
		extra = extra.duplicate()
		extra["param"] = int(extra.get("param", 0)) | NpcDialogs.PARAM_PLAYER_LEFT
	show_dialog.call(
		npc_id,
		type,
		text,
		extra,
		func(_type: int, answer: Variant) -> void:
			_answered.emit(answer),
	)
	return await _answered


## The menu label: "(Lv.N) " for a minimum level, then the name.
static func _quest_label(quest_id: int) -> String:
	var quest: QuestData = Assets.quest(quest_id)
	if quest == null:
		return str(quest_id)
	var level: int = int(quest.start_check.get("lvmin", 0))
	return ("(Lv.%d) " % level if level > 0 else "") + quest.quest_name


## [param ids] sorted by Check/0 "lvmin", then by id.
static func _sorted(ids: Array, _startable: bool) -> Array:
	var sorted: Array = ids.duplicate()
	sorted.sort_custom(
		func(a: int, b: int) -> bool:
			var level_a: int = int(Assets.quest(a).start_check.get("lvmin", 0))
			var level_b: int = int(Assets.quest(b).start_check.get("lvmin", 0))
			return level_a < level_b if level_a != level_b else a < b,
	)
	return sorted


## Act/1's items to choose from ("prop" < 0) that fit the character's job and gender, as the server filters them
## (Phase 3 audit QST-02).
func _get_choice_items(quest: QuestData) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	for entry: Dictionary in QuestData.get_entries(quest.complete_act, "item"):
		if (
			int(entry.get("prop", 0)) < 0 and int(entry.get("count", 1)) > 0
			and QuestData.fits_entry(entry, quests.context.job, quests.context.gender)
		):
			choices.append(entry)
	return choices


## The reward text after the last line (quests.md 10a): "#w" (no drawing; it ends the typewriter reveal), the
## choice items (an AskMenu) or the item block (random items under "5/0", given items, skills), then EXP, mesos and
## fame lines, and a closing "#w". [param choices] are the "prop" < 0 items, listed as menu entries; item rows for
## another job or gender than [param job] / [param gender] are left out.
## [param citizenship_grades]: town → the grade held there (the contribution formula).
static func reward_text(
	quest: QuestData,
	choices: Array[Dictionary],
	job: int,
	gender: int,
	citizenship_grades: Dictionary = { },
) -> String:
	var act: Dictionary = quest.complete_act
	var text: String = "#w"
	if not choices.is_empty():
		text += "\r\n\r\n#fUI/QuestIcon.img/3/0#\r\n"
		for index: int in choices.size():
			var choice_id: int = int(choices[index]["id"])
			text += "#L%d##v%d:# %d of #t%d::# #l\r\n" % [
				index,
				choice_id,
				int(choices[index].get("count", 1)),
				choice_id,
			]
	var random: Array[Dictionary] = []
	var given: Array[Dictionary] = []
	for entry: Dictionary in QuestData.get_entries(act, "item"):
		if int(entry.get("count", 1)) <= 0 or not QuestData.fits_entry(entry, job, gender):
			continue
		var prop: int = int(entry.get("prop", 0))
		if prop > 0:
			random.append(entry)
		elif prop == 0:
			given.append(entry)
	var skills: Array[Dictionary] = QuestData.get_entries(act, "skill")
	if not random.is_empty() or not given.is_empty() or not skills.is_empty():
		text += "\r\n\r\n#fUI/QuestIcon.img/4/0#\r\n"
		# Random items show only as the "?" box: live, Lucas's Reply lists none of its helmets (the user, 2026-10-27).
		if not random.is_empty():
			text += "#FUI/QuestIcon.img/5/0#\r\n"
		for entry: Dictionary in given:
			text += _item_line(entry)
		for entry: Dictionary in skills:
			text += "#s%07d:# #q%07d:# \r\n" % [int(entry.get("id", 0)), int(entry.get("id", 0))]
	var tail: String = ""
	if int(act.get("exp", 0)) > 0:
		tail += "#fUI/QuestIcon.img/8/0# %d Exp\r\n" % int(act["exp"])
	if int(act.get("money", 0)) > 0:
		tail += "#fUI/QuestIcon.img/7/0# %d Mesos\r\n" % int(act["money"])
	if int(act.get("pop", 0)) > 0:
		tail += "#fUI/QuestIcon.img/6/0# %d\r\n" % int(act["pop"])
	var contribution: Variant = act.get("citizenshipContr", { })
	var town: int = Citizenship.get_reward_town(contribution)
	var amount: int = Citizenship.get_reward(contribution, citizenship_grades.get(town, 0))
	if Citizenship.TOWN_NAMES.has(town) and amount > 0:
		tail += "%s %d %s Contribution\r\n" % [Citizenship.REWARD_ICON, amount, Citizenship.TOWN_NAMES[town]]
	text += "\r\n" + tail
	if not tail.is_empty():
		text += "\r\n"
	return text + "#w"


static func _item_line(entry: Dictionary) -> String:
	var item_id: int = int(entry.get("id", 0))
	return "#v%d:# #t%d:# x %d\r\n" % [item_id, item_id, int(entry.get("count", 1))]
