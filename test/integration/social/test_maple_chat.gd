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
	return Social.exchange(harness, from, Packet.maple_chat(action, extra), everyone())


func members_of(messages: Array) -> Array:
	var found: Array[Dictionary] = Social.events(messages, EVENT, Packet.MAPLE_CHAT_EVENT_MEMBERS)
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
	act(ann, Packet.MAPLE_CHAT_CREATE, { "name": "Ben" })
	act(ben, Packet.MAPLE_CHAT_ACCEPT, { "room_id": 1 })


func test_create_opens_a_room_with_six_slots() -> void:
	var replies: Array = act(ann, Packet.MAPLE_CHAT_CREATE)
	assert_eq(
		Social.event(replies[0], EVENT, Packet.MAPLE_CHAT_EVENT_OPENED),
		Packet.maple_chat_event(
			1,
			Packet.MAPLE_CHAT_EVENT_OPENED,
			{ "result": Packet.MAPLE_CHAT_OK },
		),
	)
	var members: Array = members_of(replies[0])
	assert_eq(members.size(), 6)
	assert_eq(str(members[0]["name"]), "Ann")
	assert_eq(members[1], { "slot": 1, "character_id": 0 })
	assert_eq(chat_rooms().get_room(ann.character.id), 1)
	assert_snapshot("social/maple_chat_create", Social.scrub(replies, everyone()))


func test_creating_while_in_a_room_is_already_in() -> void:
	act(ann, Packet.MAPLE_CHAT_CREATE)
	var replies: Array = act(ann, Packet.MAPLE_CHAT_CREATE)
	assert_eq(
		replies[0],
		[
			Packet.maple_chat_event(
				1,
				Packet.MAPLE_CHAT_EVENT_OPENED,
				{ "result": Packet.MAPLE_CHAT_ALREADY_IN },
			)
		],
	)


func test_create_with_a_name_invites_across_channels() -> void:
	var replies: Array = act(ann, Packet.MAPLE_CHAT_CREATE, { "name": "cid" })
	assert_eq(
		replies[2],
		[Packet.maple_chat_event(1, Packet.MAPLE_CHAT_EVENT_INVITE, { "name": "Ann" })],
	)


func test_accepting_joins_and_everyone_gets_the_members() -> void:
	act(ann, Packet.MAPLE_CHAT_CREATE, { "name": "Cid" })
	var replies: Array = act(cid, Packet.MAPLE_CHAT_ACCEPT, { "room_id": 1 })
	assert_eq(
		Social.event(replies[2], EVENT, Packet.MAPLE_CHAT_EVENT_JOIN_RESULT),
		Packet.maple_chat_event(
			1,
			Packet.MAPLE_CHAT_EVENT_JOIN_RESULT,
			{ "result": Packet.MAPLE_CHAT_OK },
		),
	)
	assert_eq(names_in(replies[0]), ["Ann", "Cid"] as Array[String])
	assert_eq(names_in(replies[2]), ["Ann", "Cid"] as Array[String])
	assert_eq(replies[1], [] as Array[Dictionary])


func test_accepting_without_an_invite_or_room_is_not_found() -> void:
	act(ann, Packet.MAPLE_CHAT_CREATE)
	assert_eq(
		act(ben, Packet.MAPLE_CHAT_ACCEPT, { "room_id": 1 })[1],
		[
			Packet.maple_chat_event(
				1,
				Packet.MAPLE_CHAT_EVENT_JOIN_RESULT,
				{ "result": Packet.MAPLE_CHAT_NOT_FOUND },
			)
		],
	)
	assert_eq(
		act(ben, Packet.MAPLE_CHAT_ACCEPT, { "room_id": 9 })[1],
		[
			Packet.maple_chat_event(
				9,
				Packet.MAPLE_CHAT_EVENT_JOIN_RESULT,
				{ "result": Packet.MAPLE_CHAT_NOT_FOUND },
			)
		],
	)


func test_accepting_while_in_a_room_is_already_in() -> void:
	act(ann, Packet.MAPLE_CHAT_CREATE, { "name": "Ben" })
	act(ben, Packet.MAPLE_CHAT_CREATE)
	var replies: Array = act(ben, Packet.MAPLE_CHAT_ACCEPT, { "room_id": 1 })
	assert_eq(int(replies[1][0]["result"]), Packet.MAPLE_CHAT_ALREADY_IN)


func test_invite_refusals() -> void:
	room_with_ben()
	var replies: Array = act(ann, Packet.MAPLE_CHAT_INVITE, { "name": "Nobody" })
	assert_eq(int(replies[0][0]["result"]), Packet.MAPLE_CHAT_NO_USER)
	assert_eq(
		int(act(ann, Packet.MAPLE_CHAT_INVITE, { "name": "Ann" })[0][0]["result"]),
		Packet.MAPLE_CHAT_NO_USER,
	)
	assert_eq(
		int(act(ann, Packet.MAPLE_CHAT_INVITE, { "name": "Ben" })[0][0]["result"]),
		Packet.MAPLE_CHAT_ALREADY_IN,
	)
	assert_eq(
		act(cid, Packet.MAPLE_CHAT_INVITE, { "name": "Ann" })[2],
		[] as Array[Dictionary],
		"no room",
	)


func test_a_room_takes_six() -> void:
	var names: Array[String] = ["P1", "P2", "P3", "P4", "P5"]
	var extra: Array[ClientSession] = Social.join_all(harness, names)
	act(ann, Packet.MAPLE_CHAT_CREATE)
	for index: int in 5:
		harness.send(ann, Packet.maple_chat(Packet.MAPLE_CHAT_INVITE, { "name": names[index] }))
		harness.tick()
		harness.send(extra[index], Packet.maple_chat(Packet.MAPLE_CHAT_ACCEPT, { "room_id": 1 }))
		harness.tick()
	Social.drain(harness, everyone())
	assert_eq(
		int(act(ann, Packet.MAPLE_CHAT_INVITE, { "name": "Ben" })[0][0]["result"]),
		Packet.MAPLE_CHAT_FULL,
	)


func test_a_line_reaches_every_member_and_the_sender() -> void:
	room_with_ben()
	var replies: Array = act(ben, Packet.MAPLE_CHAT_CHAT, { "text": "c".repeat(75) })
	var line: Dictionary = Packet.maple_chat_event(
		1,
		Packet.MAPLE_CHAT_EVENT_LINE,
		{ "name": "Ben", "text": "c".repeat(70) },
	)
	assert_eq(replies[0], [line])
	assert_eq(replies[1], [line])
	assert_eq(replies[2], [] as Array[Dictionary])


func test_empty_lines_and_lines_outside_a_room_are_dropped() -> void:
	room_with_ben()
	assert_eq(act(ben, Packet.MAPLE_CHAT_CHAT, { "text": "" })[0], [] as Array[Dictionary])
	assert_eq(act(cid, Packet.MAPLE_CHAT_CHAT, { "text": "hi" })[2], [] as Array[Dictionary])


func test_declining_tells_the_inviter() -> void:
	act(ann, Packet.MAPLE_CHAT_CREATE, { "name": "Ben" })
	var replies: Array = act(ben, Packet.MAPLE_CHAT_DECLINE, { "room_id": 1, "name": "Ann" })
	assert_eq(
		replies[0],
		[Packet.maple_chat_event(1, Packet.MAPLE_CHAT_EVENT_DECLINED, { "name": "Ben" })],
	)
	# The invite is used up.
	assert_eq(
		int(act(ben, Packet.MAPLE_CHAT_ACCEPT, { "room_id": 1 })[1][0]["result"]),
		Packet.MAPLE_CHAT_NOT_FOUND,
	)


func test_leaving_closes_it_for_you_and_updates_the_others() -> void:
	room_with_ben()
	var replies: Array = act(ben, Packet.MAPLE_CHAT_LEAVE)
	assert_eq(replies[1], [Packet.maple_chat_event(1, Packet.MAPLE_CHAT_EVENT_CLOSED)])
	assert_eq(names_in(replies[0]), ["Ann"] as Array[String])
	assert_eq(chat_rooms().get_room(ben.character.id), 0)


func test_the_last_member_leaving_ends_the_room() -> void:
	act(ann, Packet.MAPLE_CHAT_CREATE, { "name": "Ben" })
	act(ann, Packet.MAPLE_CHAT_LEAVE)
	assert_eq(
		int(act(ben, Packet.MAPLE_CHAT_ACCEPT, { "room_id": 1 })[1][0]["result"]),
		Packet.MAPLE_CHAT_NOT_FOUND,
	)


func test_a_channel_change_keeps_the_room() -> void:
	room_with_ben()
	harness.send(ben, Packet.change_channel(1))
	harness.tick()
	assert_eq(chat_rooms().get_room(ben.character.id), 1)
	assert_eq(names_in(Harness.take(ann)), ["Ann", "Ben"] as Array[String])


func test_disconnecting_leaves_the_room() -> void:
	room_with_ben()
	var ben_id: int = ben.character.id
	harness.server.disconnect_client(ben)
	assert_eq(chat_rooms().get_room(ben_id), 0)
	assert_eq(names_in(Harness.take(ann)), ["Ann"] as Array[String])
