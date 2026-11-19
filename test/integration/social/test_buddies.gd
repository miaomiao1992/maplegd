## Buddy lists and the blacklist (server/server_buddies.gd, social.md "Buddy
## list"): requests and their refusals, accept / decline, delete, memos,
## groups, appearing offline, buddy location and chat, the blacklist, and the
## online state across two channels.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

var harness: Harness
var ann: ClientSession
var ben: ClientSession
var cid: ClientSession


func before_each() -> void:
	harness = Harness.new(2)
	var joined: Array[ClientSession] = Social.join_all(harness, ["Ann", "Ben"])
	ann = joined[0]
	ben = joined[1]
	# Cid plays on the second channel.
	cid = Social.join_all(harness, ["Cid"], Harness.HENESYS, 0, 1)[0]
	Social.drain(harness, everyone())


func everyone() -> Array[ClientSession]:
	return [ann, ben, cid]


func request(from: ClientSession, action: int, extra: Dictionary = { }) -> Array:
	return Social.exchange(harness, from, BuddyPackets.buddy_request(action, extra), everyone())


func add(from: ClientSession, target_name: String, group: String = "", memo: String = "") -> Array:
	var extra: Dictionary = { "name": target_name, "memo": memo }
	if not group.is_empty():
		extra["group"] = group
	return request(from, BuddyPackets.ADD, extra)


func answer(
	from: ClientSession,
	requester: ClientSession,
	accept: bool,
	automatic: bool = false,
) -> Array:
	return request(
		from,
		BuddyPackets.REPLY,
		{ "character_id": requester.character.id, "accept": accept, "auto": automatic },
	)


func befriend(first: ClientSession, second: ClientSession) -> void:
	add(first, second.character.stats.character_name)
	answer(second, first, true)


func results(messages: Array) -> Array[Dictionary]:
	return Harness.with_op(messages, Packet.BUDDY_RESULT)


func last_list(messages: Array) -> Dictionary:
	var found: Array[Dictionary] = Harness.with_op(messages, Packet.BUDDY_LIST)
	return found[-1] if not found.is_empty() else { }


func entry_for(messages: Array, character_id: int) -> Dictionary:
	for entry: Dictionary in last_list(messages).get("entries", []):
		if int(entry["id"]) == character_id:
			return entry
	return { }


func social(session: ClientSession) -> Dictionary:
	return ServerBuddies.get_social(session.character)


func test_a_new_character_has_the_default_social_data() -> void:
	var data: Dictionary = social(ann)
	assert_eq(data["buddies"], [])
	assert_eq(data["incoming"], [])
	assert_eq(int(data["capacity"]), 50)
	assert_eq(data["groups"], [])
	assert_eq(data["blacklist"], [])
	assert_false(bool(data["invisible"]))


func test_adding_an_online_character_asks_it_and_lists_it_as_waiting() -> void:
	var replies: Array = add(ann, "ben", "Pals", "met in Henesys")
	assert_eq(results(replies[0]), [BuddyPackets.buddy_result(BuddyPackets.RESULT_SENT, "Ben")])
	assert_eq(
		entry_for(replies[0], ben.character.id),
		{
			"id": ben.character.id,
			"name": "Ben",
			"group": "Pals",
			"memo": "met in Henesys",
			"requested": true,
			"job": 0,
			"level": 10,
			"channel": Buddies.OFFLINE,
		},
	)
	assert_eq(last_list(replies[0])["groups"], ["Pals"])
	assert_eq(replies[1], [BuddyPackets.buddy_invite(ann.character.id, "Ann")])
	assert_snapshot("social/buddy_add", Social.scrub(replies, everyone()))


func test_add_refusals() -> void:
	assert_eq(results(add(ann, "ANN")[0]), [BuddyPackets.buddy_result(BuddyPackets.RESULT_SELF)])
	assert_eq(
		results(add(ann, "Nobody")[0]),
		[BuddyPackets.buddy_result(BuddyPackets.RESULT_NOT_REGISTERED)],
	)
	add(ann, "Ben")
	assert_eq(
		results(add(ann, "Ben")[0]),
		[BuddyPackets.buddy_result(BuddyPackets.RESULT_ALREADY_WAITING, "Ben")],
	)
	answer(ben, ann, true)
	assert_eq(
		results(add(ann, "Ben")[0]),
		[BuddyPackets.buddy_result(BuddyPackets.RESULT_ALREADY_BUDDY, "Ben")],
	)


func test_a_blacklisted_name_cannot_be_added() -> void:
	request(ann, BuddyPackets.BLACKLIST_ADD, { "name": "Ben", "memo": "" })
	assert_eq(
		results(add(ann, "Ben")[0]),
		[BuddyPackets.buddy_result(BuddyPackets.RESULT_BLACKLISTED, "Ben")],
	)


func test_a_gm_cannot_be_added() -> void:
	var gm: ClientSession = harness.join(
		"Admin",
		Harness.HENESYS,
		Harness.make_stats("Admin", 200, 900),
	)
	Social.drain(harness, everyone())
	assert_eq(results(add(ann, "Admin")[0]), [BuddyPackets.buddy_result(BuddyPackets.RESULT_GM)])
	assert_eq(Harness.with_op(Harness.take(gm), Packet.BUDDY_INVITE), [] as Array[Dictionary])


func test_full_lists_refuse_requests() -> void:
	social(ann)["capacity"] = 0
	assert_eq(results(add(ann, "Ben")[0]), [BuddyPackets.buddy_result(BuddyPackets.RESULT_LIST_FULL)])
	social(ann)["capacity"] = 50
	social(ben)["capacity"] = 0
	assert_eq(
		results(add(ann, "Ben")[0]),
		[BuddyPackets.buddy_result(BuddyPackets.RESULT_THEIR_LIST_FULL)],
	)


func test_accepting_lists_both_and_shows_each_other_online() -> void:
	add(ann, "Ben")
	var replies: Array = answer(ben, ann, true)
	var on_ann: Dictionary = entry_for(replies[0], ben.character.id)
	var on_ben: Dictionary = entry_for(replies[1], ann.character.id)
	assert_false(bool(on_ann["requested"]))
	assert_eq(int(on_ann["channel"]), 0)
	assert_eq(str(on_ben["group"]), Buddies.DEFAULT_GROUP)
	assert_eq(int(on_ben["channel"]), 0)
	assert_eq(social(ben)["incoming"], [])


func test_declining_removes_the_requesters_entry() -> void:
	add(ann, "Ben")
	var replies: Array = answer(ben, ann, false)
	assert_eq(results(replies[0]), [BuddyPackets.buddy_result(BuddyPackets.RESULT_DECLINED, "Ben")])
	assert_eq(last_list(replies[0])["entries"], [])
	assert_eq(social(ben)["buddies"], [])


func test_an_automatic_decline_reads_not_accepting() -> void:
	add(ann, "Ben")
	var replies: Array = answer(ben, ann, false, true)
	assert_eq(results(replies[0]), [BuddyPackets.buddy_result(BuddyPackets.RESULT_NOT_ACCEPTING, "Ben")])


func test_an_answer_without_a_request_does_nothing() -> void:
	var replies: Array = answer(ben, ann, true)
	assert_eq(replies[1], [] as Array[Dictionary])
	assert_eq(social(ben)["buddies"], [])


func test_accepting_with_a_full_list_is_refused() -> void:
	add(ann, "Ben")
	social(ben)["capacity"] = 0
	var replies: Array = answer(ben, ann, true)
	assert_eq(results(replies[1]), [BuddyPackets.buddy_result(BuddyPackets.RESULT_LIST_FULL)])
	# The request is used up all the same.
	assert_eq(social(ben)["incoming"], [])


func test_deleting_removes_only_your_own_entry() -> void:
	befriend(ann, ben)
	var replies: Array = request(ann, BuddyPackets.DELETE, { "character_id": ben.character.id })
	assert_eq(last_list(replies[0])["entries"], [])
	assert_eq((social(ben)["buddies"] as Array).size(), 1)
	# Ann no longer lists Ben, so she shows offline on his list.
	replies = request(ben, BuddyPackets.MEMO, { "character_id": ann.character.id, "memo": "x" })
	assert_eq(int(entry_for(replies[1], ann.character.id)["channel"]), Buddies.OFFLINE)


func test_memos_are_cut_to_200() -> void:
	befriend(ann, ben)
	var replies: Array = request(
		ann,
		BuddyPackets.MEMO,
		{ "character_id": ben.character.id, "memo": "m".repeat(250) },
	)
	assert_eq(str(entry_for(replies[0], ben.character.id)["memo"]), "m".repeat(200))


func test_moving_to_a_group_cleans_its_name_and_adds_it() -> void:
	befriend(ann, ben)
	var replies: Array = request(
		ann,
		BuddyPackets.MOVE,
		{ "character_ids": [ben.character.id], "group": "  A very long group name  " },
	)
	assert_eq(str(entry_for(replies[0], ben.character.id)["group"]), "A very long grou")
	assert_eq(last_list(replies[0])["groups"], ["A very long grou"])
	assert_eq(
		request(ann, BuddyPackets.MOVE, { "character_ids": [], "group": "   " })[0],
		[] as Array[Dictionary],
	)


func test_renaming_a_group_moves_its_buddies() -> void:
	befriend(ann, ben)
	request(ann, BuddyPackets.MOVE, { "character_ids": [ben.character.id], "group": "Old" })
	var replies: Array = request(
		ann,
		BuddyPackets.RENAME_GROUP,
		{ "group": "Old", "new_name": "New" },
	)
	assert_eq(str(entry_for(replies[0], ben.character.id)["group"]), "New")
	assert_eq(last_list(replies[0])["groups"], ["New"])
	var quiet: Array[Dictionary] = []
	var rename: Dictionary = { "group": Buddies.DEFAULT_GROUP, "new_name": "X" }
	assert_eq(request(ann, BuddyPackets.RENAME_GROUP, rename)[0], quiet)
	assert_eq(
		request(
			ann,
			BuddyPackets.RENAME_GROUP,
			{ "group": "New", "new_name": Buddies.DEFAULT_GROUP },
		)[0],
		quiet,
	)


func test_deleting_a_group_sends_its_buddies_to_the_default() -> void:
	befriend(ann, ben)
	request(ann, BuddyPackets.MOVE, { "character_ids": [ben.character.id], "group": "Temp" })
	var replies: Array = request(ann, BuddyPackets.DELETE_GROUP, { "group": "Temp" })
	assert_eq(str(entry_for(replies[0], ben.character.id)["group"]), Buddies.DEFAULT_GROUP)
	assert_eq(last_list(replies[0])["groups"], [])


func test_group_order_takes_only_a_full_reordering() -> void:
	befriend(ann, ben)
	for group: String in ["A", "B", "C"]:
		request(ann, BuddyPackets.MOVE, { "character_ids": [ben.character.id], "group": group })
	var replies: Array = request(ann, BuddyPackets.ORDER, { "groups": ["C", "A"] })
	assert_eq(last_list(replies[0])["groups"], ["A", "B", "C"])
	replies = request(ann, BuddyPackets.ORDER, { "groups": ["C", "A", "B", "Z"] })
	assert_eq(last_list(replies[0])["groups"], ["C", "A", "B"])


func test_appearing_offline_hides_you_from_your_buddies() -> void:
	befriend(ann, ben)
	var replies: Array = request(ben, BuddyPackets.INVISIBLE, { "on": true })
	assert_true(bool(last_list(replies[1])["invisible"]))
	assert_eq(int(entry_for(replies[0], ben.character.id)["channel"]), Buddies.OFFLINE)
	replies = request(ben, BuddyPackets.INVISIBLE, { "on": false })
	assert_eq(int(entry_for(replies[0], ben.character.id)["channel"]), 0)


func test_a_buddy_on_another_channel_shows_that_channel() -> void:
	befriend(ann, cid)
	request(ann, BuddyPackets.MEMO, { "character_id": cid.character.id, "memo": "" })
	var replies: Array = request(
		ann,
		BuddyPackets.MEMO,
		{ "character_id": cid.character.id, "memo": "" },
	)
	assert_eq(int(entry_for(replies[0], cid.character.id)["channel"]), 1)


func test_find_buddy_tells_the_map_or_the_channel() -> void:
	befriend(ann, ben)
	befriend(ann, cid)
	var replies: Array = request(ann, BuddyPackets.FIND, { "character_id": ben.character.id })
	assert_eq(
		replies[0],
		[BuddyPackets.buddy_location(ben.character.id, FindPackets.MAP, Harness.HENESYS)],
	)
	replies = request(ann, BuddyPackets.FIND, { "character_id": cid.character.id })
	assert_eq(
		replies[0],
		[BuddyPackets.buddy_location(cid.character.id, FindPackets.OTHER_CHANNEL, 0, "Windia-2")],
	)


func test_find_buddy_needs_to_be_listed_back() -> void:
	add(ann, "Ben")
	var replies: Array = request(ann, BuddyPackets.FIND, { "character_id": ben.character.id })
	assert_eq(replies[0], [BuddyPackets.buddy_location(ben.character.id, FindPackets.NOT_FOUND)])


func test_find_buddy_in_the_cash_shop() -> void:
	befriend(ann, ben)
	ben.in_cash_shop = true
	var replies: Array = request(ann, BuddyPackets.FIND, { "character_id": ben.character.id })
	assert_eq(replies[0], [BuddyPackets.buddy_location(ben.character.id, FindPackets.CASH_SHOP)])


## The sender gets its own line back: its client logs it only from that
## (social.md "Group chat").
func test_buddy_chat_reaches_buddies_who_list_you_back_and_the_sender() -> void:
	befriend(ann, ben)
	add(ann, "Cid")
	var line: Dictionary = ChatPackets.group_chat(
		ChatPackets.GROUP_BUDDY,
		[ann.character.id, ben.character.id, cid.character.id],
		"hello there",
	)
	var replies: Array = Social.exchange(harness, ann, line, everyone())
	var relayed: Dictionary = ChatPackets.group_chat_line(
		ChatPackets.GROUP_BUDDY,
		ann.character.id,
		"Ann",
		"hello there",
	)
	assert_eq(replies[0], [relayed], "the sender's own line, once")
	assert_eq(replies[1], [relayed])
	assert_eq(replies[2], [] as Array[Dictionary], "Cid hasn't accepted")


func test_blacklist_add_memo_and_delete() -> void:
	var replies: Array = request(ann, BuddyPackets.BLACKLIST_ADD, { "name": "Ben", "memo": "rude" })
	assert_eq(last_list(replies[0])["blacklist"], [{ "name": "Ben", "memo": "rude" }])
	assert_true(ServerBuddies.is_blacklisted(ann.character, "BEN"))
	assert_eq(
		request(ann, BuddyPackets.BLACKLIST_ADD, { "name": "ben", "memo": "" })[0],
		[] as Array[Dictionary],
	)
	replies = request(ann, BuddyPackets.BLACKLIST_MEMO, { "name": "BEN", "memo": "very rude" })
	assert_eq(last_list(replies[0])["blacklist"], [{ "name": "Ben", "memo": "very rude" }])
	replies = request(ann, BuddyPackets.BLACKLIST_DELETE, { "name": "ben" })
	assert_eq(last_list(replies[0])["blacklist"], [])


func test_blacklisting_an_unknown_name_or_yourself_is_not_registered() -> void:
	var not_registered: Array[Dictionary] = [
		BuddyPackets.buddy_result(BuddyPackets.RESULT_NOT_REGISTERED)
	]
	assert_eq(request(ann, BuddyPackets.BLACKLIST_ADD, { "name": "Ghost" })[0], not_registered)
	assert_eq(request(ann, BuddyPackets.BLACKLIST_ADD, { "name": "ann" })[0], not_registered)


func test_moving_into_a_buddys_channel_sends_the_login_notice() -> void:
	befriend(ann, cid)
	harness.send(cid, ChannelPackets.change_channel(0))
	harness.tick()
	var to_ann: Array[Dictionary] = Harness.take(ann)
	assert_eq(Harness.with_op(to_ann, Packet.BUDDY_LOGIN), [BuddyPackets.buddy_login("Cid")])
	assert_eq(int(entry_for(to_ann, cid.character.id)["channel"]), 0)


func test_moving_away_sends_no_login_notice() -> void:
	befriend(ann, ben)
	harness.send(ben, ChannelPackets.change_channel(1))
	harness.tick()
	var to_ann: Array[Dictionary] = Harness.take(ann)
	assert_eq(Harness.with_op(to_ann, Packet.BUDDY_LOGIN), [] as Array[Dictionary])
	assert_eq(int(entry_for(to_ann, ben.character.id)["channel"]), 1)


func test_a_buddy_leaving_the_game_shows_offline() -> void:
	befriend(ann, ben)
	var ben_id: int = ben.character.id
	harness.server.disconnect_client(ben)
	var entry: Dictionary = entry_for(Harness.take(ann), ben_id)
	assert_eq(int(entry["channel"]), Buddies.OFFLINE)
	assert_eq(int(entry["level"]), 1, "offline without a store: level 1")


func test_the_list_grows_up_to_100() -> void:
	assert_true(ServerBuddies.can_expand(ann.character, 50))
	assert_false(ServerBuddies.can_expand(ann.character, 51))
	harness.world.buddies.expand(ann, 80)
	assert_eq(int(last_list(Harness.take(ann))["capacity"]), 100)
