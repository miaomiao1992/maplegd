## The server's half of quests (decomp/spec/quests.md): it owns each character's [QuestRecords], re-runs the start
## and complete checks on every request ([QuestChecks]), applies Act/0 on start and Act/1 on complete (EXP, mesos,
## items filtered by job and gender then by "prop", the next quest, skills), counts mob kills into the progress
## strings and answers with record updates and results. Fame ("pop") and citizenship contribution
## ("citizenshipContr", to the quest's citizenship town) rewards apply; quest timers aren't in the clone yet.
class_name ServerQuests
extends RefCounted

## How far (each axis) the character may stand from the quest's NPC: the click talk range.
const NPC_RANGE: int = ServerNpcs.TALK_RANGE
## The account data key naming the one character that took The Marks We Leave Behind (0 or absent: none yet).
const JOURNAL_CHARACTER_KEY: String = "journal_character"


## The checks' view of [param session]'s character.
static func make_context(session: ClientSession) -> QuestChecks.Context:
	var character: ServerCharacter = session.character
	var context := QuestChecks.Context.new()
	context.level = character.stats.level
	context.job = character.stats.job
	context.fame = character.stats.fame
	context.gender = character.stats.gender
	context.records = character.quests
	context.count_item = func(item_id: int) -> int:
		return _count(character.inventory, item_id)
	context.get_skill_level = func(skill_id: int) -> int:
		return int(character.stats.skills.get(skill_id, 0))
	context.now = int(Time.get_unix_time_from_system())
	var citizenship: String = ServerCitizenship.get_text(character)
	context.citizenship_town = Citizenship.get_active_town(citizenship)
	context.citizenship_grade = Citizenship.get_active_grade(citizenship)
	context.journal_open = is_journal_open(session)
	return context


## Whether The Marks We Leave Behind is open to [param session]'s character (by choice): its account's beta column is
## set, and no other character of the account has taken it. A character that already holds one of its records takes it
## for the account when no one has.
static func is_journal_open(session: ClientSession) -> bool:
	if not bool(session.account_data.get("beta", false)) or session.character == null:
		return false
	var taken_by: int = int(session.account_data.get(JOURNAL_CHARACTER_KEY, 0))
	if taken_by == 0 and _holds_journal(session.character.quests):
		_take_journal(session)
		taken_by = session.character.id
	return taken_by == 0 or taken_by == session.character.id


## Whether [param records] has any of the journal's quests started or completed.
static func _holds_journal(records: QuestRecords) -> bool:
	for quest_id: int in range(QuestChecks.JOURNAL_FIRST, QuestChecks.JOURNAL_LAST + 1):
		if records.get_state(quest_id) != QuestRecords.State.NOT_STARTED:
			return true
	return false


## Marks [param session]'s character as the account's one journal character.
static func _take_journal(session: ClientSession) -> void:
	session.account_data[JOURNAL_CHARACTER_KEY] = session.character.id


## Sends every record (the first stage after connecting).
static func send_all(session: ClientSession) -> void:
	var records: QuestRecords = session.character.quests
	session.send_to_client(
		QuestPackets.quest_records(records.started, records.completed, records.ex, is_journal_open(session))
	)


## A quest request.
static func handle(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	var quest: QuestData = Assets.quest(int(message.get("quest_id", 0)))
	if quest == null or session.field == null:
		return
	match int(message.get("action", -1)):
		QuestPackets.START:
			start(session, quest, message)
		QuestPackets.COMPLETE:
			complete(server, session, quest, message)
		QuestPackets.START_SCRIPT:
			_run_script(server, session, quest, message, quest.start_check, "startscript", false)
		QuestPackets.END_SCRIPT:
			_run_script(server, session, quest, message, quest.complete_check, "endscript", true)
		QuestPackets.FAIL_SCRIPT:
			_run_script(server, session, quest, message, quest.complete_check, "failscript", false)
		QuestPackets.RESTORE_ITEM:
			_restore(session, quest, message)
		QuestPackets.FORFEIT:
			_forfeit(server, session, quest, message)


## Forfeits a started [param quest] (quests.md 4, the resign keys): Act/0's items flagged "resignRemove" are taken
## back (as many as it gave, up to what is held), the record goes back to not started, then the quest's
## "resignScript" (info) runs. Not modeled: which quests refuse with SP 2230.
static func _forfeit(server: GameServer, session: ClientSession, quest: QuestData, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	if character.quests.get_state(quest.id) != QuestRecords.State.STARTED:
		return
	for entry: Dictionary in QuestData.get_entries(quest.start_act, "item"):
		var item_id: int = int(entry.get("id", 0))
		var count: int = mini(int(entry.get("count", 1)), _count(character.inventory, item_id))
		if int(entry.get("resignRemove", 0)) == 0 or count <= 0:
			continue
		var changed: Dictionary = character.inventory.take_item(item_id, count)
		if not changed.is_empty():
			session.send_to_client(InventoryPackets.inventory_operation(ItemData.get_tab(item_id), changed))
	character.quests.apply(quest.id, QuestRecords.State.NOT_STARTED, false)
	session.send_to_client(QuestPackets.quest_record(quest.id, QuestRecords.State.NOT_STARTED, false))
	var script_name: String = str(quest.info.get("resignScript", ""))
	if not script_name.is_empty() and character.conversation == null:
		_launch_script(server, session, quest, message, script_name)


## Runs [param check]'s script [param key] for [param quest] (quests.md 4-6) as a conversation with the request's NPC:
## the start script when the start check passes (but for the script), the end script when the complete check passes
## ([param needs_complete]), the fail script when the quest is started. A script not written yet says so.
static func _run_script(
	server: GameServer,
	session: ClientSession,
	quest: QuestData,
	message: Dictionary,
	check: Dictionary,
	key: String,
	needs_complete: bool,
) -> void:
	var character: ServerCharacter = session.character
	var script_name: String = str(check.get(key, ""))
	if script_name.is_empty() or character.conversation != null:
		return
	var npc_id: int = int(message.get("npc_id", 0))
	var context: QuestChecks.Context = make_context(session)
	var records: QuestRecords = character.quests
	if key == "startscript":
		if (
			QuestChecks.check_start(quest, context, npc_id if _needs_npc(quest) else QuestChecks.ANY_NPC)
			!= QuestChecks.OK
		):
			return
	elif records.get_state(quest.id) != QuestRecords.State.STARTED:
		return
	elif needs_complete and QuestChecks.check_complete(quest, context, npc_id) != QuestChecks.OK:
		return
	_launch_script(server, session, quest, message, script_name)


## Starts quest script [param script_name] for [param quest] as a conversation with the request's NPC (a script not
## written yet says so).
static func _launch_script(
	server: GameServer,
	session: ClientSession,
	quest: QuestData,
	message: Dictionary,
	script_name: String,
) -> void:
	var character: ServerCharacter = session.character
	var npc_id: int = int(message.get("npc_id", 0))
	var path: String = QuestScript.SCRIPT_PATH % script_name
	var script: QuestScript = (
		(load(path) as GDScript).new() as QuestScript if ResourceLoader.exists(path) else TodoQuestScript.new()
	)
	if script is TodoQuestScript:
		(script as TodoQuestScript).script_name = script_name
	script.npc_id = npc_id if npc_id != 0 else QuestScript.DEFAULT_SPEAKER
	if npc_id == 0:
		# A selfStart quest's lines are the player's (RE 2026-10-28).
		script.param = NpcDialogs.PARAM_PLAYER_LEFT
	script.session = session
	script.server = server
	script.quest = quest
	script.request = message
	character.conversation = script
	ServerNpcs.run(character, script)


static func _needs_npc(quest: QuestData) -> bool:
	return int(quest.info.get("selfStart", 0)) == 0 and int(quest.info.get("autoStart", 0)) == 0


## Counts a kill of mob template [param mob_id] for [param session]'s started quests that need it (each entry up to
## its required count), sending the changed progress.
static func count_kill(session: ClientSession, mob_id: int) -> void:
	var records: QuestRecords = session.character.quests
	for quest_id: int in records.started.keys():
		var quest: QuestData = Assets.quest(quest_id)
		if quest == null:
			continue
		var mobs: Array[Dictionary] = QuestData.get_entries(quest.complete_check, "mob")
		var progress: String = records.started[quest_id]
		var changed: bool = false
		for index: int in mobs.size():
			if int(mobs[index].get("id", 0)) != mob_id:
				continue
			var count: int = QuestRecords.get_mob_count(progress, index)
			if count < int(mobs[index].get("count", 1)):
				progress = QuestRecords.set_mob_count(progress, index, count + 1, mobs.size())
				changed = true
		if changed:
			records.apply(quest_id, QuestRecords.State.STARTED, progress)
			session.send_to_client(QuestPackets.quest_record(quest_id, QuestRecords.State.STARTED, progress))


## Whether the character may get a drop of quest item [param item_id]: one of its started quests asks for it and
## doesn't have enough yet (drops.md 27; the client hides quest items no quest needs).
static func wants_item(character: ServerCharacter, item_id: int) -> bool:
	for quest_id: int in character.quests.started.keys():
		var quest: QuestData = Assets.quest(quest_id)
		if quest == null:
			continue
		for entry: Dictionary in QuestData.get_entries(quest.complete_check, "item"):
			if (
				int(entry.get("id", 0)) == item_id
				and _count(character.inventory, item_id) < int(entry.get("count", QuestChecks.CHECK_ITEM_DEFAULT_COUNT))
			):
				return true
	return false


## Starts [param quest] (a start request, or its start script with [param scripted]): the NPC near, the start check,
## Act/0. A quest with a start script only starts from it. [param anywhere]: a server rule starting it where the
## character stands (a script item), skipping the NPC. True when it started.
static func start(
	session: ClientSession,
	quest: QuestData,
	message: Dictionary,
	scripted: bool = false,
	anywhere: bool = false,
) -> bool:
	if quest.start_check.has("startscript") and not scripted:
		session.send_to_client(QuestPackets.quest_result(QuestPackets.UNKNOWN_ERROR))
		return false
	var npc_id: int = int(message.get("npc_id", 0))
	var self_started: bool = (
		int(quest.info.get("selfStart", 0)) != 0 or int(quest.info.get("autoStart", 0)) != 0 or anywhere
	)
	if not self_started and not _is_npc_near(session, npc_id, message):
		session.send_to_client(QuestPackets.quest_result(QuestPackets.UNKNOWN_ERROR))
		return false
	var context: QuestChecks.Context = make_context(session)
	if QuestChecks.check_start(quest, context, QuestChecks.ANY_NPC if self_started else npc_id) != QuestChecks.OK:
		session.send_to_client(QuestPackets.quest_result(QuestPackets.UNKNOWN_ERROR))
		return false
	var start_money: int = int(quest.start_act.get("money", 0))
	if not _can_pay(session, start_money):
		return false
	var lines: Array = []
	var code: int = _apply_items(session, quest.start_act, -1, lines)
	if code != QuestPackets.SUCCESS:
		session.send_to_client(QuestPackets.quest_result(code, quest.id))
		return false
	_send_gains(session, 0, lines, start_money, 0)
	var mobs: int = QuestData.get_entries(quest.complete_check, "mob").size()
	var progress: String = "000".repeat(mobs)
	session.character.quests.apply(quest.id, QuestRecords.State.STARTED, progress)
	if QuestChecks.is_journal(quest.id) and int(session.account_data.get(JOURNAL_CHARACTER_KEY, 0)) == 0:
		_take_journal(session)
	session.send_to_client(QuestPackets.quest_record(quest.id, QuestRecords.State.STARTED, progress))
	session.send_to_client(QuestPackets.quest_result(QuestPackets.SUCCESS, quest.id, npc_id, 0))
	return true


## Completes [param quest] (a complete request, or its end script with [param scripted]): the NPC near, the complete
## check, Act/1. A quest with an end script only completes from it. [param anywhere]: a server rule completing it
## where the character stands (a script portal), skipping the NPC. True when it completed.
static func complete(
	server: GameServer,
	session: ClientSession,
	quest: QuestData,
	message: Dictionary,
	scripted: bool = false,
	anywhere: bool = false,
) -> bool:
	if quest.complete_check.has("endscript") and not scripted:
		session.send_to_client(QuestPackets.quest_result(QuestPackets.UNKNOWN_ERROR))
		return false
	var npc_id: int = int(message.get("npc_id", 0))
	var self_completed: bool = int(quest.info.get("selfComplete", 0)) != 0 or anywhere
	if not self_completed and not _is_npc_near(session, npc_id, message):
		session.send_to_client(QuestPackets.quest_result(QuestPackets.UNKNOWN_ERROR))
		return false
	var context: QuestChecks.Context = make_context(session)
	if QuestChecks.check_complete(quest, context, QuestChecks.ANY_NPC if self_completed else npc_id) != QuestChecks.OK:
		session.send_to_client(QuestPackets.quest_result(QuestPackets.UNKNOWN_ERROR))
		return false
	# A script-tracked event quest (quests.md "Script-tracked event quests"): its data has no completion condition, so
	# the client offers the completion at any time; the server refuses until its own record is set.
	if not _is_script_condition_met(session.character, quest.id):
		session.send_to_client(QuestPackets.quest_result(QuestPackets.UNKNOWN_ERROR))
		return false
	var act: Dictionary = _with_script_rewards(quest)
	var character: ServerCharacter = session.character
	var money: int = int(act.get("money", 0))
	if not _can_pay(session, money):
		return false
	var rows: Array[Dictionary] = []
	var code: int = _plan_items(session, act, int(message.get("selection", -1)), rows)
	if code != QuestPackets.SUCCESS:
		session.send_to_client(QuestPackets.quest_result(code, quest.id))
		return false
	# CW's order: the record update, then the inventory and stat changes, then the result (quests.md Rewards 3).
	character.quests.apply(quest.id, QuestRecords.State.COMPLETED, context.now)
	session.send_to_client(QuestPackets.quest_record(quest.id, QuestRecords.State.COMPLETED, context.now))
	var lines: Array = []
	_give_items(session, rows, lines)
	var reward_exp: int = int(act.get("exp", 0))
	if reward_exp > 0:
		var changed: Array[String] = character.gain_exp(reward_exp, server.exp_table)
		session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(changed)))
	_send_gains(session, reward_exp, lines, money, int(act.get("pop", 0)))
	# Contribution goes to the reward's own town, its formula in the grade held there (characters.md "Citizenship").
	var contribution: Variant = act.get("citizenshipContr", { })
	var town: int = Citizenship.get_reward_town(contribution)
	if town != 0:
		var grade: int = int(ServerCitizenship.get_town(character, town)["grade"])
		ServerCitizenship.add_contribution(session, Citizenship.get_reward(contribution, grade), town)
	_give_skills(session, act)
	# Every completion plays the quest-clear sound (type 15) and no art on the character (live, 2026-10-23).
	session.send_to_client(UserEffectPackets.quest_clear_effect())
	session.send_to_client(
		QuestPackets.quest_result(QuestPackets.SUCCESS, quest.id, npc_id, int(act.get("nextQuest", 0)))
	)
	return true


## Whether the server's own condition of script-tracked quest [param quest_id] is met (true for every other
## quest): Moon Bunny's Rice Cake needs one clear of its party quest ([method MoonBunnyPartyQuest.has_cleared]).
static func _is_script_condition_met(character: ServerCharacter, quest_id: int) -> bool:
	if quest_id == MoonBunnyPartyQuest.QUEST:
		return MoonBunnyPartyQuest.has_cleared(character.quests)
	return true


## [param quest]'s Act/1 with the reward the server gives for a script-tracked quest (its Act is empty; assumed (M)
## from the quest's reward summary): one Moon Bunny's Rice Cake for quest 500015.
static func _with_script_rewards(quest: QuestData) -> Dictionary:
	if quest.id != MoonBunnyPartyQuest.QUEST:
		return quest.complete_act
	var act: Dictionary = quest.complete_act.duplicate(true)
	var items: Dictionary = act.get("item", { }) if act.get("item") is Dictionary else { }
	items[str(items.size())] = { "id": MoonBunnyPartyQuest.QUEST_REWARD, "count": 1 }
	act["item"] = items
	return act


## Whether the character can pay (or take) [param money] mesos; else the quest result says why.
static func _can_pay(session: ClientSession, money: int) -> bool:
	var meso: int = session.character.stats.meso
	if meso + money < 0:
		session.send_to_client(QuestPackets.quest_result(QuestPackets.NO_MESOS))
		return false
	if meso + money > ServerCharacter.MESO_CAP:
		session.send_to_client(QuestPackets.quest_result(QuestPackets.MESO_CAP))
		return false
	return true


## Applies a quest's mesos and fame and sends the gray chat lines in the live order (Phase 3 audit QST-01): the
## in-chat EXP line, the items given and taken ([param lines]: [item id, count] each), then the mesos and fame.
static func _send_gains(session: ClientSession, gained_exp: int, lines: Array, money: int, fame: int) -> void:
	var character: ServerCharacter = session.character
	if gained_exp > 0:
		session.send_to_client(MessagePackets.inc_exp(gained_exp, true, true))
	if not lines.is_empty():
		session.send_to_client(UserEffectPackets.quest_items_effect(lines))
	if money != 0:
		character.add_mesos(money)
		session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(["meso"])))
		session.send_to_client(MessagePackets.inc_meso(money))
	if fame != 0:
		character.stats.fame += fame
		session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(["fame"])))
		session.send_to_client(MessagePackets.inc_fame(fame))


## The lost-items request (quests.md 13): for a started quest, near the NPC, the start's plain item rows the
## character no longer holds in full come back (the shortfall).
static func _restore(session: ClientSession, quest: QuestData, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	if (
		character.quests.get_state(quest.id) != QuestRecords.State.STARTED
		or not _is_npc_near(session, int(message.get("npc_id", 0)), message)
	):
		return
	var missing: Dictionary = { }
	for entry: Dictionary in QuestData.get_entries(quest.start_act, "item"):
		var item_id: int = int(entry.get("id", 0))
		var need: int = int(entry.get("count", 1))
		if need <= 0 or int(entry.get("prop", 0)) != 0 or not _fits(entry, character):
			continue
		var short: int = need - _count(character.inventory, item_id)
		if short > 0:
			missing[str(missing.size())] = { "id": item_id, "count": short }
	if not missing.is_empty():
		var code: int = _apply_items(session, { "item": missing }, -1)
		if code != QuestPackets.SUCCESS:
			session.send_to_client(QuestPackets.quest_result(code, quest.id))


## Gives and takes [param act]'s items, all or nothing ([method _plan_items], then [method _give_items]): rows for
## another job or gender are skipped; "prop" 0 rows always apply, one "prop" > 0 row is picked by weight, and of the
## "prop" < 0 rows the one at [param selection]. Returns QUEST_SUCCESS, or QUEST_INVENTORY_FULL / QUEST_UNKNOWN_ERROR
## (nothing changed then).
static func _apply_items(session: ClientSession, act: Dictionary, selection: int, lines: Array = []) -> int:
	var rows: Array[Dictionary] = []
	var code: int = _plan_items(session, act, selection, rows)
	if code == QuestPackets.SUCCESS:
		_give_items(session, rows, lines)
	return code


## Picks [param act]'s item rows for the character (job / gender, one "prop" row by weight, the chosen one) into
## [param rows] and tests them on a copy of the inventory: success when they all fit, else the result code; nothing
## changes.
static func _plan_items(session: ClientSession, act: Dictionary, selection: int, rows: Array[Dictionary]) -> int:
	var character: ServerCharacter = session.character
	var weighted: Array[Dictionary] = []
	var chosen: Array[Dictionary] = []
	for entry: Dictionary in QuestData.get_entries(act, "item"):
		if not _fits(entry, character):
			continue
		var prop: int = int(entry.get("prop", 0))
		if prop == 0:
			rows.append(entry)
		elif prop > 0:
			weighted.append(entry)
		else:
			chosen.append(entry)
	if not weighted.is_empty():
		var total: int = 0
		for entry: Dictionary in weighted:
			total += int(entry["prop"])
		var roll: int = randi_range(0, total - 1)
		for entry: Dictionary in weighted:
			roll -= int(entry["prop"])
			if roll < 0:
				rows.append(entry)
				break
	if not chosen.is_empty():
		if selection < 0 or selection >= chosen.size():
			return QuestPackets.UNKNOWN_ERROR
		rows.append(chosen[selection])
	# Try everything on a copy first: either it all fits, or nothing changes.
	var trial := Inventory.new()
	trial.tabs = character.inventory.tabs.duplicate(true)
	trial.slot_counts = character.inventory.slot_counts.duplicate()
	for entry: Dictionary in rows:
		var item_id: int = int(entry.get("id", 0))
		var count: int = int(entry.get("count", 1))
		var item: ItemData = Assets.item(item_id)
		if item == null:
			continue
		var changed: Dictionary = (
			trial.take_item(item_id, -count)
			if count < 0
			else trial.add(item_id, count, item.get_slot_max(), Inventory.make_item_stats(item))
		)
		if changed.is_empty():
			return QuestPackets.INVENTORY_FULL if count > 0 else QuestPackets.UNKNOWN_ERROR
	return QuestPackets.SUCCESS


## Gives and takes [param rows] (planned by [method _plan_items]), sending each inventory change; [param lines]
## gets [item id, count] each for the chat lines.
static func _give_items(session: ClientSession, rows: Array[Dictionary], lines: Array) -> void:
	var character: ServerCharacter = session.character
	for entry: Dictionary in rows:
		var item_id: int = int(entry.get("id", 0))
		var count: int = int(entry.get("count", 1))
		var item: ItemData = Assets.item(item_id)
		if item == null:
			continue
		if count < 0:
			var changed: Dictionary = character.inventory.take_item(item_id, -count)
			session.send_to_client(InventoryPackets.inventory_operation(ItemData.get_tab(item_id), changed))
		else:
			GameServer.give_item(session, item_id, count)
		lines.append([item_id, count])


## Whether reward row [param entry] is for [param character]'s job and gender.
static func _fits(entry: Dictionary, character: ServerCharacter) -> bool:
	return QuestData.fits_entry(entry, character.stats.job, character.stats.gender)


## Teaches Act/1's skills ("skill": index → {"id", "skillLevel", "masterLevel", "job" list}).
static func _give_skills(session: ClientSession, act: Dictionary) -> void:
	var stats: CharacterStats = session.character.stats
	var learned: Dictionary = { }
	for entry: Dictionary in QuestData.get_entries(act, "skill"):
		var jobs: Variant = entry.get("job", { })
		if (
			jobs is Dictionary and not (jobs as Dictionary).is_empty()
			and not QuestChecks.is_job_allowed(jobs, stats.job)
		):
			continue
		var skill_id: int = int(entry.get("id", 0))
		# A profession's entry gives crafting EXP ("exp"), learning it at level 1 when new (the masters' quests).
		var profession: int = Crafting.get_profession_of_skill(skill_id)
		if profession >= 0:
			ServerCrafting.add_exp(session, profession, int(entry.get("exp", 0)))
			continue
		var level: int = maxi(int(entry.get("skillLevel", 0)), int(stats.skills.get(skill_id, 0)))
		stats.skills[skill_id] = level
		learned[skill_id] = level
	if not learned.is_empty():
		session.send_to_client(SkillPackets.skill_changed(learned))


static func _is_npc_near(session: ClientSession, npc_id: int, message: Dictionary) -> bool:
	var at := Vector2(int(message.get("x", 0)), int(message.get("y", 0)))
	for life: LifeData in session.field.data.life:
		if (
			life.type == LifeData.Type.NPC and life.template_id == npc_id and not life.hidden
			and int(at.distance_to(Vector2(life.x, life.cy))) < NPC_RANGE
		):
			return true
	return false


static func _count(inventory: Inventory, item_id: int) -> int:
	var total: int = 0
	for slot: Variant in inventory.tabs.get(ItemData.get_tab(item_id), { }).keys():
		var entry: Array = inventory.tabs[ItemData.get_tab(item_id)][slot]
		if int(slot) > 0 and int(entry[0]) == item_id:
			total += int(entry[1])
	return total
