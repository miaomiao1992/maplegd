## The crafting masters' talk (server/scripts/crafting_master.gd; docs/dialogue/208.md, 303.md, 503.md, 504.md): the
## String line before the apprenticeship, then CW's questions menu with one answer page each.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

## Vicious (Woodcrafting, quest 80017) in the Henesys Market.
const VICIOUS: int = 208
const WOODCRAFTING_QUEST: int = 80017

var harness: Harness


func before_each() -> void:
	harness = Harness.new()


func test_before_the_apprenticeship_the_master_says_its_string_line() -> void:
	var session: ClientSession = harness.join("Novice", Helpers.HENESYS_MARKET)
	harness.send(session, Helpers.talk(Helpers.HENESYS_MARKET, VICIOUS))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(Harness.ops(replies), [Packet.NPC_DIALOG] as Array[int])
	assert_eq(int(replies[0]["type"]), NpcDialogs.SAY)
	assert_true(str(replies[0]["text"]).begins_with("#r[TODO_DIALOG]#k "))


func test_after_the_apprenticeship_each_question_has_its_answer() -> void:
	var session: ClientSession = harness.join("Carpenter", Helpers.HENESYS_MARKET)
	session.character.quests.apply(WOODCRAFTING_QUEST, QuestRecords.State.COMPLETED, 0)
	harness.send(session, Helpers.talk(Helpers.HENESYS_MARKET, VICIOUS))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(int(replies[0]["type"]), NpcDialogs.ASK_MENU)
	var menu: String = str(replies[0]["text"])
	assert_true(menu.begins_with("You've been keeping up with your woodcrafting, right?"))
	assert_string_contains(menu, "\r\n#L0##bWhat exactly is woodcrafting?#l\r\n#L1#How do I level up")
	assert_true(menu.ends_with("#L4#Tell me about Two-Handed Weapon Crafting Catalyst.#l#k"))
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.ASK_MENU, 3))
	replies = harness.step(session)
	assert_eq(int(replies[0]["type"]), NpcDialogs.SAY)
	assert_string_contains(str(replies[0]["text"]), "the #bWoodcrafting Station#k is essential.")
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.NEXT))
	assert_eq(harness.step(session), [] as Array[Dictionary])
	assert_null(session.character.conversation, "Next on the answer ends the chat")
