## The Kerning party quest's run on the server (party_quests.gd, kerning_party_quest.gd):
## starting it for a party of four, its stage clock, a stage clear's EXP, drop-outs and the time
## limit sending everyone to the exit. Parties are formed with party request messages.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

var harness: Harness


func before_each() -> void:
	seed(41)
	harness = Harness.new()


## [param count] characters of [param level] in Kerning City, the first leading a party of all
## of them; every one holds a coupon and a pass.
func _party(count: int, level: int = KerningPartyQuest.MIN_LEVEL) -> Array[ClientSession]:
	var members: Array[ClientSession] = []
	var items: Dictionary[int, int] = { KerningPartyQuest.COUPON: 3, KerningPartyQuest.PASS: 1 }
	for index: int in count:
		var character_name: String = "Member%d" % index
		var stats: CharacterStats = Helpers.make_stats(character_name, level)
		members.append(harness.join(character_name, Helpers.KERNING, stats, [], items))
	harness.send(members[0], PartyPackets.party_request(PartyPackets.CREATE))
	harness.tick()
	for index: int in range(1, count):
		harness.send(
			members[0],
			PartyPackets.party_request(PartyPackets.INVITE_PLAYER, { "name": "Member%d" % index }),
		)
		harness.tick()
		harness.send(
			members[index],
			PartyPackets.party_reply(members[0].character.id, PartyPackets.INVITE_ACCEPTED),
		)
		harness.tick()
	for member: ClientSession in members:
		Harness.take(member)
	return members


## Starts the run and moves everyone into Stage 1.
func _start(members: Array[ClientSession]) -> KerningPartyQuest:
	assert_eq(harness.server.party_quests.start_kpq(members[0]), PartyQuests.StartResult.STARTED)
	var run: KerningPartyQuest = null
	for member: ClientSession in members:
		var replies: Array[Dictionary] = Harness.take(member)
		Helpers.follow(harness, member, replies)
		run = harness.server.party_quests.get_run_of_map(member.field.map_id)
	return run


func test_party_is_formed_with_requests() -> void:
	var members: Array[ClientSession] = _party(4)
	var party: ServerParty = harness.world.parties.get_party(members[0].character.id)
	assert_not_null(party)
	assert_eq(party.member_ids.size(), 4)
	assert_eq(party.leader_id, members[0].character.id)


func test_start_needs_a_party_its_leader_four_members_and_the_level() -> void:
	var quests: PartyQuests = harness.server.party_quests
	var loner: ClientSession = harness.join(
		"Loner",
		Helpers.KERNING,
		Helpers.make_stats("Loner", 30),
	)
	assert_eq(quests.start_kpq(loner), PartyQuests.StartResult.NO_PARTY)
	var three: Array[ClientSession] = _party(3)
	assert_eq(quests.start_kpq(three[1]), PartyQuests.StartResult.NOT_LEADER)
	assert_eq(quests.start_kpq(three[0]), PartyQuests.StartResult.MEMBER_COUNT)


func test_start_refused_below_level_21() -> void:
	var members: Array[ClientSession] = _party(4, KerningPartyQuest.MIN_LEVEL - 1)
	assert_eq(harness.server.party_quests.start_kpq(members[0]), PartyQuests.StartResult.LEVEL)


func test_start_takes_the_coupons_and_sends_everyone_to_stage_1() -> void:
	var members: Array[ClientSession] = _party(4)
	assert_eq(harness.server.party_quests.start_kpq(members[0]), PartyQuests.StartResult.STARTED)
	for member: ClientSession in members:
		var replies: Array[Dictionary] = Harness.take(member)
		assert_eq(member.character.inventory.count_item(KerningPartyQuest.COUPON), 0)
		assert_eq(member.character.inventory.count_item(KerningPartyQuest.PASS), 0)
		var moved: Dictionary = Harness.first_op(replies, Packet.SET_FIELD)
		assert_eq(int(moved["map_id"]), KerningPartyQuest.STAGE_MAPS[0])
		assert_eq(Harness.with_op(replies, Packet.INVENTORY_OPERATION).size(), 2)


func test_stage_entry_starts_the_run_clock() -> void:
	var members: Array[ClientSession] = _party(4)
	harness.server.party_quests.start_kpq(members[0])
	var replies: Array[Dictionary] = Helpers.follow(harness, members[0], Harness.take(members[0]))
	var run: KerningPartyQuest = harness.server.party_quests.get_run_of_map(members[0].field.map_id)
	assert_not_null(run)
	assert_eq(run.get_stage(members[0].field.map_id), 1)
	@warning_ignore("integer_division")
	var seconds: int = (run.end_ms - harness.server.now_ms) / 1000
	assert_eq(Harness.first_op(replies, Packet.CLOCK), ClockPackets.clock_timer(seconds))
	assert_eq(seconds, 1799, "30 minutes, less the tick it took to enter")


func test_clearing_a_stage_gives_the_members_there_exp() -> void:
	var members: Array[ClientSession] = _party(4)
	var run: KerningPartyQuest = _start(members)
	for member: ClientSession in members:
		Harness.take(member)
	run.clear(1)
	var replies: Array[Dictionary] = Harness.take(members[1])
	assert_true(MessagePackets.inc_exp(KerningPartyQuest.CLEAR_EXP[0], true, true) in replies)
	assert_eq(members[1].character.stats.experience, KerningPartyQuest.CLEAR_EXP[0])
	var gate: Dictionary = FieldEffectPackets.field_effect(
		FieldEffectPackets.OBJECT_SHOW,
		{ "name": KerningPartyQuest.GATE },
	)
	assert_true(gate in replies)
	assert_snapshot("field/party_quest_clear_ops", Harness.ops(replies))


func test_run_ends_when_too_few_are_left() -> void:
	var members: Array[ClientSession] = _party(4)
	var run: KerningPartyQuest = _start(members)
	for index: int in range(1, 4):
		harness.server.disconnect_client(members[index])
	harness.tick()
	assert_true(run.ended)
	assert_eq(
		Harness.first_op(Harness.take(members[0]), Packet.SET_FIELD),
		TransferPackets.set_field(KerningPartyQuest.EXIT_MAP),
	)


func test_run_ends_when_time_is_up() -> void:
	var members: Array[ClientSession] = _party(4)
	var run: KerningPartyQuest = _start(members)
	for member: ClientSession in members:
		Harness.take(member)
	harness.tick(KerningPartyQuest.RUN_MS)
	assert_true(run.ended)
	for member: ClientSession in members:
		assert_eq(member.pending_map_id, KerningPartyQuest.EXIT_MAP)
	assert_null(harness.server.party_quests.get_run_of_map(KerningPartyQuest.STAGE_MAPS[0]))
