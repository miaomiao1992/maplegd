## MapleChat rooms (server/server_maple_chat.gd, social.md "MapleChat"):
## create (with an invite), invite / accept / decline, the member records,
## chat to every member, leaving, full rooms and channel changes.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
const EVENT: int = Packet.MAPLE_CHAT_EVENT

var harness: Harness
var ann: ClientSession
var ben: ClientSession
var cid: ClientSession


func before_each() -> void:
	harness = Harness.new(2)
	var joined: Array[ClientSession] = Social.join_all(harness, ["Ann", "Ben"])
	ann = joined[0]
	ben = joined[1]
	cid = Social.join_all(harness, ["Cid"], Harness.HENESYS, 0, 1)[0]
	Social.drain(harness, everyone())


func everyone() -> Array[ClientSession]:
	return [ann, ben, cid]


func act(from: ClientSession, action: int, extra: Dictionary = { }) -> Array:
	return Social.exchange(harness, from, MapleChatPackets.maple_chat(action, extra), everyone())


func members_of(messages: Array) -> Array:
	var found: Array[Dictionary] = Social.events(messages, EVENT, MapleChatPackets.EVENT_MEMBERS)
	return found[-1]["members"] if not found.is_empty() else []


func names_in(messages: Array) -> Array[String]:
	var names: Array[String] = []
	for record: Dictionary in members_of(messages):
		if int(record["character_id"]) != 0:
			names.append(str(record["name"]))
	return names


func chat_rooms() -> ServerMapleChat:
	return harness.world.maple_chat


## Ann's room with Ben in it.
func room_with_ben() -> void:
	act(ann, MapleChatPackets.CREATE, { "name": "Ben" })
	act(ben, MapleChatPackets.ACCEPT, { "room_id": 1 })


func test_create_opens_a_room_with_six_slots() -> void:
	var replies: Array = act(ann, MapleChatPackets.CREATE)
	assert_eq(
		Social.event(replies[0], EVENT, MapleChatPackets.EVENT_OPENED),
		MapleChatPackets.maple_chat_event(
			1,
			MapleChatPackets.EVENT_OPENED,
			{ "result": MapleChatPackets.OK },
		),
	)
	var members: Array = members_of(replies[0])
	assert_eq(members.size(), 6)
	assert_eq(str(members[0]["name"]), "Ann")
	assert_eq(members[1], { "slot": 1, "character_id": 0 })
	assert_eq(chat_rooms().get_room(ann.character.id), 1)
	assert_snapshot("social/maple_chat_create", Social.scrub(replies, everyone()))


func test_creating_while_in_a_room_is_already_in() -> void:
	act(ann, MapleChatPackets.CREATE)
	var replies: Array = act(ann, MapleChatPackets.CREATE)
	assert_eq(
		replies[0],
		[
			MapleChatPackets.maple_chat_event(
				1,
				MapleChatPackets.EVENT_OPENED,
				{ "result": MapleChatPackets.ALREADY_IN },
			)
		],
	)


func test_create_with_a_name_invites_across_channels() -> void:
	var replies: Array = act(ann, MapleChatPackets.CREATE, { "name": "cid" })
	assert_eq(
		replies[2],
		[MapleChatPackets.maple_chat_event(1, MapleChatPackets.EVENT_INVITE, { "name": "Ann" })],
	)


func test_accepting_joins_and_everyone_gets_the_members() -> void:
	act(ann, MapleChatPackets.CREATE, { "name": "Cid" })
	var replies: Array = act(cid, MapleChatPackets.ACCEPT, { "room_id": 1 })
	assert_eq(
		Social.event(replies[2], EVENT, MapleChatPackets.EVENT_JOIN_RESULT),
		MapleChatPackets.maple_chat_event(
			1,
			MapleChatPackets.EVENT_JOIN_RESULT,
			{ "result": MapleChatPackets.OK },
		),
	)
	assert_eq(names_in(replies[0]), ["Ann", "Cid"] as Array[String])
	assert_eq(names_in(replies[2]), ["Ann", "Cid"] as Array[String])
	assert_eq(replies[1], [] as Array[Dictionary])


func test_accepting_without_an_invite_or_room_is_not_found() -> void:
	act(ann, MapleChatPackets.CREATE)
	assert_eq(
		act(ben, MapleChatPackets.ACCEPT, { "room_id": 1 })[1],
		[
			MapleChatPackets.maple_chat_event(
				1,
				MapleChatPackets.EVENT_JOIN_RESULT,
				{ "result": MapleChatPackets.NOT_FOUND },
			)
		],
	)
	assert_eq(
		act(ben, MapleChatPackets.ACCEPT, { "room_id": 9 })[1],
		[
			MapleChatPackets.maple_chat_event(
				9,
				MapleChatPackets.EVENT_JOIN_RESULT,
				{ "result": MapleChatPackets.NOT_FOUND },
			)
		],
	)


func test_accepting_while_in_a_room_is_already_in() -> void:
	act(ann, MapleChatPackets.CREATE, { "name": "Ben" })
	act(ben, MapleChatPackets.CREATE)
	var replies: Array = act(ben, MapleChatPackets.ACCEPT, { "room_id": 1 })
	assert_eq(int(replies[1][0]["result"]), MapleChatPackets.ALREADY_IN)


func test_invite_refusals() -> void:
	room_with_ben()
	var replies: Array = act(ann, MapleChatPackets.INVITE, { "name": "Nobody" })
	assert_eq(int(replies[0][0]["result"]), MapleChatPackets.NO_USER)
	assert_eq(
		int(act(ann, MapleChatPackets.INVITE, { "name": "Ann" })[0][0]["result"]),
		MapleChatPackets.NO_USER,
	)
	assert_eq(
		int(act(ann, MapleChatPackets.INVITE, { "name": "Ben" })[0][0]["result"]),
		MapleChatPackets.ALREADY_IN,
	)
	assert_eq(
		act(cid, MapleChatPackets.INVITE, { "name": "Ann" })[2],
		[] as Array[Dictionary],
		"no room",
	)


func test_a_room_takes_six() -> void:
	var names: Array[String] = ["P1", "P2", "P3", "P4", "P5"]
	var extra: Array[ClientSession] = Social.join_all(harness, names)
	act(ann, MapleChatPackets.CREATE)
	for index: int in 5:
		harness.send(ann, MapleChatPackets.maple_chat(MapleChatPackets.INVITE, { "name": names[index] }))
		harness.tick()
		harness.send(extra[index], MapleChatPackets.maple_chat(MapleChatPackets.ACCEPT, { "room_id": 1 }))
		harness.tick()
	Social.drain(harness, everyone())
	assert_eq(
		int(act(ann, MapleChatPackets.INVITE, { "name": "Ben" })[0][0]["result"]),
		MapleChatPackets.FULL,
	)


func test_a_line_reaches_every_member_and_the_sender() -> void:
	room_with_ben()
	var replies: Array = act(ben, MapleChatPackets.CHAT, { "text": "c".repeat(75) })
	var line: Dictionary = MapleChatPackets.maple_chat_event(
		1,
		MapleChatPackets.EVENT_LINE,
		{ "name": "Ben", "text": "c".repeat(70) },
	)
	assert_eq(replies[0], [line])
	assert_eq(replies[1], [line])
	assert_eq(replies[2], [] as Array[Dictionary])


func test_empty_lines_and_lines_outside_a_room_are_dropped() -> void:
	room_with_ben()
	assert_eq(act(ben, MapleChatPackets.CHAT, { "text": "" })[0], [] as Array[Dictionary])
	assert_eq(act(cid, MapleChatPackets.CHAT, { "text": "hi" })[2], [] as Array[Dictionary])


func test_declining_tells_the_inviter() -> void:
	act(ann, MapleChatPackets.CREATE, { "name": "Ben" })
	var replies: Array = act(ben, MapleChatPackets.DECLINE, { "room_id": 1, "name": "Ann" })
	assert_eq(
		replies[0],
		[MapleChatPackets.maple_chat_event(1, MapleChatPackets.EVENT_DECLINED, { "name": "Ben" })],
	)
	# The invite is used up.
	assert_eq(
		int(act(ben, MapleChatPackets.ACCEPT, { "room_id": 1 })[1][0]["result"]),
		MapleChatPackets.NOT_FOUND,
	)


func test_leaving_closes_it_for_you_and_updates_the_others() -> void:
	room_with_ben()
	var replies: Array = act(ben, MapleChatPackets.LEAVE)
	assert_eq(replies[1], [MapleChatPackets.maple_chat_event(1, MapleChatPackets.EVENT_CLOSED)])
	assert_eq(names_in(replies[0]), ["Ann"] as Array[String])
	assert_eq(chat_rooms().get_room(ben.character.id), 0)


func test_the_last_member_leaving_ends_the_room() -> void:
	act(ann, MapleChatPackets.CREATE, { "name": "Ben" })
	act(ann, MapleChatPackets.LEAVE)
	assert_eq(
		int(act(ben, MapleChatPackets.ACCEPT, { "room_id": 1 })[1][0]["result"]),
		MapleChatPackets.NOT_FOUND,
	)


func test_a_channel_change_keeps_the_room() -> void:
	room_with_ben()
	harness.send(ben, ChannelPackets.change_channel(1))
	harness.tick()
	assert_eq(chat_rooms().get_room(ben.character.id), 1)
	assert_eq(names_in(Harness.take(ann)), ["Ann", "Ben"] as Array[String])


func test_disconnecting_leaves_the_room() -> void:
	room_with_ben()
	var ben_id: int = ben.character.id
	harness.server.disconnect_client(ben)
	assert_eq(chat_rooms().get_room(ben_id), 0)
	assert_eq(names_in(Harness.take(ann)), ["Ann"] as Array[String])
