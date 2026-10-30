## The alchemists' crafting trades (NpcScript.exchange): Arwen the Fairy (304, Ellinia) and Eurek the Alchemist
## (605, Sleepywood), as recorded live (docs/dialogue/304.md, 605.md).
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

const ELLINIA: int = 10002000
const SLEEPYWOOD: int = 10005000
const ARWEN: int = 304
const EUREK: int = 605
const MOON_ROCK: int = 4010107
const INGOTS: Array[int] = [4010100, 4010101, 4010102, 4010103, 4010104, 4010105, 4010106]
const MAGIC_ROCK: int = 4006000

var harness: Harness


func before_each() -> void:
	harness = Harness.new()


## Talks to [param npc_id] of [param map_id] and gives [param answers] ([type, value] pairs) in turn; the dialogs
## shown, the last one included.
func _talk(session: ClientSession, map_id: int, npc_id: int, answers: Array) -> Array[Dictionary]:
	harness.send(session, Helpers.talk(map_id, npc_id))
	var dialogs: Array[Dictionary] = harness.step(session)
	for answer: Array in answers:
		harness.send(session, NpcPackets.npc_dialog_reply(int(answer[0]), answer[1]))
		dialogs.append_array(harness.step(session))
	return dialogs.filter(
		func(message: Dictionary) -> bool:
			return int(message.get("op", -1)) == Packet.NPC_DIALOG,
	)


func _arwen_moon_rock(items: Dictionary[int, int], meso: int) -> Array:
	var stats: CharacterStats = Helpers.make_stats("Crafter", 40, 100, meso)
	var session: ClientSession = harness.join("Crafter", ELLINIA, stats, [], items)
	var answers: Array = [
		[NpcDialogs.SAY, NpcDialogs.NEXT],
		[NpcDialogs.ASK_MENU, 0],
		[NpcDialogs.YES_NO, NpcDialogs.YES],
	]
	return [session, _talk(session, ELLINIA, ARWEN, answers)]


func test_arwen_makes_a_moon_rock() -> void:
	var items: Dictionary[int, int] = { }
	for ingot: int in INGOTS:
		items[ingot] = 2
	var result: Array = _arwen_moon_rock(items, 15000)
	var session: ClientSession = result[0]
	var dialogs: Array[Dictionary] = result[1]
	assert_eq(dialogs.size(), 4)
	assert_true(str(dialogs[2]["text"]).begins_with("So you want to make a Moon Rock?"))
	assert_eq(session.character.inventory.count_item(MOON_ROCK), 1)
	for ingot: int in INGOTS:
		assert_eq(session.character.inventory.count_item(ingot), 1)
	assert_eq(session.character.stats.meso, 5000)


func test_arwen_without_the_mesos_changes_nothing() -> void:
	var items: Dictionary[int, int] = { }
	for ingot: int in INGOTS:
		items[ingot] = 1
	var result: Array = _arwen_moon_rock(items, 9999)
	var session: ClientSession = result[0]
	var dialogs: Array[Dictionary] = result[1]
	assert_true(str(dialogs[-1]["text"]).begins_with("Are you sure you have everything?"))
	assert_true(bool(dialogs[-1]["next"]), "the Moon Rock's page has Next")
	assert_eq(session.character.inventory.count_item(MOON_ROCK), 0)
	assert_eq(session.character.inventory.count_item(INGOTS[0]), 1)
	assert_eq(session.character.stats.meso, 9999)


func test_arwen_refuses_a_beginner() -> void:
	var session: ClientSession = harness.join("Stranger", ELLINIA, Helpers.make_stats("Stranger", 50, 0, 0))
	var dialogs: Array[Dictionary] = _talk(session, ELLINIA, ARWEN, [])
	assert_eq(dialogs.size(), 1)
	assert_true(str(dialogs[0]["text"]).contains(NpcScript.TODO_DIALOG))


func test_eurek_makes_five_magic_rocks() -> void:
	var items: Dictionary[int, int] = { 4000047: 20, 4000045: 25, 4020101: 1 }
	var session: ClientSession = harness.join(
		"Alchemist",
		SLEEPYWOOD,
		Helpers.make_stats("Alchemist", 30, 200, 5000),
		[],
		items,
	)
	var answers: Array = [
		[NpcDialogs.SAY, NpcDialogs.NEXT],
		[NpcDialogs.ASK_MENU, 0],
		[NpcDialogs.ASK_MENU, 0],
		[NpcDialogs.YES_NO, NpcDialogs.YES],
	]
	var dialogs: Array[Dictionary] = _talk(session, SLEEPYWOOD, EUREK, answers)
	assert_eq(dialogs.size(), 5)
	assert_eq(
		str(dialogs[3]["text"]),
		(
			"To make #b5 #t4006000#s#k, I'll need the following items. Most of them can be obtained by hunting, so "
			+ "it won't be terribly difficult for you to get them. What do you think? Do you want some?\r\n\r\n#b"
			+ "#v4000047# 20 #t4000047#s\r\n#v4000045# 20 #t4000045#s\r\n#v4020101# #t4020101#\r\n"
			+ "#fUI/QuestIcon.img/7/0# 5000 mesos#k"
		),
	)
	assert_eq(session.character.inventory.count_item(MAGIC_ROCK), 5)
	assert_eq(session.character.inventory.count_item(4000045), 5)
	assert_eq(session.character.inventory.count_item(4020101), 0)
	assert_eq(session.character.stats.meso, 0)


func test_eurek_without_the_items_asks_to_check() -> void:
	var session: ClientSession = harness.join("Short", SLEEPYWOOD, Helpers.make_stats("Short", 30, 200, 5000))
	var answers: Array = [
		[NpcDialogs.SAY, NpcDialogs.NEXT],
		[NpcDialogs.ASK_MENU, 1],
		[NpcDialogs.ASK_MENU, 3],
		[NpcDialogs.YES_NO, NpcDialogs.YES],
	]
	var dialogs: Array[Dictionary] = _talk(session, SLEEPYWOOD, EUREK, answers)
	assert_true(str(dialogs[-1]["text"]).begins_with("Please check and see"))
	assert_eq(session.character.stats.meso, 5000)
