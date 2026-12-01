## Quests through the client-side Field (quests.md "Dialog flow
## (client-local)", "Quest progress notice", 16): the NPC Chat key at Todd
## opens his quest menu, its dialogs end in the start request, the server's
## record reaches the client's quest records, the quest helper and the quest
## window; kills count up (the mob notices), the "Quest Complete!" notice, and
## the turn-in at Peter gives the rewards (EXP and items into the inventory).
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")
const Helpers := preload("res://test/integration/client/hud_helpers.gd")
## Todd's How to Hunt: 3 kills of mob 1 and 3 of item 4000000; 10 EXP and 3
## of 2010002.
const TODD_QUEST: int = 1005
const QUEST_ITEM: int = 4000000
const REWARD: int = 2010002
const TUTORIAL_MOB: int = 1

var client: ClientFixture
var _saved_dialog_position: Variant


func before_each() -> void:
	_saved_dialog_position = NpcDialog.saved_position
	NpcDialog.saved_position = null
	client = ClientFixture.new(self)


func after_each() -> void:
	# The quest helper's redrawn lines are detached and queued for freeing:
	# one frame frees them (else GUT counts them as orphans).
	await wait_process_frames(1)
	client.free_field()
	NpcDialog.saved_position = _saved_dialog_position


func _start() -> void:
	await client.start("Hero", Helpers.MUSHROOM_EAST)


## Answers the open NPC dialogs (the first menu item, Accept, Next, OK, Yes)
## until none is open; returns each shown as [type, buttons, text].
func _answer_all(max_dialogs: int = 12) -> Array:
	var shown: Array = []
	for index: int in max_dialogs:
		if not client.field.hud.is_npc_dialog_open():
			break
		var type: int = client.field.hud.npc_dialog.type
		var buttons: PackedStringArray = Helpers.dialog_buttons(client)
		shown.append([type, Array(buttons), Helpers.dialog_text(client)])
		if type == NpcDialogs.ASK_MENU:
			Helpers.choose(client, 0)
			continue
		for button_name: String in ["Accept", "Next", "OK", "Yes"]:
			if buttons.has(button_name):
				Helpers.press(client, button_name)
				break
	return shown


## Waits out the deferred quest records outside towns (the 1000 ms flush).
func _settle() -> void:
	client.step(40)


func _start_todd_quest() -> Array:
	Helpers.chat_with(client, Helpers.TODD)
	var shown: Array = _answer_all()
	_settle()
	return shown


## The quest requests the client sent, as [action, quest, npc].
func _quest_actions() -> Array:
	return client.sent_with_op(Packet.QUEST_ACTION).map(
		func(message: Dictionary) -> Array:
			return [int(message["action"]), int(message["quest_id"]), int(message["npc_id"])],
	)


## Kills one tutorial mob with the request the client sends (one melee line
## of its remaining HP).
func _kill_one() -> bool:
	var session: ClientSession = Helpers.own_session(client)
	var ids: Array = session.field.mobs.keys()
	ids.sort()
	for id: int in ids:
		var mob: ServerMob = session.field.mobs[id]
		if mob.hp <= 0 or mob.data.id != TUTORIAL_MOB:
			continue
		var target: Dictionary = { "id": mob.id, "damage": [mob.hp], "delays": [0], "critical": [] }
		client.connection.send(CombatPackets.attack(Packet.MELEE_ATTACK, 0, 0, [target]))
		client.step(3)
		return true
	return false


func test_todd_quest_menu_dialogs_send_the_start() -> void:
	await _start()
	assert_eq(client.field.quests.records.get_state(TODD_QUEST), QuestRecords.State.NOT_STARTED)
	var shown: Array = _start_todd_quest()
	assert_eq(client.sent_with_op(Packet.NPC_TALK), [] as Array[Dictionary], "no talk request")
	assert_eq((shown[0] as Array)[0], NpcDialogs.ASK_MENU, "the quest menu first")
	assert_eq((shown[1] as Array)[0], NpcDialogs.ACCEPT, "then asks to accept")
	assert_eq((shown[-1] as Array)[0], NpcDialogs.SAY, "the start's yes line after success")
	assert_snapshot("client/hud/todd_start_dialogs", shown)
	var actions: Array = _quest_actions()
	assert_has(actions, [QuestPackets.START, TODD_QUEST, Helpers.TODD])
	assert_has(actions, [QuestPackets.SUCCESS_ACK, TODD_QUEST, 0], "the success acknowledged")
	# (The auto-start quests the field sends on its own come first.)
	assert_snapshot("client/hud/todd_start_actions", actions)
	assert_eq(
		Helpers.own_session(client).character.quests.get_state(TODD_QUEST),
		QuestRecords.State.STARTED,
	)
	assert_eq(client.field.quests.records.started.get(TODD_QUEST), "000")
	assert_false(client.field.hud.is_npc_dialog_open())


func test_started_quest_shows_in_the_helper_and_quest_window() -> void:
	await _start()
	_start_todd_quest()
	var helper: QuestHelper = client.field.hud.quest_helper
	assert_has(helper.listed, TODD_QUEST, "auto-added to the quest helper")
	var quest: QuestData = Assets.quest(TODD_QUEST)
	client.field.hud.toggle_quest_window()
	var window: QuestWindow = client.field.hud.quest_window
	window.cycle_tab(1)
	await wait_process_frames(2)
	assert_true(window.visible)
	var texts: PackedStringArray = Helpers.texts_of(window)
	assert_true(
		Array(texts).any(
			func(text: String) -> bool:
				return text.contains(quest.quest_name),
		),
		"the quest window lists %s: %s" % [quest.quest_name, texts],
	)


## Each kill moves the record's mob count; past the 3 needed nothing more is
## recorded. The mob notice shows the count.
func test_kills_count_up_in_the_quest_record() -> void:
	await _start()
	_start_todd_quest()
	var progress: Array = []
	for index: int in 4:
		assert_true(_kill_one(), "a mob to kill")
		_settle()
		progress.append(client.field.quests.records.started.get(TODD_QUEST, "none"))
	assert_eq(progress, ["001", "002", "003", "003"])
	var mob: MobData = Assets.mob(TUTORIAL_MOB)
	assert_has(
		Helpers.texts_of(client.field.hud.quest_notices),
		"%s 3 / 3" % mob.mob_name,
		"the mob notice",
	)


## With the kills and the items the quest becomes completable: the fading
## "Quest Complete!" notice; turning it in at Peter gives 10 EXP and 3 of
## 2010002 and takes the 3 items.
func test_completing_at_peter_gives_the_rewards() -> void:
	await _start()
	_start_todd_quest()
	for index: int in 3:
		_kill_one()
	_settle()
	assert_eq(Helpers.hud_nodes(client, "QuestCompleteNotice").size(), 0)
	Helpers.make_item(client, QUEST_ITEM, 3)
	_settle()
	assert_eq(Helpers.count_item(client, QUEST_ITEM), 3)
	assert_eq(
		Helpers.hud_nodes(client, "QuestCompleteNotice").size(),
		1,
		"the Quest Complete! notice",
	)
	var exp_before: int = client.field.player_stats.experience
	var chat_from: int = client.field.hud.chat_log.lines.size()
	assert_true(Helpers.chat_with(client, Helpers.PETER))
	var shown: Array = _answer_all()
	_settle()
	assert_snapshot("client/hud/peter_turn_in_dialogs", shown)
	var actions: Array = _quest_actions()
	assert_has(actions, [QuestPackets.COMPLETE, TODD_QUEST, Helpers.PETER])
	assert_eq(client.field.quests.records.get_state(TODD_QUEST), QuestRecords.State.COMPLETED)
	assert_false(client.field.quests.records.started.has(TODD_QUEST))
	assert_eq(Helpers.count_item(client, QUEST_ITEM), 0)
	assert_eq(Helpers.count_item(client, REWARD), 3)
	assert_eq(client.field.player_stats.experience, exp_before + 10)
	assert_false(TODD_QUEST in client.field.hud.quest_helper.listed, "off the helper")
	assert_snapshot("client/hud/peter_turn_in_chat", Helpers.chat_entries(client, chat_from))
