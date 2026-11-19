## The Moon Bunny's Rice Cake party quest on the server (party_quests.gd, moon_bunny_party_quest.gd,
## server_field.gd): Tory's entry checks, the nuts' seeds, the seed -> moonflower -> full moon ->
## Moon Bunny chain, the bunny's rice cakes, mobs hurting it through the friendly-mob request, the
## failures (its death, the clock), the clear with its rewards and quest 500015's gate, Tory's
## Primrose Seed exchange and the quest items taken on the way out.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

const TORY: int = 800019
const TIMMY: int = 800020
const GROWLIE: int = 800021
## The first nut template (action "moonItem0") and its linked copy "moonItem1".
const NUT: int = 1000001
const LINKED_NUT: int = 1000002
const STIRGE: int = 800020

var harness: Harness


func before_each() -> void:
	seed(43)
	harness = Harness.new()


## [param count] characters of [param level] in Henesys Park, the first leading a party of all of
## them; every one holds [param items].
func _party(
	count: int,
	level: int = MoonBunnyPartyQuest.MIN_LEVEL,
	items: Dictionary[int, int] = { },
) -> Array[ClientSession]:
	var members: Array[ClientSession] = []
	for index: int in count:
		var character_name: String = "Member%d" % index
		var stats: CharacterStats = Helpers.make_stats(character_name, level)
		members.append(harness.join(character_name, MoonBunnyPartyQuest.HENESYS_PARK, stats, [], items))
	harness.send(members[0], PartyPackets.party_request(PartyPackets.CREATE))
	harness.tick()
	for index: int in range(1, count):
		harness.send(members[0], PartyPackets.party_request(PartyPackets.INVITE_PLAYER, { "name": "Member%d" % index }))
		harness.tick()
		harness.send(members[index], PartyPackets.party_reply(members[0].character.id, PartyPackets.INVITE_ACCEPTED))
		harness.tick()
	for member: ClientSession in members:
		Harness.take(member)
	return members


## Everyone follows the SET_FIELD waiting for it; returns each member's replies on entering.
func _follow_all(members: Array[ClientSession]) -> Array:
	var entered: Array = []
	for member: ClientSession in members:
		entered.append(Helpers.follow(harness, member, Harness.take(member)))
	return entered


## A party of three taken from Tory into the run's Shortcut.
func _enter(items: Dictionary[int, int] = { }) -> Array[ClientSession]:
	var members: Array[ClientSession] = _party(MoonBunnyPartyQuest.MEMBERS, MoonBunnyPartyQuest.MIN_LEVEL, items)
	assert_eq(harness.server.party_quests.start_moon_bunny(members[0]), PartyQuests.StartResult.STARTED)
	_follow_all(members)
	return members


## A party of three on Primrose Hill with the stage running.
func _start_stage() -> Array[ClientSession]:
	var members: Array[ClientSession] = _enter()
	var run: MoonBunnyPartyQuest = _run_of(members[0])
	assert_true(run.start_stage(members[0]))
	_follow_all(members)
	for member: ClientSession in members:
		Harness.take(member)
	return members


func _run_of(session: ClientSession) -> MoonBunnyPartyQuest:
	return harness.server.party_quests.get_moon_bunny_run(session.field.map_id)


## The reactors of [param field] with template [param template_id], in placement order.
func _reactors(field: ServerField, template_id: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for reactor: Dictionary in field.reactors.values():
		if (reactor["template"] as ReactorTemplate).id == template_id:
			found.append(reactor)
	return found


## Drops one [param item_id] from [param session]'s inventory at [param reactor] and lets it land.
func _drop_at(session: ClientSession, item_id: int, reactor: Dictionary) -> Array[Dictionary]:
	Helpers.give(session, item_id)
	var tab: int = ItemData.get_tab(item_id)
	var slot: int = 0
	for candidate: int in Helpers.slots(session, tab):
		if int(Helpers.slots(session, tab)[candidate][0]) == item_id:
			slot = candidate
	harness.send(session, InventoryPackets.item_move(tab, slot, 0, 1, int(reactor["x"]), int(reactor["y"])))
	harness.tick()
	Harness.take(session)
	return harness.step(session, ServerField.ITEM_REACTOR_DELAY_MS)


## Plants every flower of [param session]'s stage; returns the replies of the last planting.
func _plant_all(session: ClientSession) -> Array[Dictionary]:
	var replies: Array[Dictionary] = []
	for index: int in MoonBunnyPartyQuest.SEED_COUNT:
		var flower: Dictionary = _reactors(session.field, MoonBunnyPartyQuest.FIRST_FLOWER + index)[0]
		replies = _drop_at(session, MoonBunnyPartyQuest.FIRST_SEED + index, flower)
	return replies


## Sends the friendly-mob-damaged request for the bunny from [param session], a stage mob attacking.
func _mob_hits_bunny(session: ClientSession, run: MoonBunnyPartyQuest) -> Array[Dictionary]:
	var attacker: int = 0
	for mob: ServerMob in session.field.mobs.values():
		if not mob.data.is_friendly():
			attacker = mob.id
			break
	harness.send(session, MobPackets.mob_hit_by_mob(attacker, session.character.id, run.bunny_id))
	return harness.step(session)


func _notices(replies: Array[Dictionary]) -> Array:
	var texts: Array = []
	for message: Dictionary in Harness.with_op(replies, Packet.NOTICE_LINE):
		texts.append(str(message["text"]))
	return texts


func test_tory_stands_in_henesys_park_and_the_quest_is_offered() -> void:
	assert_ne(Helpers.npc_position(MoonBunnyPartyQuest.HENESYS_PARK, TORY), Vector2i.ZERO)
	assert_true(QuestChecks.is_permanent_event(MoonBunnyPartyQuest.QUEST))
	assert_false(QuestChecks.is_excluded(MoonBunnyPartyQuest.QUEST))
	for hidden: int in [500012, 500013, 500014, 500016]:
		assert_true(QuestChecks.is_excluded(hidden), "event quest %d stays hidden" % hidden)


func test_entry_needs_a_party_its_leader_three_members_and_the_level() -> void:
	var quests: PartyQuests = harness.server.party_quests
	var loner: ClientSession = harness.join("Loner", MoonBunnyPartyQuest.HENESYS_PARK, Helpers.make_stats("Loner", 30))
	assert_eq(quests.start_moon_bunny(loner), PartyQuests.StartResult.NO_PARTY)
	var two: Array[ClientSession] = _party(2)
	assert_eq(quests.start_moon_bunny(two[1]), PartyQuests.StartResult.NOT_LEADER)
	assert_eq(quests.start_moon_bunny(two[0]), PartyQuests.StartResult.MEMBER_COUNT)


func test_entry_refused_below_level_11() -> void:
	var members: Array[ClientSession] = _party(MoonBunnyPartyQuest.MEMBERS, MoonBunnyPartyQuest.MIN_LEVEL - 1)
	assert_eq(harness.server.party_quests.start_moon_bunny(members[0]), PartyQuests.StartResult.LEVEL)


func test_entry_refused_with_a_member_on_another_map() -> void:
	var members: Array[ClientSession] = _party(MoonBunnyPartyQuest.MEMBERS)
	harness.server.set_field(members[2], Helpers.HENESYS)
	Helpers.follow(harness, members[2], Harness.take(members[2]))
	assert_eq(harness.server.party_quests.start_moon_bunny(members[0]), PartyQuests.StartResult.MEMBER_COUNT)


func test_tory_takes_leftovers_and_sends_the_party_to_its_shortcut() -> void:
	var items: Dictionary[int, int] = { MoonBunnyPartyQuest.RICE_CAKE: 4, MoonBunnyPartyQuest.FIRST_SEED: 1 }
	var members: Array[ClientSession] = _party(MoonBunnyPartyQuest.MEMBERS, MoonBunnyPartyQuest.MIN_LEVEL, items)
	harness.send(members[0], Helpers.talk(MoonBunnyPartyQuest.HENESYS_PARK, TORY))
	assert_eq(int(Harness.first_op(harness.step(members[0]), Packet.NPC_DIALOG).get("type", -1)), NpcDialogs.ASK_MENU)
	harness.send(members[0], NpcPackets.npc_dialog_reply(NpcDialogs.ASK_MENU, 0))
	harness.tick()
	for member: ClientSession in members:
		assert_eq(member.pending_map_id, MoonBunnyPartyQuest.LOBBY_MAP)
		assert_eq(member.character.inventory.count_item(MoonBunnyPartyQuest.RICE_CAKE), 0)
		assert_eq(member.character.inventory.count_item(MoonBunnyPartyQuest.FIRST_SEED), 0)


func test_two_parties_run_at_once_in_their_own_copies() -> void:
	var first: Array[ClientSession] = _enter()
	var others: Array[ClientSession] = []
	for index: int in MoonBunnyPartyQuest.MEMBERS:
		var character_name: String = "Other%d" % index
		var stats: CharacterStats = Helpers.make_stats(character_name, MoonBunnyPartyQuest.MIN_LEVEL)
		others.append(harness.join(character_name, MoonBunnyPartyQuest.HENESYS_PARK, stats))
	harness.send(others[0], PartyPackets.party_request(PartyPackets.CREATE))
	harness.tick()
	for index: int in range(1, MoonBunnyPartyQuest.MEMBERS):
		harness.send(others[0], PartyPackets.party_request(PartyPackets.INVITE_PLAYER, { "name": "Other%d" % index }))
		harness.tick()
		harness.send(others[index], PartyPackets.party_reply(others[0].character.id, PartyPackets.INVITE_ACCEPTED))
		harness.tick()
	assert_eq(harness.server.party_quests.start_moon_bunny(others[0]), PartyQuests.StartResult.STARTED)
	assert_eq(first[0].field.map_id, MoonBunnyPartyQuest.LOBBY_MAP)
	assert_eq(others[0].pending_map_id, MoonBunnyPartyQuest.LOBBY_MAP + 1)


func test_tory_starts_the_stage_for_the_leader_with_its_clock() -> void:
	var members: Array[ClientSession] = _enter()
	var run: MoonBunnyPartyQuest = _run_of(members[0])
	assert_eq(run.phase, MoonBunnyPartyQuest.Phase.LOBBY)
	assert_false(run.start_stage(members[1]), "only the leader starts it")
	harness.send(members[0], Helpers.talk(MoonBunnyPartyQuest.LOBBY_MAP, TORY))
	assert_eq(int(Harness.first_op(harness.step(members[0]), Packet.NPC_DIALOG).get("type", -1)), NpcDialogs.YES_NO)
	harness.send(members[0], NpcPackets.npc_dialog_reply(NpcDialogs.YES_NO, NpcDialogs.YES))
	harness.tick()
	assert_eq(run.phase, MoonBunnyPartyQuest.Phase.STAGE)
	var entered: Array = _follow_all(members)
	for index: int in members.size():
		assert_eq(members[index].field.map_id, MoonBunnyPartyQuest.STAGE_MAP)
		@warning_ignore("integer_division")
		var seconds: int = (run.end_ms - harness.server.now_ms) / 1000
		var replies: Array[Dictionary] = entered[index]
		assert_eq(Harness.first_op(replies, Packet.CLOCK), ClockPackets.clock_timer(seconds))
	assert_between(
		run.end_ms - harness.server.now_ms,
		MoonBunnyPartyQuest.STAGE_MS - 1000,
		MoonBunnyPartyQuest.STAGE_MS,
	)


func test_the_stage_has_its_reactors_and_mobs() -> void:
	var members: Array[ClientSession] = _start_stage()
	var field: ServerField = members[0].field
	assert_eq(field.reactors.size(), 19)
	assert_eq(_reactors(field, MoonBunnyPartyQuest.MOON).size(), 1)
	assert_eq(field.mobs.size(), 8)
	for mob: ServerMob in field.mobs.values():
		assert_false(mob.data.is_friendly())


func test_a_nut_breaks_in_four_hits_drops_its_seed_and_comes_back() -> void:
	var members: Array[ClientSession] = _start_stage()
	var field: ServerField = members[0].field
	harness.tick(ReactorTemplate.ENTER_FADE_MS)
	for template_id: int in [NUT, LINKED_NUT]:
		var nut: Dictionary = _reactors(field, template_id)[0]
		var replies: Array[Dictionary] = []
		for hit: int in 4:
			harness.send(members[0], ReactorPackets.reactor_hit(nut["object_id"], 2, 0, 0))
			replies = harness.step(members[0])
		assert_false(nut["alive"], "four hits break nut %d" % template_id)
		assert_eq(Harness.with_op(replies, Packet.REACTOR_LEAVE).size(), 1)
		var dropped: Dictionary = Harness.first_op(replies, Packet.DROP_ENTER_FIELD)
		assert_eq(int(dropped["item_id"]), MoonBunnyPartyQuest.FIRST_SEED + template_id - NUT)
		assert_eq(int(dropped["source_id"]), int(nut["object_id"]))
		assert_eq(int(dropped["own_type"]), DropPackets.OWN_PARTY)
	var first: Dictionary = _reactors(field, NUT)[0]
	Harness.take(members[0])
	var later: Array[Dictionary] = harness.step(members[0], 10000)
	assert_true(first["alive"], "reactorTime 10: back after 10 s")
	assert_eq(int(first["state"]), 0)
	assert_gt(Harness.with_op(later, Packet.REACTOR_ENTER).size(), 0)


func test_a_seed_dropped_on_its_flower_plants_it_and_moves_the_moon() -> void:
	var members: Array[ClientSession] = _start_stage()
	var field: ServerField = members[0].field
	var flower: Dictionary = _reactors(field, MoonBunnyPartyQuest.FIRST_FLOWER)[0]
	var moon: Dictionary = field.find_reactor(MoonBunnyPartyQuest.MOON)
	var replies: Array[Dictionary] = _drop_at(members[0], MoonBunnyPartyQuest.FIRST_SEED, flower)
	assert_eq(int(flower["state"]), 1)
	assert_eq(int(moon["state"]), 1)
	assert_true(field.drops.is_empty(), "the seed is used up")
	var left: Dictionary = Harness.first_op(replies, Packet.DROP_LEAVE_FIELD)
	assert_eq(int(left["type"]), DropPackets.LEAVE_EXPIRE)
	var changes: Array[Dictionary] = Harness.with_op(replies, Packet.REACTOR_CHANGE)
	assert_eq(
		changes,
		[
			ReactorPackets.reactor_change(flower["object_id"], 1, flower["x"], flower["y"], 0, 0, 0, 0),
			ReactorPackets.reactor_change(moon["object_id"], 1, moon["x"], moon["y"], 0, 0, 0, 0),
		],
	)
	assert_eq(Harness.with_op(Harness.take(members[1]), Packet.REACTOR_CHANGE).size(), 2)


func test_a_wrong_seed_does_nothing() -> void:
	var members: Array[ClientSession] = _start_stage()
	var field: ServerField = members[0].field
	var flower: Dictionary = _reactors(field, MoonBunnyPartyQuest.FIRST_FLOWER)[0]
	var replies: Array[Dictionary] = _drop_at(members[0], MoonBunnyPartyQuest.FIRST_SEED + 1, flower)
	assert_eq(int(flower["state"]), 0)
	assert_eq(int(field.find_reactor(MoonBunnyPartyQuest.MOON)["state"]), 0)
	assert_eq(field.drops.size(), 1, "the seed stays on the ground")
	assert_eq(Harness.with_op(replies, Packet.REACTOR_CHANGE).size(), 0)
	# The right seed away from its flower does nothing either.
	var far: Dictionary = flower.duplicate()
	far["x"] = int(flower["x"]) + 100
	_drop_at(members[0], MoonBunnyPartyQuest.FIRST_SEED, far)
	assert_eq(int(flower["state"]), 0)


func test_six_flowers_fill_the_moon_and_the_moon_bunny_appears() -> void:
	var members: Array[ClientSession] = _start_stage()
	var field: ServerField = members[0].field
	var run: MoonBunnyPartyQuest = _run_of(members[0])
	var moon: Dictionary = field.find_reactor(MoonBunnyPartyQuest.MOON)
	for index: int in MoonBunnyPartyQuest.SEED_COUNT - 1:
		_drop_at(
			members[0],
			MoonBunnyPartyQuest.FIRST_SEED + index,
			_reactors(field, MoonBunnyPartyQuest.FIRST_FLOWER + index)[0],
		)
	assert_eq(int(moon["state"]), MoonBunnyPartyQuest.SEED_COUNT - 1)
	assert_eq(run.bunny_id, 0)
	var last: int = MoonBunnyPartyQuest.SEED_COUNT - 1
	var replies: Array[Dictionary] = _drop_at(
		members[0],
		MoonBunnyPartyQuest.FIRST_SEED + last,
		_reactors(field, MoonBunnyPartyQuest.FIRST_FLOWER + last)[0],
	)
	assert_eq(int(moon["state"]), MoonBunnyPartyQuest.MOON_FULL_STATE)
	var bunny: ServerMob = field.mobs.get(run.bunny_id)
	assert_not_null(bunny)
	assert_true(bunny.data.is_friendly())
	assert_eq(bunny.max_hp, 5000)
	assert_eq(bunny.x, int(moon["x"]), "below the moon")
	assert_gt(bunny.y, int(moon["y"]))
	assert_not_null(bunny.controller, "it needs a controller like any mob")
	var entered: Array[Dictionary] = Harness.with_op(replies, Packet.MOB_ENTER_FIELD)
	assert_eq(int(entered[-1]["template_id"]), MoonBunnyPartyQuest.MOON_BUNNY)
	# A player's attack never lands on it.
	harness.send(members[0], Helpers.melee([Helpers.target(bunny.id, [9999])]))
	harness.tick()
	assert_eq(bunny.hp, bunny.max_hp)


func test_the_bunny_makes_a_rice_cake_every_ten_seconds() -> void:
	var members: Array[ClientSession] = _start_stage()
	var run: MoonBunnyPartyQuest = _run_of(members[0])
	_plant_all(members[0])
	var bunny: ServerMob = members[0].field.mobs[run.bunny_id]
	for member: ClientSession in members:
		Harness.take(member)
	assert_eq(Harness.with_op(harness.step(members[0], 9000), Packet.DROP_ENTER_FIELD).size(), 0)
	for number: int in [1, 2]:
		var replies: Array[Dictionary] = harness.step(members[1], 10000 if number > 1 else 1000)
		var cake: Dictionary = Harness.first_op(replies, Packet.DROP_ENTER_FIELD)
		assert_eq(int(cake["item_id"]), MoonBunnyPartyQuest.RICE_CAKE)
		assert_eq(int(cake["enter_type"]), DropPackets.ENTER_NEW)
		assert_eq(int(cake["source_id"]), bunny.id)
		assert_eq(int(cake["own_type"]), DropPackets.OWN_FREE)
		assert_eq(Vector2i(int(cake["from_x"]), int(cake["from_y"])), Vector2i(bunny.x, bunny.y))
		assert_eq(_notices(replies), [MoonBunnyPartyQuest.CAKE_NOTICE % number])
	assert_eq(run.cakes_made, 2)
	# Anyone picks a cake up.
	var drop: ServerDrop = members[2].field.drops.values()[0]
	harness.send(members[2], DropPackets.drop_pickup(drop.id, drop.x, drop.y))
	harness.tick()
	assert_eq(members[2].character.inventory.count_item(MoonBunnyPartyQuest.RICE_CAKE), 1)


func test_stage_mobs_come_back_two_seconds_after_a_kill() -> void:
	var members: Array[ClientSession] = _start_stage()
	var field: ServerField = members[0].field
	Helpers.kill(harness, members[0], Helpers.first_mob(members[0]))
	assert_eq(field.mobs.size(), 7)
	harness.tick(1900)
	assert_eq(field.mobs.size(), 7)
	harness.tick(200)
	assert_eq(field.mobs.size(), 8, "mobTime 2")


func test_a_mob_hurts_the_bunny_through_its_controllers_request() -> void:
	var members: Array[ClientSession] = _start_stage()
	var run: MoonBunnyPartyQuest = _run_of(members[0])
	_plant_all(members[0])
	var bunny: ServerMob = members[0].field.mobs[run.bunny_id]
	var controller: ClientSession = bunny.controller
	var other: ClientSession = members[1] if controller != members[1] else members[2]
	for member: ClientSession in members:
		Harness.take(member)
	assert_eq(Harness.with_op(_mob_hits_bunny(other, run), Packet.MOB_DAMAGED).size(), 0)
	assert_eq(bunny.hp, bunny.max_hp, "only its controller reports")
	var replies: Array[Dictionary] = _mob_hits_bunny(controller, run)
	var damaged: Dictionary = Harness.first_op(replies, Packet.MOB_DAMAGED)
	var dealt: int = bunny.max_hp - bunny.hp
	assert_between(dealt, 0, 126)
	assert_eq(
		damaged,
		MobPackets.friendly_mob_damaged(bunny.id, MobPackets.DAMAGE_SHOWN, dealt, bunny.hp, bunny.max_hp),
	)
	assert_eq(Harness.with_op(Harness.take(other), Packet.MOB_DAMAGED), [damaged], "the whole map sees it")
	var hp: int = bunny.hp
	assert_eq(Harness.with_op(_mob_hits_bunny(controller, run), Packet.MOB_DAMAGED).size(), 0)
	assert_eq(bunny.hp, hp, "one hit per 1500 ms")
	harness.tick(ServerField.MOB_HIT_INTERVAL_MS)
	assert_eq(Harness.with_op(_mob_hits_bunny(controller, run), Packet.MOB_DAMAGED).size(), 1)


func test_the_sick_notice_comes_once_below_half_hp() -> void:
	var members: Array[ClientSession] = _start_stage()
	var run: MoonBunnyPartyQuest = _run_of(members[0])
	_plant_all(members[0])
	var bunny: ServerMob = members[0].field.mobs[run.bunny_id]
	@warning_ignore("integer_division")
	bunny.hp = bunny.max_hp / 2 - 200
	Harness.take(bunny.controller)
	var sick: int = 0
	for hit: int in 4:
		harness.tick(ServerField.MOB_HIT_INTERVAL_MS)
		sick += _notices(_mob_hits_bunny(bunny.controller, run)).count(MoonBunnyPartyQuest.SICK_NOTICE)
	assert_eq(sick, 1)


func test_a_late_joiner_gets_the_bunnys_hp_silently() -> void:
	var members: Array[ClientSession] = _start_stage()
	var run: MoonBunnyPartyQuest = _run_of(members[0])
	_plant_all(members[0])
	var bunny: ServerMob = members[0].field.mobs[run.bunny_id]
	bunny.hp = 1234
	var late: ClientSession = Helpers.connect_to(harness, "Late")
	var replies: Array[Dictionary] = Helpers.enter(harness, late, members[0].field.map_id)
	assert_true(MobPackets.friendly_mob_damaged(bunny.id, MobPackets.DAMAGE_SILENT, 0, 1234, bunny.max_hp) in replies)


func test_the_bunnys_death_fails_the_run() -> void:
	var members: Array[ClientSession] = _start_stage()
	var run: MoonBunnyPartyQuest = _run_of(members[0])
	_plant_all(members[0])
	var field: ServerField = members[0].field
	var bunny: ServerMob = field.mobs[run.bunny_id]
	var controller: ClientSession = bunny.controller
	Helpers.give(members[1], MoonBunnyPartyQuest.RICE_CAKE, 3)
	Helpers.give(members[1], MoonBunnyPartyQuest.FIRST_SEED + 2)
	bunny.hp = 1
	for member: ClientSession in members:
		Harness.take(member)
	var replies: Array[Dictionary] = []
	for attempt: int in 20:
		if not field.mobs.has(bunny.id):
			break
		harness.tick(ServerField.MOB_HIT_INTERVAL_MS)
		replies = _mob_hits_bunny(controller, run)
	assert_false(field.mobs.has(bunny.id), "the bunny died")
	assert_eq(run.phase, MoonBunnyPartyQuest.Phase.FAILED)
	assert_true(MobPackets.mob_leave_field(bunny.id, MobPackets.DEAD_KILLED) in replies)
	assert_true(
		FieldEffectPackets.field_effect(FieldEffectPackets.SCREEN, { "path": MoonBunnyPartyQuest.WRONG_SCREEN })
		in replies
	)
	var sound: Dictionary = FieldEffectPackets.field_effect(
		FieldEffectPackets.SOUND,
		{ "name": MoonBunnyPartyQuest.WRONG_SOUND, "volume": MoonBunnyPartyQuest.SOUND_VOLUME, "delay": 0 },
	)
	assert_true(sound in replies)
	assert_eq(Harness.with_op(replies, Packet.SET_FIELD).size(), 0, "the effect plays first")
	harness.tick(MoonBunnyPartyQuest.FAIL_WARP_MS)
	assert_true(run.ended)
	for member: ClientSession in members:
		var out: Array[Dictionary] = Harness.take(member)
		assert_eq(member.pending_map_id, MoonBunnyPartyQuest.EXILE_MAP)
		assert_true(MoonBunnyPartyQuest.EXILE_NOTICE in _notices(out))
		assert_eq(member.character.inventory.count_item(MoonBunnyPartyQuest.RICE_CAKE), 0)
		assert_eq(member.character.inventory.count_item(MoonBunnyPartyQuest.FIRST_SEED + 2), 0)
	assert_null(harness.server.party_quests.find_run(MoonBunnyPartyQuest.STAGE_MAP))


func test_the_clock_fails_the_run() -> void:
	var members: Array[ClientSession] = _start_stage()
	var run: MoonBunnyPartyQuest = _run_of(members[0])
	harness.tick(MoonBunnyPartyQuest.STAGE_MS - 1000)
	assert_eq(run.phase, MoonBunnyPartyQuest.Phase.STAGE)
	harness.tick(1000)
	assert_eq(run.phase, MoonBunnyPartyQuest.Phase.FAILED)
	var replies: Array[Dictionary] = Harness.take(members[2])
	assert_true(
		FieldEffectPackets.field_effect(FieldEffectPackets.SCREEN, { "path": MoonBunnyPartyQuest.WRONG_SCREEN })
		in replies
	)
	harness.tick(MoonBunnyPartyQuest.FAIL_WARP_MS)
	for member: ClientSession in members:
		assert_eq(member.pending_map_id, MoonBunnyPartyQuest.EXILE_MAP)
	# Timmy sends a character on from Back to Town to Henesys Park.
	Helpers.follow(harness, members[0], Harness.take(members[0]))
	assert_eq(members[0].field.map_id, MoonBunnyPartyQuest.EXILE_MAP)
	harness.send(members[0], Helpers.talk(MoonBunnyPartyQuest.EXILE_MAP, TIMMY))
	harness.tick()
	harness.send(members[0], NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.NEXT))
	harness.tick()
	assert_eq(members[0].pending_map_id, MoonBunnyPartyQuest.HENESYS_PARK)


func test_growlie_needs_the_leader_and_ten_rice_cakes() -> void:
	var members: Array[ClientSession] = _start_stage()
	var run: MoonBunnyPartyQuest = _run_of(members[0])
	Helpers.give(members[1], MoonBunnyPartyQuest.RICE_CAKE, MoonBunnyPartyQuest.CAKES_NEEDED)
	assert_eq(run.hand_in_cakes(members[1]), MoonBunnyPartyQuest.HandInResult.NOT_LEADER)
	Helpers.give(members[0], MoonBunnyPartyQuest.RICE_CAKE, MoonBunnyPartyQuest.CAKES_NEEDED - 1)
	assert_eq(run.hand_in_cakes(members[0]), MoonBunnyPartyQuest.HandInResult.TOO_FEW)
	assert_eq(run.phase, MoonBunnyPartyQuest.Phase.STAGE)
	assert_eq(
		members[0].character.inventory.count_item(MoonBunnyPartyQuest.RICE_CAKE),
		MoonBunnyPartyQuest.CAKES_NEEDED - 1,
	)


func test_the_clear_rewards_the_members_and_leads_to_pig_town() -> void:
	var members: Array[ClientSession] = _start_stage()
	var run: MoonBunnyPartyQuest = _run_of(members[0])
	Helpers.give(members[0], MoonBunnyPartyQuest.RICE_CAKE, MoonBunnyPartyQuest.CAKES_NEEDED + 2)
	for member: ClientSession in members:
		Harness.take(member)
	harness.send(members[0], Helpers.talk(MoonBunnyPartyQuest.STAGE_MAP, GROWLIE))
	assert_eq(int(Harness.first_op(harness.step(members[0]), Packet.NPC_DIALOG).get("type", -1)), NpcDialogs.ASK_MENU)
	harness.send(members[0], NpcPackets.npc_dialog_reply(NpcDialogs.ASK_MENU, 0))
	harness.tick()
	assert_eq(run.phase, MoonBunnyPartyQuest.Phase.CLEARED)
	assert_eq(members[0].character.inventory.count_item(MoonBunnyPartyQuest.RICE_CAKE), 2)
	var clear_screen: Dictionary = FieldEffectPackets.field_effect(
		FieldEffectPackets.SCREEN,
		{ "path": MoonBunnyPartyQuest.CLEAR_SCREEN },
	)
	var clear_sound: Dictionary = FieldEffectPackets.field_effect(
		FieldEffectPackets.SOUND,
		{ "name": MoonBunnyPartyQuest.CLEAR_SOUND, "volume": MoonBunnyPartyQuest.SOUND_VOLUME, "delay": 0 },
	)
	for member: ClientSession in members:
		var replies: Array[Dictionary] = Harness.take(member)
		assert_true(clear_screen in replies)
		assert_true(clear_sound in replies)
		assert_true(ClockPackets.clock_destroy() in replies)
		assert_eq(
			member.character.inventory.count_item(MoonBunnyPartyQuest.PRIMROSE_SEED),
			MoonBunnyPartyQuest.CLEAR_SEEDS,
		)
		assert_true(MoonBunnyPartyQuest.has_cleared(member.character.quests))
		assert_eq(Harness.with_op(replies, Packet.QUEST_EX).size(), 1)
	# The bunny's death or the clock no longer fails a cleared stage.
	run.fail()
	assert_eq(run.phase, MoonBunnyPartyQuest.Phase.CLEARED)
	ServerNpcs.stop(members[0])
	harness.tick(MoonBunnyPartyQuest.CLEAR_WARP_MS)
	assert_eq(run.phase, MoonBunnyPartyQuest.Phase.BONUS)
	var entered: Array = _follow_all(members)
	for index: int in members.size():
		assert_eq(members[index].field.map_id, MoonBunnyPartyQuest.BONUS_MAP)
		var replies: Array[Dictionary] = entered[index]
		@warning_ignore("integer_division")
		var seconds: int = (run.end_ms - harness.server.now_ms) / 1000
		assert_eq(Harness.first_op(replies, Packet.CLOCK), ClockPackets.clock_timer(seconds))
	assert_between(
		run.end_ms - harness.server.now_ms,
		MoonBunnyPartyQuest.BONUS_MS - 1000,
		MoonBunnyPartyQuest.BONUS_MS,
	)
	# Timmy lets one leave early; the clock sends the rest to the shared Shortcut, without their cakes.
	harness.send(members[1], Helpers.talk(MoonBunnyPartyQuest.BONUS_MAP, TIMMY))
	harness.tick()
	harness.send(members[1], NpcPackets.npc_dialog_reply(NpcDialogs.YES_NO, NpcDialogs.YES))
	harness.tick()
	assert_eq(members[1].pending_map_id, MoonBunnyPartyQuest.EXCHANGE_MAP)
	harness.tick(MoonBunnyPartyQuest.BONUS_MS)
	assert_true(run.ended)
	assert_eq(members[0].pending_map_id, MoonBunnyPartyQuest.EXCHANGE_MAP)
	assert_eq(members[2].pending_map_id, MoonBunnyPartyQuest.EXCHANGE_MAP)
	assert_eq(members[0].character.inventory.count_item(MoonBunnyPartyQuest.RICE_CAKE), 0)
	assert_eq(
		members[0].character.inventory.count_item(MoonBunnyPartyQuest.PRIMROSE_SEED),
		MoonBunnyPartyQuest.CLEAR_SEEDS,
	)


func test_quest_500015_completes_only_after_a_clear() -> void:
	var stats: CharacterStats = Helpers.make_stats("Quester", MoonBunnyPartyQuest.MIN_LEVEL)
	var session: ClientSession = harness.join("Quester", MoonBunnyPartyQuest.HENESYS_PARK, stats)
	var at: Vector2i = Helpers.npc_position(MoonBunnyPartyQuest.HENESYS_PARK, TORY)
	harness.send(session, QuestPackets.quest_action(QuestPackets.START, MoonBunnyPartyQuest.QUEST, TORY, at.x, at.y))
	harness.tick()
	assert_eq(session.character.quests.get_state(MoonBunnyPartyQuest.QUEST), QuestRecords.State.NOT_STARTED)
	harness.send(
		session,
		QuestPackets.quest_action(QuestPackets.START_SCRIPT, MoonBunnyPartyQuest.QUEST, TORY, at.x, at.y),
	)
	assert_eq(int(Harness.first_op(harness.step(session), Packet.NPC_DIALOG).get("type", -1)), NpcDialogs.SAY)
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.NEXT))
	assert_eq(int(Harness.first_op(harness.step(session), Packet.NPC_DIALOG).get("type", -1)), NpcDialogs.ACCEPT)
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.ACCEPT, NpcDialogs.YES))
	harness.tick()
	assert_eq(session.character.quests.get_state(MoonBunnyPartyQuest.QUEST), QuestRecords.State.STARTED)
	Harness.take(session)
	var complete: Dictionary = QuestPackets.quest_action(
		QuestPackets.COMPLETE,
		MoonBunnyPartyQuest.QUEST,
		TORY,
		at.x,
		at.y,
	)
	harness.send(session, complete)
	var refused: Array[Dictionary] = harness.step(session)
	assert_eq(refused, [QuestPackets.quest_result(QuestPackets.UNKNOWN_ERROR)])
	assert_eq(session.character.quests.get_state(MoonBunnyPartyQuest.QUEST), QuestRecords.State.STARTED)
	MoonBunnyPartyQuest.mark_cleared(session)
	Harness.take(session)
	harness.send(session, complete)
	harness.tick()
	assert_eq(session.character.quests.get_state(MoonBunnyPartyQuest.QUEST), QuestRecords.State.COMPLETED)
	assert_eq(session.character.inventory.count_item(MoonBunnyPartyQuest.QUEST_REWARD), 1)


func test_quest_500015_needs_level_11() -> void:
	var stats: CharacterStats = Helpers.make_stats("Low", MoonBunnyPartyQuest.MIN_LEVEL - 1)
	var session: ClientSession = harness.join("Low", MoonBunnyPartyQuest.HENESYS_PARK, stats)
	var at: Vector2i = Helpers.npc_position(MoonBunnyPartyQuest.HENESYS_PARK, TORY)
	harness.send(
		session,
		QuestPackets.quest_action(QuestPackets.START_SCRIPT, MoonBunnyPartyQuest.QUEST, TORY, at.x, at.y),
	)
	assert_eq(Harness.with_op(harness.step(session), Packet.NPC_DIALOG).size(), 0)


## Asks Tory on the shared Shortcut for exchange [param choice]; returns her last dialog.
func _trade(session: ClientSession, choice: int) -> Dictionary:
	harness.send(session, Helpers.talk(MoonBunnyPartyQuest.EXCHANGE_MAP, TORY))
	harness.tick()
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.ASK_MENU, 1))
	harness.tick()
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.ASK_MENU, choice))
	var replies: Array[Dictionary] = harness.step(session)
	var last: Dictionary = Harness.with_op(replies, Packet.NPC_DIALOG)[-1]
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.SAY, NpcDialogs.NEXT))
	harness.tick()
	Harness.take(session)
	return last


func test_torys_exchange_prices() -> void:
	assert_eq(
		MoonBunnyPartyQuest.EXCHANGES,
		[[3000053, 1, 30], [1003001, 1, 10], [2020024, 5, 1], [2020025, 3, 2], [2020026, 3, 2]],
	)
	var total: int = 0
	for offer: Array in MoonBunnyPartyQuest.EXCHANGES:
		total += int(offer[2])
	var items: Dictionary[int, int] = { MoonBunnyPartyQuest.PRIMROSE_SEED: total }
	var session: ClientSession = harness.join("Trader", MoonBunnyPartyQuest.EXCHANGE_MAP, null, [], items)
	var left: int = total
	for index: int in MoonBunnyPartyQuest.EXCHANGES.size():
		var offer: Array = MoonBunnyPartyQuest.EXCHANGES[index]
		_trade(session, index)
		left -= int(offer[2])
		assert_eq(session.character.inventory.count_item(MoonBunnyPartyQuest.PRIMROSE_SEED), left)
		assert_eq(
			Inventory.count_in(session.character.inventory.tabs, int(offer[0])),
			int(offer[1]),
			"item %d" % int(offer[0]),
		)
	# Without the seeds nothing is given.
	_trade(session, 2)
	assert_eq(session.character.inventory.count_item(2020024), 5)


func test_tory_sends_a_character_back_to_henesys_park_without_quest_items() -> void:
	var items: Dictionary[int, int] = { MoonBunnyPartyQuest.RICE_CAKE: 2, MoonBunnyPartyQuest.PRIMROSE_SEED: 3 }
	var session: ClientSession = harness.join("Leaver", MoonBunnyPartyQuest.EXCHANGE_MAP, null, [], items)
	harness.send(session, Helpers.talk(MoonBunnyPartyQuest.EXCHANGE_MAP, TORY))
	harness.tick()
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.ASK_MENU, 2))
	harness.tick()
	assert_eq(session.pending_map_id, MoonBunnyPartyQuest.HENESYS_PARK)
	assert_eq(session.character.inventory.count_item(MoonBunnyPartyQuest.RICE_CAKE), 0)
	assert_eq(session.character.inventory.count_item(MoonBunnyPartyQuest.PRIMROSE_SEED), 3)


func test_leaving_through_timmy_drops_out_and_takes_the_quest_items() -> void:
	var members: Array[ClientSession] = _enter()
	var run: MoonBunnyPartyQuest = _run_of(members[0])
	Helpers.give(members[2], MoonBunnyPartyQuest.FIRST_SEED)
	harness.send(members[2], Helpers.talk(MoonBunnyPartyQuest.LOBBY_MAP, TIMMY))
	harness.tick()
	harness.send(members[2], NpcPackets.npc_dialog_reply(NpcDialogs.YES_NO, NpcDialogs.YES))
	harness.tick()
	assert_eq(members[2].pending_map_id, MoonBunnyPartyQuest.EXILE_MAP)
	assert_eq(members[2].character.inventory.count_item(MoonBunnyPartyQuest.FIRST_SEED), 0)
	harness.tick()
	assert_eq(run.members.size(), 2)
	assert_false(run.ended)
	for index: int in 2:
		harness.server.disconnect_client(members[index])
	harness.tick()
	assert_true(run.ended, "nobody is left")


## Pig Town's pt00-pt02 name the template map (80003200): in every copy they are the client's in-map
## teleports, never a transfer to the template.
func test_pig_towns_portals_stay_in_the_copy() -> void:
	var copy: int = MoonBunnyPartyQuest.BONUS_MAP + 1
	var session: ClientSession = harness.join("Piggy", copy)
	harness.send(session, Helpers.through_portal(copy, "pt00"))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(Harness.with_op(replies, Packet.SET_FIELD).size(), 0)
	assert_eq(session.field.map_id, copy)


## Primrose Hill has "genReturnMap": a dead character revives on its own run's hill (return map +
## the instance number), not on the template map.
func test_a_dead_member_revives_on_its_own_copy_of_the_hill() -> void:
	var copy: int = MoonBunnyPartyQuest.STAGE_MAP + 3
	var session: ClientSession = harness.join("Fallen", copy)
	session.character.stats.hp = 0
	harness.send(session, TransferPackets.revive_in_town())
	harness.tick()
	assert_eq(session.pending_map_id, copy)
