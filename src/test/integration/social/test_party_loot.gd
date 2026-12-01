## Party Pick-Up Rights on the drops (server_field.gd, core/drop_rights.gd; drops.md 20a-20g, social.md "Party" 8):
## the loot mode stamped on each party drop, Contribution's pick-up priority and its end, who may pick up under each
## mode (a member, the leader, a character outside the party, a pet), boss drops, and the meso split of "All".
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
const Helpers = preload("res://test/integration/field/field_helpers.gd")
## Pig: 128 HP.
const PIG: int = 8
## Boss mobs (their "boss" info is 1); the test uses the first whose drop table has mesos.
const BOSSES: Array[int] = [700000, 700001, 700002, 700003, 700004, 700005, 700006, 700007, 700008, 800003]

var harness: Harness
var leader: ClientSession
var member: ClientSession
var loner: ClientSession


func before_each() -> void:
	seed(5)
	harness = Harness.new()
	var joined: Array[ClientSession] = Social.join_all(harness, ["Leader", "Member", "Loner"])
	leader = joined[0]
	member = joined[1]
	loner = joined[2]


func everyone() -> Array[ClientSession]:
	return [leader, member, loner]


func party() -> ServerParty:
	return harness.world.parties.get_party(leader.character.id)


## Leader and Member form a party with Pick-Up Rights on [param loot_mode]; replies drained.
func make_party(loot_mode: int = Parties.LOOT_CONTRIBUTION) -> void:
	harness.send(leader, PartyPackets.party_request(PartyPackets.INVITE_PLAYER, { "name": "Member" }))
	harness.tick()
	harness.send(member, PartyPackets.party_reply(leader.character.id, PartyPackets.INVITE_ACCEPTED))
	harness.tick()
	party().loot_mode = loot_mode
	Social.drain(harness, everyone())


## A mob [param mob_id] where the characters stand: [param first] deals [param first_damage], then [param killer]
## deals the rest, and every row of its table drops for the killer. Returns the meso drop, landed.
func kill_for_mesos(
	killer: ClientSession,
	first: ClientSession = null,
	first_damage: int = 0,
	mob_id: int = PIG,
) -> ServerDrop:
	var mob: ServerMob = killer.field.spawn_mob(mob_id, 0, 0, null, true, -1)
	killer.character.dev.drop_all = true
	if first != null:
		harness.send(first, Helpers.melee([{ "id": mob.id, "damage": [first_damage], "delays": [0] }]))
		harness.tick()
	harness.send(killer, Helpers.melee([{ "id": mob.id, "damage": [mob.hp], "delays": [0] }]))
	harness.tick()
	var found: ServerDrop = null
	for drop: ServerDrop in killer.field.drops.values():
		if drop.meso > 0:
			found = drop
	assert_not_null(found, "the mob dropped mesos")
	# The drops land.
	harness.tick(2000)
	return found


## Sends [param session] to [param map_id].
func move(session: ClientSession, map_id: int) -> void:
	harness.server.set_field(session, map_id)
	harness.send(session, TransferPackets.enter_field(map_id))
	harness.tick()


## The "priority over" messages [param session] got for [param drop].
func priority_over_of(session: ClientSession, drop: ServerDrop) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for message: Dictionary in Harness.with_op(Harness.take(session), Packet.DROP_PRIORITY_OVER):
		if int(message["id"]) == drop.id:
			found.append(message)
	return found


## [param session] asks for [param drop]; whether it got it.
func takes(session: ClientSession, drop: ServerDrop) -> bool:
	harness.send(session, DropPackets.drop_pickup(drop.id, drop.x, drop.y))
	harness.tick()
	return not session.field.drops.has(drop.id)


func test_a_drop_without_a_party_has_no_priority() -> void:
	var drop: ServerDrop = kill_for_mesos(loner)
	assert_eq(drop.own_type, DropPackets.OWN_OWNER)
	assert_eq(drop.rights.to_message(0), DropRights.new().to_message(0), "plain rights")
	assert_false(takes(leader, drop))
	assert_true(takes(loner, drop))


func test_each_party_drop_carries_the_mode_it_fell_under() -> void:
	make_party()
	for loot_mode: int in [Parties.LOOT_CONTRIBUTION, Parties.LOOT_ALL, Parties.LOOT_LEADER]:
		party().loot_mode = loot_mode
		Social.drain(harness, everyone())
		var mob: ServerMob = leader.field.spawn_mob(PIG, 0, 0, null, true, -1)
		leader.character.dev.drop_all = true
		harness.send(leader, Helpers.melee([{ "id": mob.id, "damage": [mob.hp], "delays": [0] }]))
		harness.tick()
		var entered: Array[Dictionary] = Harness.with_op(Harness.take(loner), Packet.DROP_ENTER_FIELD)
		assert_gt(entered.size(), 0)
		for message: Dictionary in entered:
			assert_eq(int(message["own_type"]), DropPackets.OWN_PARTY)
			assert_eq(int(message["owner_id"]), party().id)
			assert_eq(int(message["loot_mode"]), loot_mode)
			var contribution: bool = loot_mode == Parties.LOOT_CONTRIBUTION
			assert_eq(int(message["priority_owner_id"]), leader.character.id if contribution else 0)
			assert_eq(int(message["priority_ms"]), ServerField.LOOT_PRIORITY_MS if contribution else 0)
			assert_eq(
				message["leader_ids"],
				[leader.character.id] if loot_mode == Parties.LOOT_LEADER else [],
				"the leader rule's list",
			)
			assert_false(bool(message["has_members"]))
		for drop: ServerDrop in leader.field.drops.values():
			assert_eq(drop.split_mesos, loot_mode == Parties.LOOT_ALL)
		leader.field.drops.clear()


func test_contribution_gives_the_top_damage_dealer_the_priority() -> void:
	make_party()
	# Member deals 100 of the Pig's 128 HP; Leader lands the kill.
	var drop: ServerDrop = kill_for_mesos(leader, member, 100)
	assert_eq(drop.rights.loot_mode, Parties.LOOT_CONTRIBUTION)
	assert_eq(drop.rights.priority_owner_id, member.character.id)
	assert_false(drop.rights.priority_over)
	assert_false(takes(leader, drop), "the killer waits")
	assert_false(takes(loner, drop))
	Social.drain(harness, everyone())
	var before: int = member.character.stats.meso
	assert_true(takes(member, drop), "the priority owner loots at once")
	assert_eq(member.character.stats.meso - before, drop.meso, "Contribution doesn't split")
	assert_eq(Harness.with_op(Harness.take(leader), Packet.MESSAGE), [] as Array[Dictionary])


func test_the_killer_keeps_the_priority_on_a_damage_tie_and_against_outsiders() -> void:
	make_party()
	# Loner (no party member) dealt the most; the party's killer still gets its party's priority.
	var drop: ServerDrop = kill_for_mesos(leader, loner, 100)
	assert_eq(drop.rights.priority_owner_id, leader.character.id)
	leader.field.drops.clear()
	drop = kill_for_mesos(leader, member, 64)
	assert_eq(drop.rights.priority_owner_id, leader.character.id, "64 against 64: the killer")


func test_the_priority_ends_after_a_minute_and_the_field_is_told() -> void:
	make_party()
	var drop: ServerDrop = kill_for_mesos(member)
	Social.drain(harness, everyone())
	# 2 s passed while the drop landed.
	harness.tick(ServerField.LOOT_PRIORITY_MS - 2100)
	assert_false(drop.rights.priority_over)
	assert_false(takes(leader, drop))
	assert_eq(priority_over_of(loner, drop), [] as Array[Dictionary])
	harness.tick(100)
	assert_true(drop.rights.priority_over)
	for session: ClientSession in everyone():
		assert_eq(priority_over_of(session, drop), [DropPackets.drop_priority_over(drop.id)] as Array[Dictionary])
	assert_false(takes(loner, drop), "still the party's")
	assert_true(takes(leader, drop), "any member now")


func test_a_newcomer_hears_the_priority_time_left() -> void:
	make_party()
	var drop: ServerDrop = kill_for_mesos(member)
	harness.tick(8000)
	var late: ClientSession = Helpers.connect_to(harness, "Late")
	var shown: Dictionary = { }
	for message: Dictionary in Harness.with_op(Helpers.enter(harness, late, Harness.HENESYS), Packet.DROP_ENTER_FIELD):
		if int(message["id"]) == drop.id:
			shown = message
	assert_eq(int(shown.get("enter_type", 0)), DropPackets.ENTER_EXISTING)
	assert_eq(int(shown["priority_owner_id"]), member.character.id)
	assert_almost_eq(int(shown["priority_ms"]), ServerField.LOOT_PRIORITY_MS - 10000, 100)


func test_the_priority_ends_early_when_its_owner_leaves_the_map() -> void:
	make_party()
	var drop: ServerDrop = kill_for_mesos(member)
	Social.drain(harness, everyone())
	move(member, Helpers.HENESYS_MARKET)
	assert_true(drop.rights.priority_over)
	assert_eq(priority_over_of(leader, drop), [DropPackets.drop_priority_over(drop.id)] as Array[Dictionary])
	assert_true(takes(leader, drop))


func test_the_priority_ends_early_when_its_owner_leaves_the_party() -> void:
	make_party()
	var drop: ServerDrop = kill_for_mesos(member)
	Social.drain(harness, everyone())
	harness.send(member, PartyPackets.party_request(PartyPackets.LEAVE))
	harness.tick()
	assert_eq(priority_over_of(leader, drop), [DropPackets.drop_priority_over(drop.id)] as Array[Dictionary])
	assert_false(takes(member, drop), "no longer in the drop's party")
	assert_true(takes(leader, drop))


func test_a_pet_follows_its_owners_rights() -> void:
	make_party()
	var drop: ServerDrop = kill_for_mesos(member)
	Social.drain(harness, everyone())
	leader.field.pick_up_for(leader, drop, true)
	loner.field.pick_up_for(loner, drop, true)
	assert_true(leader.field.drops.has(drop.id), "neither the waiting member's pet nor an outsider's")
	assert_eq(Harness.take(leader), [] as Array[Dictionary], "silently")
	member.field.pick_up_for(member, drop, true)
	assert_false(member.field.drops.has(drop.id), "the priority owner's pet takes it")
	assert_true(
		DropPackets.drop_leave_field(drop.id, DropPackets.LEAVE_PET, member.character.id) in Harness.take(loner)
	)


func test_boss_drops_follow_all_under_contribution() -> void:
	var boss_id: int = 0
	for mob_id: int in BOSSES:
		var table: MobDropsData = harness.server.drop_table.get_drops(mob_id)
		if boss_id == 0 and Assets.mob(mob_id) != null and table != null and table.meso_max > 0:
			boss_id = mob_id
	assert_true(Assets.mob(boss_id).is_boss())
	make_party()
	var drop: ServerDrop = kill_for_mesos(member, null, 0, boss_id)
	assert_eq(drop.rights.loot_mode, Parties.LOOT_CONTRIBUTION)
	assert_eq(drop.rights.priority_owner_id, 0)
	assert_true(drop.rights.priority_over, "no priority window")
	assert_eq(drop.rights.to_message(0)["priority_ms"], 0)
	assert_false(takes(loner, drop))
	var before: Array[int] = [leader.character.stats.meso, member.character.stats.meso]
	assert_true(takes(leader, drop), "any member, right away")
	@warning_ignore("integer_division")
	var share: int = drop.meso / 2
	assert_eq(member.character.stats.meso - before[1], share, "split as All")
	assert_eq(leader.character.stats.meso - before[0], drop.meso - share)


func test_all_lets_any_member_loot_and_splits_the_mesos_on_the_map() -> void:
	make_party(Parties.LOOT_ALL)
	var drop: ServerDrop = kill_for_mesos(leader)
	assert_eq(drop.rights.loot_mode, Parties.LOOT_ALL)
	assert_true(drop.rights.priority_over)
	assert_false(takes(loner, drop), "not a character outside the party")
	Social.drain(harness, everyone())
	var before: Array[int] = [leader.character.stats.meso, member.character.stats.meso]
	assert_true(takes(member, drop))
	@warning_ignore("integer_division")
	var share: int = drop.meso / 2
	# The picker keeps the odd meso.
	assert_eq(member.character.stats.meso - before[1], drop.meso - share)
	assert_eq(leader.character.stats.meso - before[0], share)
	assert_eq(
		Harness.with_op(Harness.take(leader), Packet.MESSAGE),
		[MessagePackets.pickup_result(MessagePackets.PICKUP_MESOS, 0, share)] as Array[Dictionary],
		"the share arrives as the member's own meso gain",
	)
	assert_eq(
		Harness.with_op(Harness.take(member), Packet.MESSAGE),
		[MessagePackets.pickup_result(MessagePackets.PICKUP_MESOS, 0, drop.meso - share)] as Array[Dictionary],
	)


func test_all_gives_a_member_on_another_map_no_share() -> void:
	make_party(Parties.LOOT_ALL)
	var drop: ServerDrop = kill_for_mesos(leader)
	move(member, Helpers.HENESYS_MARKET)
	var before: Array[int] = [leader.character.stats.meso, member.character.stats.meso]
	assert_true(takes(leader, drop))
	assert_eq(leader.character.stats.meso - before[0], drop.meso)
	assert_eq(member.character.stats.meso, before[1])


func test_a_free_meso_drop_is_not_split() -> void:
	make_party(Parties.LOOT_ALL)
	leader.character.stats.meso = 500
	harness.send(leader, InventoryPackets.meso_drop(100, leader.character.x, leader.character.y))
	harness.tick(1000)
	var drop: ServerDrop = leader.field.drops.values()[0]
	var before: int = leader.character.stats.meso
	assert_true(takes(member, drop))
	assert_eq(member.character.stats.meso, 100)
	assert_eq(leader.character.stats.meso, before)


func test_party_leader_keeps_the_drops_for_the_leader() -> void:
	make_party(Parties.LOOT_LEADER)
	var drop: ServerDrop = kill_for_mesos(member)
	assert_eq(drop.rights.loot_mode, Parties.LOOT_LEADER)
	assert_eq(drop.rights.leader_ids, [leader.character.id] as Array[int])
	assert_false(takes(member, drop), "not even its killer")
	assert_false(takes(loner, drop))
	var before: int = leader.character.stats.meso
	assert_true(takes(leader, drop))
	assert_eq(leader.character.stats.meso - before, drop.meso, "Party Leader doesn't split")


func test_party_leader_frees_the_drops_while_the_leader_is_elsewhere() -> void:
	make_party(Parties.LOOT_LEADER)
	# The leader is in the field as the drop falls, then leaves: the members pick up as usual (drops.md 17).
	var drop: ServerDrop = kill_for_mesos(member)
	assert_false(takes(member, drop))
	move(leader, Helpers.HENESYS_MARKET)
	assert_false(takes(loner, drop))
	assert_true(takes(member, drop))
	# The leader away as the drop falls: the leader rule never holds for it.
	drop = kill_for_mesos(member)
	assert_eq(drop.rights.leader_ids, [] as Array[int])
	move(leader, Harness.HENESYS)
	assert_true(takes(member, drop))


func test_a_later_mode_change_leaves_the_drops_on_the_ground_alone() -> void:
	make_party(Parties.LOOT_LEADER)
	var drop: ServerDrop = kill_for_mesos(member)
	harness.send(leader, PartyPackets.party_request(PartyPackets.SET_LOOT, { "loot_mode": Parties.LOOT_CONTRIBUTION }))
	# Past the combat time of the kill.
	harness.tick(ServerField.COMBAT_MS)
	harness.send(leader, PartyPackets.party_request(PartyPackets.SET_LOOT, { "loot_mode": Parties.LOOT_CONTRIBUTION }))
	harness.tick()
	assert_eq(party().loot_mode, Parties.LOOT_CONTRIBUTION)
	assert_eq(drop.rights.loot_mode, Parties.LOOT_LEADER)
	assert_false(takes(member, drop), "the drop keeps the mode it fell under")
	assert_true(takes(leader, drop))


## The shared test with a member list (drops.md 20c-20e): the list replaces the party test.
func test_the_member_list_decides_when_a_drop_has_one() -> void:
	var rights := DropRights.new()
	var party_kind: int = DropPackets.OWN_PARTY
	rights.loot_mode = Parties.LOOT_ALL
	rights.set_members(1, true, [1, 2])
	assert_true(rights.may_loot(party_kind, 9, 50, 2, 50, 1, true))
	assert_false(rights.may_loot(party_kind, 9, 50, 3, 50, 1, true), "in the party, not in the list")
	rights.loot_mode = Parties.LOOT_LEADER
	rights.leader_rule = true
	assert_true(rights.may_loot(party_kind, 9, 50, 1, 50, 1, true), "the listed leader")
	assert_false(rights.may_loot(party_kind, 9, 50, 2, 50, 1, true), "both flags set: the leader only")
	rights.leader_restricted = false
	assert_true(rights.may_loot(party_kind, 9, 50, 2, 50, 1, true))
	rights.loot_mode = Parties.LOOT_CONTRIBUTION
	rights.priority_owner_id = 7
	rights.priority_over = false
	assert_true(rights.may_loot(party_kind, 9, 50, 7, 0, 0, false), "the priority owner")
	assert_false(rights.may_loot(party_kind, 9, 50, 2, 50, 1, true), "the priority still runs")
	assert_true(rights.is_dimmed(party_kind, 9, 50, 2, 50))
	rights.priority_over = true
	assert_true(rights.may_loot(party_kind, 9, 50, 2, 50, 1, true))
	assert_false(rights.may_loot(party_kind, 9, 50, 3, 50, 1, true), "not in the list")
	assert_true(rights.is_dimmed(party_kind, 9, 50, 3, 50))
	assert_false(rights.is_dimmed(party_kind, 9, 50, 2, 50))
	assert_true(rights.may_loot(party_kind, 0, 50, 3, 0, 0, false), "a drop without a source is free")
