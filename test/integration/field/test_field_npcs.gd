## NPC conversations (server_npcs.gd, npc_script.gd: a String-talk NPC, Peter's send-off, Shanks's ship and the
## Henesys cab),
## quests (server_quests.gd: start, mob-kill progress, completion rewards, forfeit) and the
## recurring quest picks (server_recurring_quests.gd).
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

## Mushroom Town's east entrance NPCs: Peter (6, the weather or, after Todd's quest, the send-off; Todd's quest end)
## and Todd (7).
const PETER: int = 6
const TODD: int = 7
## Peter sends the character on to Snail Hunting Ground I.
const SNAIL_GROUND: int = 40
## JM From tha Streetz in Kerning City (a String talk).
const STRING_TALK_NPC: int = 401
## Shanks at Southperry: 150 mesos to Lith Harbor's "maple00".
const SOUTHPERRY: int = 60
const SHANKS: int = 15
## Roger's Apple (1002): Roger (3) on map 10; his scripts give Roger's Apple, then 3 Apples and 2 EXP.
const ROGER_MAP: int = 10
const ROGER: int = 3
const ROGERS_APPLE_QUEST: int = 1002
const ROGERS_APPLE: int = 2010000
const APPLE: int = 2010001
## Todd's How-to-Hunt: 3 kills of mob 1 and 3 of its item 4000000; 10 EXP and 3 of 2010002.
const TODD_QUEST: int = 1005
const QUEST_REWARD: int = 2010002
## The Henesys cab driver.
const CAB: int = 200
const LITH_HARBOR: int = 10000000

var harness: Harness


func before_each() -> void:
	seed(23)
	GameServer.unix_time_override = -1.0
	harness = Harness.new()


func _quest(action: int, quest_id: int, npc_id: int) -> Dictionary:
	var at: Vector2i = Helpers.npc_position(Helpers.MUSHROOM_EAST, npc_id)
	return QuestPackets.quest_action(action, quest_id, npc_id, at.x, at.y)


func test_string_talk_npc_says_its_line() -> void:
	var session: ClientSession = harness.join("Listener", Helpers.KERNING)
	harness.send(session, Helpers.talk(Helpers.KERNING, STRING_TALK_NPC))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(Harness.ops(replies), [Packet.NPC_DIALOG] as Array[int])
	assert_eq(int(replies[0]["type"]), NpcDialogs.SAY)
	assert_true(str(replies[0]["text"]).begins_with("#r[TODO_DIALOG]#k "))
	assert_snapshot("field/npcs_string_talk_dialog", replies[0])
	assert_not_null(session.character.conversation)
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.ASK_MENU, 1))
	harness.step(session)
	assert_not_null(session.character.conversation, "an answer of another type is ignored")
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.NEXT))
	assert_eq(harness.step(session), [] as Array[Dictionary])
	assert_null(session.character.conversation)


func test_closing_a_dialog_ends_the_conversation() -> void:
	var session: ClientSession = harness.join("Closer", Helpers.MUSHROOM_EAST)
	harness.send(session, Helpers.talk(Helpers.MUSHROOM_EAST, PETER))
	harness.step(session)
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, null))
	harness.step(session)
	assert_null(session.character.conversation)


func test_no_second_conversation_and_no_talk_while_dead() -> void:
	var session: ClientSession = harness.join("Busy", Helpers.MUSHROOM_EAST)
	harness.send(session, Helpers.talk(Helpers.MUSHROOM_EAST, PETER))
	harness.step(session)
	var script: NpcScript = session.character.conversation
	harness.send(session, Helpers.talk(Helpers.MUSHROOM_EAST, PETER))
	assert_eq(harness.step(session), [] as Array[Dictionary])
	assert_same(session.character.conversation, script)
	var dead: ClientSession = harness.join("Dead", Helpers.MUSHROOM_EAST)
	dead.character.stats.hp = 0
	harness.send(dead, Helpers.talk(Helpers.MUSHROOM_EAST, PETER))
	assert_eq(harness.step(dead), [] as Array[Dictionary])


func test_map_change_stops_the_conversation() -> void:
	var session: ClientSession = harness.join("Walker", Helpers.MUSHROOM_EAST)
	harness.send(session, Helpers.talk(Helpers.MUSHROOM_EAST, PETER))
	harness.step(session)
	var script: NpcScript = session.character.conversation
	harness.server.set_field(session, Helpers.HENESYS)
	harness.step(session)
	Helpers.enter(harness, session, Helpers.HENESYS)
	assert_null(session.character.conversation)
	assert_true(script.ended)


func test_peter_sends_the_character_on_after_todds_quest() -> void:
	var session: ClientSession = harness.join("Traveler", Helpers.MUSHROOM_EAST)
	harness.send(session, Helpers.talk(Helpers.MUSHROOM_EAST, PETER))
	var weather: Array[Dictionary] = harness.step(session)
	assert_eq(str(weather[0]["text"]), "Great weather today!", "before Todd's quest")
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.NEXT))
	harness.step(session)
	session.character.quests.apply(TODD_QUEST, QuestRecords.State.COMPLETED, 0)
	harness.send(session, Helpers.talk(Helpers.MUSHROOM_EAST, PETER))
	var first: Dictionary = harness.step(session)[0]
	assert_eq([first["prev"], first["next"]], [false, true])
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.NEXT))
	var second: Dictionary = harness.step(session)[0]
	assert_eq([second["prev"], second["next"]], [true, true])
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.NEXT))
	var last: Array[Dictionary] = harness.step(session)
	assert_eq(int(last[-1]["op"]), Packet.SET_FIELD)
	assert_eq(int(last[-1]["map_id"]), SNAIL_GROUND)
	assert_eq(session.pending_map_id, SNAIL_GROUND)


## Talks to Shanks with [param meso] mesos and answers Yes and Next; returns the session and the last page.
func _board_ship(meso: int) -> Array:
	var stats: CharacterStats = Helpers.make_stats("Sailor", 7, 0, meso)
	var session: ClientSession = harness.join("Sailor", SOUTHPERRY, stats)
	harness.send(session, Helpers.talk(SOUTHPERRY, SHANKS))
	harness.step(session)
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.YES_NO, NpcDialogs.YES))
	harness.step(session)
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.NEXT))
	return [session, harness.step(session)[0]]


func test_shanks_takes_the_fare_on_the_last_next() -> void:
	var boarding: Array = _board_ship(200)
	var session: ClientSession = boarding[0]
	var page: Dictionary = boarding[1]
	assert_eq([page["prev"], page["next"]], [true, true])
	assert_eq(session.character.stats.meso, 200, "not taken yet")
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.PREV))
	assert_eq(str(harness.step(session)[0]["text"]), "Bored of this place? Here...give me #e150 mesos#n first...")
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.NEXT))
	harness.step(session)
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.NEXT))
	var last: Array[Dictionary] = harness.step(session)
	assert_eq(session.character.stats.meso, 50)
	assert_eq(int(last[-1]["op"]), Packet.SET_FIELD)
	assert_eq(int(last[-1]["map_id"]), LITH_HARBOR)


func test_shanks_without_the_fare_says_so() -> void:
	var boarding: Array = _board_ship(149)
	var session: ClientSession = boarding[0]
	var page: Dictionary = boarding[1]
	assert_eq([page["prev"], page["next"]], [true, false], "Back and OK")
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.NEXT))
	assert_eq(harness.step(session), [] as Array[Dictionary])
	assert_eq(session.character.stats.meso, 149)
	assert_eq(session.pending_map_id, -1)
	assert_null(session.character.conversation)


## Answers [param answers] (dialog type, value) in turn; returns the last tick's replies.
func _answer(session: ClientSession, answers: Array) -> Array[Dictionary]:
	var replies: Array[Dictionary] = []
	for answer: Array in answers:
		harness.send(session, NpcPackets.npc_dialog_reply(answer[0], answer[1]))
		replies = harness.step(session)
	return replies


func test_rogers_apple_scripts() -> void:
	var session: ClientSession = harness.join("Apple", ROGER_MAP)
	var at: Vector2i = Helpers.npc_position(ROGER_MAP, ROGER)
	harness.send(session, QuestPackets.quest_action(QuestPackets.START_SCRIPT, ROGERS_APPLE_QUEST, ROGER, at.x, at.y))
	harness.step(session)
	var next: Array = [NpcDialogs.SAY, NpcDialogs.NEXT]
	var question: Array[Dictionary] = _answer(session, [next, next])
	assert_eq(int(question[0]["type"]), NpcDialogs.ACCEPT)
	var max_hp: int = session.character.stats.max_hp
	_answer(session, [[NpcDialogs.ACCEPT, NpcDialogs.YES]])
	assert_eq(session.character.quests.get_state(ROGERS_APPLE_QUEST), QuestRecords.State.STARTED, "on Accept")
	assert_eq(session.character.inventory.count_item(ROGERS_APPLE), 1)
	assert_eq(session.character.stats.hp, max_hp - floori(max_hp / 2.0))
	_answer(session, [next, next])
	assert_null(session.character.conversation)
	session.character.inventory.take_item(ROGERS_APPLE, 1)
	harness.send(session, QuestPackets.quest_action(QuestPackets.END_SCRIPT, ROGERS_APPLE_QUEST, ROGER, at.x, at.y))
	assert_eq(int(harness.step(session)[0]["next"]), 1, "not at full HP: one page")
	_answer(session, [next])
	assert_eq(session.character.quests.get_state(ROGERS_APPLE_QUEST), QuestRecords.State.STARTED)
	session.character.stats.hp = max_hp
	var experience: int = session.character.stats.experience
	harness.send(session, QuestPackets.quest_action(QuestPackets.END_SCRIPT, ROGERS_APPLE_QUEST, ROGER, at.x, at.y))
	harness.step(session)
	_answer(session, [next, next, next])
	assert_eq(session.character.quests.get_state(ROGERS_APPLE_QUEST), QuestRecords.State.COMPLETED)
	assert_eq(session.character.inventory.count_item(APPLE), 3)
	assert_eq(session.character.stats.experience, experience + 2)


func _ride_cab(meso: int) -> Array:
	var stats: CharacterStats = Helpers.make_stats("Rider", 10, 0, meso)
	var session: ClientSession = harness.join("Rider", Helpers.HENESYS, stats)
	harness.send(session, Helpers.talk(Helpers.HENESYS, CAB))
	var dialogs: Array[Dictionary] = harness.step(session)
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.NEXT))
	dialogs.append_array(harness.step(session))
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.ASK_MENU, 0))
	dialogs.append_array(harness.step(session))
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.YES_NO, NpcDialogs.YES))
	var last: Array[Dictionary] = harness.step(session)
	return [session, dialogs, last]


func test_cab_takes_a_beginner_to_lith_for_a_tenth() -> void:
	var ride: Array = _ride_cab(1000)
	var session: ClientSession = ride[0]
	var dialogs: Array[Dictionary] = ride[1]
	assert_eq(
		dialogs.map(
			func(dialog: Dictionary) -> int:
				return int(dialog["type"]),
		),
		[1, 6, 3],
	)
	assert_snapshot("field/npcs_cab_dialogs", dialogs)
	assert_eq(session.character.stats.meso, 920, "800 / 10")
	var last: Array[Dictionary] = ride[2]
	assert_eq(last[0], CharacterPackets.stat_changed({ "meso": 920 }))
	assert_eq(int(last[-1]["op"]), Packet.SET_FIELD)
	assert_eq(int(last[-1]["map_id"]), LITH_HARBOR)
	assert_null(session.character.conversation)


func test_cab_without_the_fare_says_so() -> void:
	var ride: Array = _ride_cab(10)
	var session: ClientSession = ride[0]
	var last: Array[Dictionary] = ride[2]
	assert_eq(Harness.ops(last), [Packet.NPC_DIALOG] as Array[int])
	assert_eq(session.character.stats.meso, 10)
	assert_eq(session.pending_map_id, -1)


func test_starting_a_quest_at_its_npc() -> void:
	var session: ClientSession = harness.join("Hunter", Helpers.MUSHROOM_EAST)
	harness.send(session, _quest(QuestPackets.START, TODD_QUEST, TODD))
	var replies: Array[Dictionary] = harness.step(session)
	var expected: Array[Dictionary] = [
		QuestPackets.quest_record(TODD_QUEST, QuestRecords.State.STARTED, "000"),
		QuestPackets.quest_result(QuestPackets.SUCCESS, TODD_QUEST, TODD, 0),
	]
	assert_eq(replies, expected)
	assert_eq(session.character.quests.get_state(TODD_QUEST), QuestRecords.State.STARTED)


func test_quest_start_refusals() -> void:
	var session: ClientSession = harness.join("Refused", Helpers.MUSHROOM_EAST)
	var unknown: Array[Dictionary] = [QuestPackets.quest_result(QuestPackets.UNKNOWN_ERROR)]
	harness.send(session, _quest(QuestPackets.START, TODD_QUEST, PETER))
	assert_eq(harness.step(session), unknown, "the wrong NPC")
	var far: Dictionary = _quest(QuestPackets.START, TODD_QUEST, TODD)
	far["x"] = int(far["x"]) + ServerNpcs.TALK_RANGE
	harness.send(session, far)
	assert_eq(harness.step(session), unknown, "too far from the NPC")
	session.character.stats.job = 100
	harness.send(session, _quest(QuestPackets.START, TODD_QUEST, TODD))
	# (The job change also asks for the job-change screenshot in the same tick.)
	assert_eq(harness.step(session)[0], unknown[0], "beginners only")
	assert_eq(session.character.quests.get_state(TODD_QUEST), QuestRecords.State.NOT_STARTED)


func test_kills_count_toward_the_quest() -> void:
	var session: ClientSession = harness.join("Counter", Helpers.MUSHROOM_EAST)
	harness.send(session, _quest(QuestPackets.START, TODD_QUEST, TODD))
	harness.step(session)
	var progress: Array = []
	for index: int in 4:
		var replies: Array[Dictionary] = Helpers.kill(harness, session, Helpers.first_mob(session))
		var record: Dictionary = Harness.first_op(replies, Packet.QUEST_RECORD)
		progress.append(record.get("value", "none"))
	assert_eq(progress, ["001", "002", "003", "none"], "counted up to the 3 needed")


func test_completing_a_quest_gives_its_rewards() -> void:
	var session: ClientSession = harness.join("Finisher", Helpers.MUSHROOM_EAST)
	harness.send(session, _quest(QuestPackets.START, TODD_QUEST, TODD))
	harness.step(session)
	for index: int in 3:
		Helpers.kill(harness, session, Helpers.first_mob(session))
	Helpers.give(session, Helpers.TUTORIAL_DROP, 3)
	harness.send(session, _quest(QuestPackets.COMPLETE, TODD_QUEST, PETER))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(session.character.quests.get_state(TODD_QUEST), QuestRecords.State.COMPLETED)
	assert_eq(session.character.inventory.count_item(Helpers.TUTORIAL_DROP), 0)
	assert_eq(session.character.inventory.count_item(QUEST_REWARD), 3)
	assert_eq(session.character.stats.experience, 3 + 10, "3 kills and the reward")
	# The record (its value is the completion time), then the items, EXP, the sound and the result.
	assert_eq(int(replies[0]["op"]), Packet.QUEST_RECORD)
	assert_eq(int(replies[0]["state"]), QuestRecords.State.COMPLETED)
	assert_snapshot("field/npcs_todd_complete_ops", Harness.ops(replies))
	assert_true(UserEffectPackets.quest_items_effect([[Helpers.TUTORIAL_DROP, -3], [QUEST_REWARD, 3]]) in replies)
	assert_true(MessagePackets.inc_exp(10, true, true) in replies)
	assert_eq(replies[-2], UserEffectPackets.quest_clear_effect())
	assert_eq(replies[-1], QuestPackets.quest_result(QuestPackets.SUCCESS, TODD_QUEST, PETER, 0))


func test_completion_refused_without_the_requirements() -> void:
	var session: ClientSession = harness.join("Early", Helpers.MUSHROOM_EAST)
	harness.send(session, _quest(QuestPackets.START, TODD_QUEST, TODD))
	harness.step(session)
	Helpers.give(session, Helpers.TUTORIAL_DROP, 3)
	harness.send(session, _quest(QuestPackets.COMPLETE, TODD_QUEST, PETER))
	var unknown: Array[Dictionary] = [QuestPackets.quest_result(QuestPackets.UNKNOWN_ERROR)]
	assert_eq(harness.step(session), unknown, "no kills yet")
	assert_eq(session.character.quests.get_state(TODD_QUEST), QuestRecords.State.STARTED)


func test_forfeiting_a_started_quest() -> void:
	var session: ClientSession = harness.join("Quitter", Helpers.MUSHROOM_EAST)
	harness.send(session, _quest(QuestPackets.START, TODD_QUEST, TODD))
	harness.step(session)
	harness.send(session, _quest(QuestPackets.FORFEIT, TODD_QUEST, TODD))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(
		replies,
		[QuestPackets.quest_record(TODD_QUEST, QuestRecords.State.NOT_STARTED, false)] as Array[Dictionary],
	)
	assert_eq(session.character.quests.get_state(TODD_QUEST), QuestRecords.State.NOT_STARTED)
	harness.send(session, _quest(QuestPackets.FORFEIT, TODD_QUEST, TODD))
	assert_eq(harness.step(session), [] as Array[Dictionary], "only a started quest")


func test_unknown_quest_is_ignored() -> void:
	var session: ClientSession = harness.join("Unknown", Helpers.MUSHROOM_EAST)
	harness.send(session, _quest(QuestPackets.START, 99999999, TODD))
	assert_eq(harness.step(session), [] as Array[Dictionary])


func test_recurring_picks_hold_for_their_period() -> void:
	var session: ClientSession = Helpers.connect_to(harness, "Regular")
	var picks: Array = session.character.quests.ex.keys()
	picks.sort()
	assert_eq(picks, [90007, 510001, 510002, 510003, 510004])
	for record: int in picks:
		assert_string_contains(str(session.character.quests.ex[record]), "period=")
	var replies: Array[Dictionary] = Helpers.enter(harness, session, Helpers.HENESYS)
	assert_eq(Harness.with_op(replies, Packet.QUEST_EX).size(), 0, "already picked for this period")
	session.character.quests.ex.erase(510001)
	harness.server.set_field(session, Helpers.EMPTY_HOUSE)
	harness.step(session)
	replies = Helpers.enter(harness, session, Helpers.EMPTY_HOUSE)
	var picked: Array[Dictionary] = Harness.with_op(replies, Packet.QUEST_EX)
	assert_eq(picked.size(), 1)
	assert_eq(int(picked[0]["quest_id"]), 510001)


## A pick the character can't start is made again once another of the pool can (the user, 2026-10-28): a new character's
## crafting weekly becomes Silas's "in Need of Help" once it has his apprenticeship and Smithing level 2.
func test_a_fallback_pick_is_made_again_once_a_quest_can_start() -> void:
	var session: ClientSession = Helpers.connect_to(harness, "Smith")
	var crafting: int = 90007
	session.character.stats.level = 30
	session.character.stats.skills[Crafting.get_skill(0)] = 2
	session.character.quests.apply(80008, QuestRecords.State.COMPLETED, 0)
	harness.server.set_field(session, Helpers.EMPTY_HOUSE)
	harness.step(session)
	Helpers.enter(harness, session, Helpers.EMPTY_HOUSE)
	var values: Dictionary = QuestRecords.parse_ex(session.character.quests.ex[crafting])
	assert_eq(str(values.get("craftingWeekly", "")), "80010", "the one that can start")


func after_each() -> void:
	GameServer.unix_time_override = -1.0


## The pools' periods follow the server clock (GameServer.get_unix_time,
## ac2dff2): the next day re-picks the daily pools only; the next Monday the
## weekly ones too.
func test_recurring_pools_repick_when_their_period_passes() -> void:
	var types: Dictionary[int, String] = { }
	for group: Variant in RecurringQuests.get_groups():
		types[int(group["qr_id"])] = str(group["type"])
	# Monday 2026-10-26 15:56 UTC.
	var monday: float = 1793030164.0
	GameServer.unix_time_override = monday
	var session: ClientSession = Helpers.connect_to(harness, "Regular")
	var daily: Array = []
	for record: int in session.character.quests.ex:
		if types.get(record, "") != "weekly":
			daily.append(record)
	daily.sort()
	assert_false(daily.is_empty())
	for days: int in [1, 7]:
		GameServer.unix_time_override = monday + days * 86400
		harness.server.set_field(session, Helpers.EMPTY_HOUSE)
		harness.step(session)
		var replies: Array[Dictionary] = Helpers.enter(harness, session, Helpers.EMPTY_HOUSE)
		var repicked: Array = Harness.with_op(replies, Packet.QUEST_EX).map(
			func(message: Dictionary) -> int:
				return int(message["quest_id"]),
		)
		repicked.sort()
		var expected: Array = (
			daily
			if days == 1
			else types.keys().filter(
				func(record: int) -> bool:
					return session.character.quests.ex.has(record),
			)
		)
		expected.sort()
		assert_eq(repicked, expected, "%d day(s) later" % days)


## Each 1st-job instructor hands out its class's "Beginner's" weapons (the user, 2026-10-28: live gives one).
func test_first_job_instructors_give_beginner_weapons() -> void:
	var expected: Dictionary = {
		"0000511": [1302016],
		"0000313": [1372008],
		"0000221": [1452008],
		"0000411": [1332017, 1472022],
	}
	for script_name: String in expected:
		var instructor: FirstJobInstructor = load("res://server/scripts/npc/%s.gd" % script_name).new()
		assert_eq(instructor.starting_items, Array(expected[script_name], TYPE_INT, "", null), script_name)
		for item_id: int in instructor.starting_items:
			var item: ItemData = Assets.item(item_id)
			assert_not_null(item, "%d exists" % item_id)
			assert_true(item.item_name.begins_with("Beginner's"), item.item_name)


## Casey (228, Henesys Park) sells a mini-game set again for 1,000 mesos once its quest is completed.
func test_casey_sells_a_set_again_after_its_quest() -> void:
	var park: int = 10001050
	var casey: int = 228
	var slime_and_pig: int = 4080001
	var session: ClientSession = harness.join("Gamer", park, Helpers.make_stats("Gamer", 20, 0, 1500))
	var buy_slime_and_pig: Callable = func() -> Array[Dictionary]:
		harness.send(session, Helpers.talk(park, casey))
		harness.step(session)
		return _answer(session, [[NpcDialogs.ASK_MENU, 1], [NpcDialogs.ASK_MENU, 0], [NpcDialogs.ASK_MENU, 1]])
	var refused: Array[Dictionary] = buy_slime_and_pig.call()
	assert_true(str(refused[0]["text"]).begins_with("#r[TODO_DIALOG]#k "), "the quest isn't done")
	_answer(session, [[NpcDialogs.SAY, NpcDialogs.NEXT]])
	session.character.quests.apply(80003, QuestRecords.State.COMPLETED, 0)
	var offer: Array[Dictionary] = buy_slime_and_pig.call()
	assert_eq(int(offer[0]["type"]), NpcDialogs.YES_NO)
	assert_string_contains(str(offer[0]["text"]), "#t%d# again" % slime_and_pig)
	var bought: Array[Dictionary] = _answer(session, [[NpcDialogs.YES_NO, NpcDialogs.YES]])
	assert_true(str(bought[-1]["text"]).begins_with("Here is your #t%d#." % slime_and_pig))
	assert_eq(session.character.inventory.count_item(slime_and_pig), 1)
	assert_eq(session.character.stats.meso, 500)
	_answer(session, [[NpcDialogs.SAY, NpcDialogs.NEXT]])
	assert_null(session.character.conversation)
	buy_slime_and_pig.call()
	var short: Array[Dictionary] = _answer(session, [[NpcDialogs.YES_NO, NpcDialogs.YES]])
	assert_true(str(short[-1]["text"]).begins_with("Please check and see"), "500 mesos isn't enough")
	assert_eq(session.character.inventory.count_item(slime_and_pig), 1)
	assert_eq(session.character.stats.meso, 500)


## Trainer Bartos (222): the Mar the Fairy item gets one line; the road's Yes gives his letter.
func test_bartos_menu() -> void:
	var road: int = 10001052
	var bartos: int = 222
	var letter: int = 4031035
	var session: ClientSession = harness.join("Walker", road)
	harness.send(session, Helpers.talk(road, bartos))
	assert_eq(int(harness.step(session)[0]["type"]), NpcDialogs.ASK_MENU)
	var lie: Array[Dictionary] = _answer(session, [[NpcDialogs.ASK_MENU, 1]])
	assert_true(str(lie[0]["text"]).begins_with("Hey, are you sure you've met #b#p317##k?"))
	assert_false(bool(lie[0]["next"]), "OK")
	_answer(session, [[NpcDialogs.SAY, NpcDialogs.NEXT]])
	harness.send(session, Helpers.talk(road, bartos))
	harness.step(session)
	_answer(session, [[NpcDialogs.ASK_MENU, 0], [NpcDialogs.YES_NO, NpcDialogs.YES]])
	assert_eq(session.character.inventory.count_item(letter), 1)


## Athena Pierce (221) has one line for a character of another class.
func test_athena_to_another_class() -> void:
	var school: int = 10001051
	var athena: int = 221
	var session: ClientSession = harness.join("Mage", school, Helpers.make_stats("Mage", 30, 200))
	harness.send(session, Helpers.talk(school, athena))
	var line: Dictionary = harness.step(session)[0]
	assert_true(str(line["text"]).begins_with("Don't you want to feel the excitement"))
	assert_false(bool(line["next"]), "OK")
