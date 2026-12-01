## Parties (server/server_parties.gd, server/server_party.gd, social.md
## "Party"): create, invite and the answers, the invite timeout, leave /
## disband, expel, leader changes (by hand and on a disconnect), Pick-Up
## Rights, party chat, members' HP, channel changes and the party EXP split.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
## Pig: 13 EXP, 128 HP.
const PIG: int = 8

var harness: Harness
var leader: ClientSession
var member: ClientSession
var loner: ClientSession


func before_each() -> void:
	harness = Harness.new(2)
	var joined: Array[ClientSession] = Social.join_all(harness, ["Leader", "Member", "Loner"])
	leader = joined[0]
	member = joined[1]
	loner = joined[2]


func everyone() -> Array[ClientSession]:
	return [leader, member, loner]


func request(from: ClientSession, action: int, extra: Dictionary = { }) -> Array:
	return Social.exchange(harness, from, PartyPackets.party_request(action, extra), everyone())


func invite(from: ClientSession, target_name: String) -> Array:
	return request(from, PartyPackets.INVITE_PLAYER, { "name": target_name })


func reply(from: ClientSession, inviter: ClientSession, answer: int) -> Array:
	return Social.exchange(
		harness,
		from,
		PartyPackets.party_reply(inviter.character.id, answer),
		everyone(),
	)


## Leader invites Member, who accepts; replies drained.
func make_party() -> void:
	invite(leader, "Member")
	reply(member, leader, PartyPackets.INVITE_ACCEPTED)


func results(messages: Array) -> Array[int]:
	var found: Array[int] = []
	for message: Dictionary in Harness.with_op(messages, Packet.PARTY_RESULT):
		found.append(int(message["result"]))
	return found


func last_data(messages: Array) -> Dictionary:
	var found: Array[Dictionary] = Harness.with_op(messages, Packet.PARTY_DATA)
	return found[-1]["party"] if not found.is_empty() else { "none": true }


func parties() -> ServerParties:
	return harness.world.parties


func test_create_makes_a_party_led_by_its_creator() -> void:
	var replies: Array = request(leader, PartyPackets.CREATE)
	assert_eq(results(replies[0]), [PartyPackets.RESULT_CREATED])
	var data: Dictionary = last_data(replies[0])
	assert_eq(int(data["leader_id"]), leader.character.id)
	assert_eq(int(data["loot_mode"]), Parties.LOOT_CONTRIBUTION, "a new party's Pick-Up Rights")
	assert_eq((data["members"] as Array).size(), 1)
	assert_eq(
		data["members"][0],
		{
			"name": "Leader",
			"job": 0,
			"level": 10,
			"channel": 0,
			"map_id": Harness.HENESYS,
			"character_id": leader.character.id,
		},
	)
	assert_eq(
		request(leader, PartyPackets.CREATE)[0],
		[PartyPackets.party_result(PartyPackets.RESULT_ALREADY_IN)],
	)


func test_inviting_without_a_party_makes_one_and_sends_the_invite() -> void:
	var replies: Array = invite(leader, "member")
	assert_not_null(parties().get_party(leader.character.id))
	assert_eq(
		Harness.with_op(replies[1], Packet.PARTY_INVITE),
		[PartyPackets.party_invite(leader.character.id, "Leader", 10, 0)],
	)
	assert_eq(results(replies[0]), [PartyPackets.RESULT_INVITE_SENT])
	assert_eq(str(Harness.first_op(replies[0], Packet.PARTY_RESULT)["name"]), "Member")
	assert_snapshot("social/party_invite", Social.scrub(replies, everyone()))


func test_invite_refusals() -> void:
	assert_eq(
		invite(leader, "Nobody")[0],
		[PartyPackets.party_result(PartyPackets.RESULT_NOT_FOUND, "Nobody")],
	)
	assert_eq(invite(leader, "Leader")[0], [PartyPackets.party_result(PartyPackets.RESULT_INVITED_SELF)])
	make_party()
	var replies: Array = invite(loner, "Member")
	assert_eq(results(replies[2]), [PartyPackets.RESULT_INVITEE_IN_PARTY])
	assert_eq(results(invite(member, "Loner")[1]), [PartyPackets.RESULT_NOT_LEADER])


func test_the_same_invite_twice_is_already_invited() -> void:
	invite(leader, "Loner")
	var replies: Array = invite(leader, "Loner")
	assert_eq(replies[0], [PartyPackets.party_result(PartyPackets.RESULT_ALREADY_INVITED, "Loner")])
	assert_eq(replies[2], [] as Array[Dictionary])


func test_a_full_party_cannot_invite() -> void:
	var names: Array[String] = ["P2", "P3", "P4", "P5", "P6", "P7"]
	var extra: Array[ClientSession] = Social.join_all(harness, names)
	for index: int in 5:
		harness.send(
			leader,
			PartyPackets.party_request(PartyPackets.INVITE_PLAYER, { "name": names[index] }),
		)
		harness.tick()
		harness.send(extra[index], PartyPackets.party_reply(leader.character.id, PartyPackets.INVITE_ACCEPTED))
		harness.tick()
	assert_true(parties().get_party(leader.character.id).is_full())
	harness.send(leader, PartyPackets.party_request(PartyPackets.INVITE_PLAYER, { "name": "P7" }))
	Harness.take(leader)
	assert_eq(results(harness.step(leader)), [PartyPackets.RESULT_FULL])


func test_accepting_joins_and_everyone_gets_the_new_data_and_hp() -> void:
	invite(leader, "Member")
	var replies: Array = reply(member, leader, PartyPackets.INVITE_ACCEPTED)
	var joined: Dictionary = Harness.first_op(replies[0], Packet.PARTY_RESULT)
	assert_eq(
		joined,
		PartyPackets.party_result(PartyPackets.RESULT_JOINED, "Member", member.character.id, false),
	)
	assert_eq((last_data(replies[1])["members"] as Array).size(), 2)
	assert_eq(
		Harness.with_op(replies[0], Packet.PARTY_HP),
		[
			PartyPackets.party_hp(
				member.character.id,
				member.character.stats.hp,
				member.character.get_max_hp(),
			)
		],
	)
	assert_eq(
		Harness.with_op(replies[1], Packet.PARTY_HP),
		[
			PartyPackets.party_hp(
				leader.character.id,
				leader.character.stats.hp,
				leader.character.get_max_hp(),
			)
		],
	)
	assert_eq(replies[2], [] as Array[Dictionary])
	assert_snapshot("social/party_join", Social.scrub(replies, everyone()))


func test_declines_tell_the_inviter_why() -> void:
	var answers: Dictionary = {
		PartyPackets.INVITE_DECLINED: PartyPackets.RESULT_DECLINED,
		PartyPackets.INVITE_BUSY: PartyPackets.RESULT_BUSY,
		PartyPackets.INVITE_BLOCKED: PartyPackets.RESULT_BLOCKED,
		99: PartyPackets.RESULT_DECLINED,
	}
	for answer: int in answers:
		invite(leader, "Loner")
		var replies: Array = reply(loner, leader, answer)
		assert_eq(replies[0], [PartyPackets.party_result(answers[answer], "Loner")], "answer %d" % answer)
		assert_null(parties().get_party(loner.character.id))


func test_a_reply_without_an_invite_does_nothing() -> void:
	request(leader, PartyPackets.CREATE)
	var replies: Array = reply(loner, leader, PartyPackets.INVITE_ACCEPTED)
	assert_eq(replies, [[] as Array[Dictionary], [] as Array[Dictionary], [] as Array[Dictionary]])
	assert_null(parties().get_party(loner.character.id))


func test_an_invite_lapses_after_180_seconds() -> void:
	invite(leader, "Member")
	harness.tick(ServerParties.INVITE_TIMEOUT_MS - 60)
	harness.tick(60)
	reply(member, leader, PartyPackets.INVITE_ACCEPTED)
	assert_null(parties().get_party(member.character.id))


func test_an_invite_is_still_good_just_before_the_timeout() -> void:
	invite(leader, "Member")
	harness.tick(ServerParties.INVITE_TIMEOUT_MS - 100)
	reply(member, leader, PartyPackets.INVITE_ACCEPTED)
	assert_not_null(parties().get_party(member.character.id))


func test_accepting_an_invite_to_a_disbanded_party_finds_nothing() -> void:
	invite(leader, "Member")
	invite(leader, "Loner")
	reply(member, leader, PartyPackets.INVITE_ACCEPTED)
	request(leader, PartyPackets.LEAVE)
	# Disbanding withdrew the pending invite too.
	assert_eq(reply(loner, leader, PartyPackets.INVITE_ACCEPTED)[2], [] as Array[Dictionary])


func test_a_member_leaving_tells_everyone_and_clears_its_data() -> void:
	make_party()
	var replies: Array = request(member, PartyPackets.LEAVE)
	var left: Dictionary = PartyPackets.party_result(
		PartyPackets.RESULT_LEFT,
		"Member",
		member.character.id,
	)
	assert_eq(Harness.with_op(replies[0], Packet.PARTY_RESULT), [left])
	assert_eq(Harness.with_op(replies[1], Packet.PARTY_RESULT), [left])
	assert_eq(last_data(replies[1]), { })
	assert_eq((last_data(replies[0])["members"] as Array).size(), 1)
	assert_null(parties().get_party(member.character.id))


func test_the_leader_leaving_disbands_the_party() -> void:
	make_party()
	var replies: Array = request(leader, PartyPackets.LEAVE)
	for index: int in 2:
		assert_eq(results(replies[index]), [PartyPackets.RESULT_DISBANDED])
		assert_eq(last_data(replies[index]), { })
	assert_null(parties().get_party(member.character.id))


func test_leaving_without_a_party_is_not_in() -> void:
	assert_eq(
		request(loner, PartyPackets.LEAVE)[2],
		[PartyPackets.party_result(PartyPackets.RESULT_NOT_IN)],
	)


func test_the_leader_expels_a_member() -> void:
	make_party()
	var replies: Array = request(
		leader,
		PartyPackets.EXPEL,
		{ "character_id": member.character.id },
	)
	var expelled: Dictionary = PartyPackets.party_result(
		PartyPackets.RESULT_EXPELLED,
		"Member",
		member.character.id,
	)
	assert_eq(Harness.with_op(replies[1], Packet.PARTY_RESULT), [expelled])
	assert_eq(last_data(replies[1]), { })
	assert_null(parties().get_party(member.character.id))


func test_expel_refusals_read_not_leader() -> void:
	make_party()
	var not_leader: Array[Dictionary] = [PartyPackets.party_result(PartyPackets.RESULT_NOT_LEADER)]
	assert_eq(
		request(member, PartyPackets.EXPEL, { "character_id": leader.character.id })[1],
		not_leader,
	)
	assert_eq(
		request(leader, PartyPackets.EXPEL, { "character_id": leader.character.id })[0],
		not_leader,
	)
	assert_eq(
		request(leader, PartyPackets.EXPEL, { "character_id": loner.character.id })[0],
		not_leader,
	)


func test_passing_the_lead() -> void:
	make_party()
	var replies: Array = request(
		leader,
		PartyPackets.CHANGE_LEADER,
		{ "character_id": member.character.id },
	)
	assert_eq(
		Harness.first_op(replies[0], Packet.PARTY_RESULT),
		PartyPackets.party_result(
			PartyPackets.RESULT_LEADER_CHANGED,
			"Member",
			member.character.id,
			false,
		),
	)
	assert_eq(int(last_data(replies[1])["leader_id"]), member.character.id)
	# The old leader can't do it again.
	replies = request(leader, PartyPackets.CHANGE_LEADER, { "character_id": leader.character.id })
	assert_eq(results(replies[0]), [PartyPackets.RESULT_CANNOT_CHANGE_LEADER])


func test_the_lead_cannot_go_to_an_outsider_or_oneself() -> void:
	make_party()
	assert_eq(
		results(
			request(leader, PartyPackets.CHANGE_LEADER, { "character_id": loner.character.id })[0]
		),
		[PartyPackets.RESULT_CANNOT_CHANGE_LEADER],
	)
	assert_eq(
		results(
			request(leader, PartyPackets.CHANGE_LEADER, { "character_id": leader.character.id })[0]
		),
		[PartyPackets.RESULT_CANNOT_CHANGE_LEADER],
	)


func test_a_disconnecting_leader_hands_the_lead_to_the_next_online_member() -> void:
	make_party()
	var member_id: int = member.character.id
	harness.server.disconnect_client(leader)
	var replies: Array[Dictionary] = harness.step(member)
	assert_eq(
		Harness.first_op(replies, Packet.PARTY_RESULT),
		PartyPackets.party_result(PartyPackets.RESULT_LEADER_CHANGED, "Member", member_id, true),
	)
	var party: ServerParty = parties().get_party(member.character.id)
	assert_eq(party.leader_id, member.character.id)
	assert_false(party.is_online(party.member_ids[0]), "the old leader stays, offline")
	assert_eq(int(party.members[party.member_ids[0]]["channel"]), Parties.OFFLINE)


func set_loot(from: ClientSession, loot_mode: int) -> Array:
	return request(from, PartyPackets.SET_LOOT, { "loot_mode": loot_mode })


func test_pick_up_rights_are_the_leaders_to_set() -> void:
	make_party()
	assert_eq(set_loot(member, Parties.LOOT_ALL), [[], [], []], "a member's request is dropped")
	assert_eq(parties().get_party(leader.character.id).loot_mode, Parties.LOOT_CONTRIBUTION)
	# The button's cycle: Contribution, All, Party Leader, around.
	var loot_mode: int = Parties.LOOT_CONTRIBUTION
	for step: int in Parties.LOOT_MODE_COUNT:
		loot_mode = Parties.get_next_loot_mode(loot_mode)
		assert_eq(loot_mode, [Parties.LOOT_ALL, Parties.LOOT_LEADER, Parties.LOOT_CONTRIBUTION][step])
		var replies: Array = set_loot(leader, loot_mode)
		for index: int in 2:
			assert_eq(
				Harness.first_op(replies[index], Packet.PARTY_RESULT),
				PartyPackets.party_result(PartyPackets.RESULT_LOOT_CHANGED, "", 0, false, loot_mode),
				"every member hears the new mode",
			)
			assert_eq(int(last_data(replies[index])["loot_mode"]), loot_mode)
		assert_eq(replies[2], [] as Array[Dictionary])


func test_an_unknown_or_unchanged_mode_changes_nothing() -> void:
	make_party()
	for loot_mode: int in [-1, Parties.LOOT_MODE_COUNT, Parties.LOOT_CONTRIBUTION]:
		assert_eq(set_loot(leader, loot_mode), [[], [], []])
	assert_eq(parties().get_party(leader.character.id).loot_mode, Parties.LOOT_CONTRIBUTION)


func test_a_joining_member_hears_the_partys_mode() -> void:
	request(leader, PartyPackets.CREATE)
	set_loot(leader, Parties.LOOT_LEADER)
	invite(leader, "Member")
	var replies: Array = reply(member, leader, PartyPackets.INVITE_ACCEPTED)
	var joined: Dictionary = PartyPackets.party_result(
		PartyPackets.RESULT_JOINED,
		"Member",
		member.character.id,
		false,
		Parties.LOOT_LEADER,
	)
	assert_eq(Harness.first_op(replies[1], Packet.PARTY_RESULT), joined)
	assert_eq(int(last_data(replies[1])["loot_mode"]), Parties.LOOT_LEADER)


## The mode can't change while the leader or a member on its map is in combat (an attack, a hit taken or a skill
## within ServerField.COMBAT_MS); only the leader hears the refusal.
func test_pick_up_rights_cannot_change_in_combat() -> void:
	make_party()
	var refused: Array[Dictionary] = [PartyPackets.party_result(PartyPackets.RESULT_LOOT_IN_COMBAT)]
	member.character.last_active_ms = harness.server.now_ms
	assert_eq(set_loot(leader, Parties.LOOT_ALL), [refused, [], []], "a member on the map fights")
	assert_eq(parties().get_party(leader.character.id).loot_mode, Parties.LOOT_CONTRIBUTION)
	harness.tick(ServerField.COMBAT_MS)
	leader.character.last_active_ms = harness.server.now_ms
	assert_eq(set_loot(leader, Parties.LOOT_ALL)[0], refused, "the leader fights")
	# An outsider's fight, or a member's on another map, doesn't count.
	harness.tick(ServerField.COMBAT_MS)
	Social.drain(harness, everyone())
	harness.server.set_field(member, Social.OTHER_MAP)
	harness.send(member, TransferPackets.enter_field(Social.OTHER_MAP))
	Social.drain(harness, everyone())
	member.character.last_active_ms = harness.server.now_ms
	loner.character.last_active_ms = harness.server.now_ms
	assert_eq(results(set_loot(leader, Parties.LOOT_ALL)[0]), [PartyPackets.RESULT_LOOT_CHANGED])


## The sender gets its own line back: its client logs it only from that
## (social.md "Group chat").
func test_party_chat_reaches_listed_members_and_the_sender() -> void:
	make_party()
	var line: Dictionary = ChatPackets.group_chat(
		ChatPackets.GROUP_PARTY,
		[leader.character.id, member.character.id, loner.character.id],
		"z".repeat(80),
	)
	var replies: Array = Social.exchange(harness, leader, line, everyone())
	var relayed: Dictionary = ChatPackets.group_chat_line(
		ChatPackets.GROUP_PARTY,
		leader.character.id,
		"Leader",
		"z".repeat(70),
	)
	assert_eq(replies[0], [relayed], "the sender's own line, once")
	assert_eq(replies[1], [relayed])
	assert_eq(replies[2], [] as Array[Dictionary], "not a member")


func test_party_chat_without_a_party_goes_nowhere() -> void:
	var line: Dictionary = ChatPackets.group_chat(ChatPackets.GROUP_PARTY, [member.character.id], "hi")
	var replies: Array = Social.exchange(harness, loner, line, everyone())
	assert_eq(replies[1], [] as Array[Dictionary])
	assert_eq(replies[2], [] as Array[Dictionary], "no line back either")


func test_a_members_hp_change_reaches_the_others_on_its_map() -> void:
	make_party()
	member.character.stats.hp = 7
	harness.tick()
	assert_eq(
		Harness.with_op(Harness.take(leader), Packet.PARTY_HP),
		[PartyPackets.party_hp(member.character.id, 7, member.character.get_max_hp())],
	)
	harness.tick()
	assert_eq(
		Harness.with_op(Harness.take(leader), Packet.PARTY_HP),
		[] as Array[Dictionary],
		"sent once",
	)


func test_entering_another_map_updates_the_party_map() -> void:
	make_party()
	harness.server.set_field(member, Social.OTHER_MAP)
	harness.send(member, TransferPackets.enter_field(Social.OTHER_MAP))
	harness.tick()
	var data: Dictionary = last_data(Harness.take(leader))
	assert_eq(int(data["members"][1]["map_id"]), Social.OTHER_MAP)
	member.character.stats.hp = 3
	harness.tick()
	assert_eq(
		Harness.with_op(Harness.take(leader), Packet.PARTY_HP),
		[] as Array[Dictionary],
		"other map",
	)


func test_a_channel_change_keeps_the_member_online_on_its_new_channel() -> void:
	make_party()
	harness.send(member, ChannelPackets.change_channel(1))
	harness.tick()
	var party: ServerParty = parties().get_party(member.character.id)
	assert_true(party.is_online(member.character.id))
	assert_eq(int(party.members[member.character.id]["channel"]), 1)
	assert_eq(int(last_data(Harness.take(leader))["members"][1]["channel"]), 1)


func test_party_members_split_a_kill_by_level_and_damage_with_a_bonus() -> void:
	make_party()
	var kills: Dictionary = kill_pig(leader, member)
	# Pool 13; 80% by level (equal), 20% by damage (100 / 28 of 128); bonus
	# 10% for a 2nd member + 5% for a 2nd attacker, at least 1.
	assert_eq(kills["leader"], [MessagePackets.inc_exp(7, true, false, 1)])
	assert_eq(kills["member"], [MessagePackets.inc_exp(6, false, false, 1)])
	assert_eq(leader.character.stats.experience, 8)
	assert_eq(member.character.stats.experience, 7)


func test_attackers_without_a_party_get_their_own_damage_share() -> void:
	var kills: Dictionary = kill_pig(leader, member)
	assert_eq(kills["leader"], [MessagePackets.inc_exp(10, true, false, 0)])
	assert_eq(kills["member"], [MessagePackets.inc_exp(3, false, false, 0)])


func test_an_idle_member_on_the_map_shares_the_level_part() -> void:
	make_party()
	var field: ServerField = leader.field
	var mob: ServerMob = field.spawn_mob(PIG, 0, 0, null, true, -1)
	Social.drain(harness, everyone())
	var target: Dictionary = { "id": mob.id, "damage": [128], "delays": [0] }
	harness.send(leader, CombatPackets.attack(Packet.MELEE_ATTACK, 0, 0, [target]))
	harness.tick()
	# The member never acted, so only the leader is eligible.
	assert_eq(Harness.with_op(Harness.take(member), Packet.MESSAGE), [] as Array[Dictionary])
	assert_eq(leader.character.stats.experience, 13)


## Spawns a Pig; [param first] deals 100, [param second] 28 (the kill).
## Returns each one's EXP messages.
func kill_pig(first: ClientSession, second: ClientSession) -> Dictionary:
	var mob: ServerMob = first.field.spawn_mob(PIG, 0, 0, null, true, -1)
	Social.drain(harness, everyone())
	harness.send(
		first,
		CombatPackets.attack(Packet.MELEE_ATTACK, 0, 0, [{ "id": mob.id, "damage": [100] }]),
	)
	harness.tick()
	harness.send(
		second,
		CombatPackets.attack(Packet.MELEE_ATTACK, 0, 0, [{ "id": mob.id, "damage": [28], "delays": [0] }]),
	)
	harness.tick()
	var found: Dictionary = { }
	found["leader"] = exp_lines(Harness.take(first))
	found["member"] = exp_lines(Harness.take(second))
	return found


func exp_lines(messages: Array[Dictionary]) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	for message: Dictionary in Harness.with_op(messages, Packet.MESSAGE):
		if int(message["type"]) == MessagePackets.INC_EXP:
			lines.append(message)
	return lines
