## The Henesys pet NPCs, as recorded live (docs/dialogue/219.md, 223.md): Trainer Frod (223) takes Bartos's letter
## and gives the summoned pet 8 closeness; Cloy (219) sells the Pet Ability Transfer Scroll for 250,000 mesos.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

const HENESYS_PARK: int = 10001050
const PET_WALKING_ROAD_TOP: int = 10001052
const CLOY: int = 219
const FROD: int = 223
const KITTY: int = 5000000
const LETTER: int = 4031035
const TRANSFER_SCROLL: int = 4160000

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


## A character on Frod's map with the letter and a Brown Kitty, summoned when [param summoned].
func _frod_visitor(summoned: bool) -> ClientSession:
	var session: ClientSession = harness.join("Walker", PET_WALKING_ROAD_TOP)
	Social.give(session, LETTER)
	var slot: int = Social.give(session, KITTY)
	if summoned:
		harness.send(session, PetPackets.pet(Pets.Action.SUMMON, { "slot": slot }))
		harness.step(session)
		ServerNpcs.stop(session)
	return session


func test_frod_takes_the_letter_and_raises_closeness_by_8() -> void:
	var session: ClientSession = _frod_visitor(true)
	var answers: Array = [[NpcDialogs.SAY, NpcDialogs.NEXT], [NpcDialogs.SAY, NpcDialogs.NEXT]]
	var dialogs: Array[Dictionary] = _talk(session, PET_WALKING_ROAD_TOP, FROD, answers)
	assert_eq(dialogs.size(), 2)
	assert_true(str(dialogs[1]["text"]).begins_with("What do you think?"))
	assert_true(bool(dialogs[1]["prev"]) and bool(dialogs[1]["next"]), "the last page has Back and Next")
	assert_eq(int(ServerPets.get_pet(session.character)["closeness"]), 8)
	assert_eq(session.character.inventory.count_item(LETTER), 0)


func test_frod_without_a_pet_out_keeps_the_letter() -> void:
	var session: ClientSession = _frod_visitor(false)
	var dialogs: Array[Dictionary] = _talk(session, PET_WALKING_ROAD_TOP, FROD, [[NpcDialogs.SAY, NpcDialogs.NEXT]])
	assert_true(str(dialogs[-1]["text"]).contains(NpcScript.TODO_DIALOG))
	assert_eq(session.character.inventory.count_item(LETTER), 1)


func test_frod_without_the_letter_goofs_off() -> void:
	var session: ClientSession = harness.join("Walker", PET_WALKING_ROAD_TOP)
	var dialogs: Array[Dictionary] = _talk(session, PET_WALKING_ROAD_TOP, FROD, [])
	assert_eq(dialogs.size(), 1)
	assert_true(str(dialogs[0]["text"]).begins_with("My brother told me"))
	assert_false(bool(dialogs[0]["next"]), "one page with OK")


func _buy_scroll(meso: int) -> ClientSession:
	var session: ClientSession = harness.join("Buyer", HENESYS_PARK, Social.stats("Buyer", 10, meso))
	var answers: Array = [
		[NpcDialogs.SAY, NpcDialogs.NEXT],
		[NpcDialogs.ASK_MENU, 11],
		[NpcDialogs.SAY, NpcDialogs.NEXT],
		[NpcDialogs.YES_NO, NpcDialogs.YES],
	]
	_talk(session, HENESYS_PARK, CLOY, answers)
	return session


func test_cloy_sells_the_transfer_scroll() -> void:
	var session: ClientSession = _buy_scroll(300000)
	assert_eq(session.character.inventory.count_item(TRANSFER_SCROLL), 1)
	assert_eq(session.character.stats.meso, 50000)


func test_cloy_without_the_mesos_sells_nothing() -> void:
	var session: ClientSession = _buy_scroll(249999)
	assert_eq(session.character.inventory.count_item(TRANSFER_SCROLL), 0)
	assert_eq(session.character.stats.meso, 249999)
