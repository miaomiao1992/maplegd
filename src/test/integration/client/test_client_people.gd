## Other users on the client-side Field (field.md "Other players entering and
## leaving", movement.md "Client and server", social.md "Receiving map
## chat"): a character entering the map shows with its name tag and look,
## follows the paths the server relays, speaks in the log and a balloon, and
## leaves; the client's own map chat (what it sends and its echo).
extends "res://test/fixtures/cw_test.gd"

const PeopleFixture := preload("res://test/integration/client/people_helpers.gd")

var client: PeopleFixture


func before_each() -> void:
	client = PeopleFixture.new(self)


func after_each() -> void:
	client.free_field()


## The remote character the client shows for [param session], or null.
func remote_of(session: ClientSession) -> RemoteCharacter:
	return client.field.remote_characters.get(session.character.id)


func test_a_character_entering_shows_with_its_name_tag_and_look() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	assert_true(client.field.remote_characters.is_empty(), "nobody else yet")
	var bob: ClientSession = client.join_beside("Bob", ServerHarness.HENESYS)
	client.step(3)
	await wait_process_frames(1)
	var remote: RemoteCharacter = remote_of(bob)
	assert_not_null(remote, "Bob shows on the client")
	if remote == null:
		return
	assert_eq(client.field.remote_characters.size(), 1)
	assert_eq(remote.character_id, bob.character.id)
	assert_eq(remote.character_name, "Bob")
	assert_eq(remote.level, 1)
	assert_eq(remote.job, 0)
	assert_true(remote.is_inside_tree())
	assert_not_null(remote.name_tag)
	assert_eq(remote.name_tag.lines, NameTag.character_lines("Bob"))
	assert_false(remote.look.is_empty(), "the enter message's look is worn")
	# Bob stands where he entered (the client's own spot).
	var spot := Vector2i(int(client.player_spot()["x"]), int(client.player_spot()["y"]))
	assert_eq(PeopleFixture.standing_at(remote), spot)
	assert_eq(Vector2i(remote.position), spot)
	assert_snapshot(
		"client/people/remote_enter",
		{
			"name": remote.character_name,
			"level": remote.level,
			"job": remote.job,
			"look": remote.look,
			"tag": remote.name_tag.lines,
			"at": PeopleFixture.standing_at(remote),
		},
	)


func test_several_characters_show_at_once() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var others: Array[ClientSession] = []
	for other_name: String in ["Ann", "Bob", "Cid"]:
		others.append(client.join_other(other_name, ServerHarness.HENESYS))
	client.step(3)
	assert_eq(client.field.remote_characters.size(), 3)
	var names: Array[String] = []
	for remote: RemoteCharacter in client.field.remote_characters.values():
		names.append(remote.character_name)
	names.sort()
	assert_eq(names, ["Ann", "Bob", "Cid"] as Array[String])
	for other: ClientSession in others:
		assert_eq(remote_of(other).character_name, other.character.stats.character_name)
	# One of them leaving keeps the others.
	var leaving_id: int = others[1].character.id
	client.harness.server.disconnect_client(others[1])
	client.step(3)
	await wait_process_frames(1)
	assert_eq(client.field.remote_characters.size(), 2)
	assert_false(client.field.remote_characters.has(leaving_id))
	assert_not_null(remote_of(others[0]))
	assert_not_null(remote_of(others[2]))


func test_a_character_in_another_map_does_not_show() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	client.join_other("Far", 10001002)
	client.step(3)
	assert_true(client.field.remote_characters.is_empty())


## The relayed path plays back on the client a chunk behind; it ends where
## the path's last element is.
func test_a_moving_character_follows_the_relayed_path() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var bob: ClientSession = client.join_beside("Bob", ServerHarness.HENESYS)
	client.step(3)
	var remote: RemoteCharacter = remote_of(bob)
	assert_not_null(remote)
	if remote == null:
		return
	var start: Vector2i = PeopleFixture.standing_at(remote)
	var path: Array = []
	for index: int in range(1, 4):
		var element := MovePath.Element.new()
		element.x = start.x + 20 * index
		element.y = start.y
		element.action = bob.character.action
		element.foothold = bob.character.foothold
		element.duration = 90
		path.append(element.to_array())
	client.harness.send(bob, UserPackets.user_move(path))
	var target := Vector2i(start.x + 60, start.y)
	var arrived: bool = client.step_until(
		func() -> bool:
			return PeopleFixture.standing_at(remote) == target,
		100,
	)
	assert_true(arrived, "Bob ends at the path's end (%s)" % [PeopleFixture.standing_at(remote)])
	# Once it stands still the drawn position (blended between the last two
	# ticks) is the target too.
	client.step(2)
	await wait_process_frames(1)
	assert_eq(Vector2i(remote.position), target, "the node follows")
	assert_eq(Vector2i(bob.character.x, bob.character.y), target, "the server moved him")


func test_another_characters_chat_shows_in_the_log_and_a_balloon() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var bob: ClientSession = client.join_other("Bob", ServerHarness.HENESYS)
	client.step(3)
	var before: int = client.log_lines().size()
	client.harness.send(bob, ChatPackets.chat("hello Hero"))
	client.step(3)
	assert_eq(
		client.log_lines_since(before),
		[[ChatType.NORMAL, "Bob : hello Hero"]] as Array[Array],
	)
	var record: Dictionary = client.field.hud.chat_log.records[-1]
	assert_eq(record, { "sender": "Bob", "text": "hello Hero", "kind": ChatType.NORMAL })
	var balloons: Array[ChatBalloon] = client.balloons_over(remote_of(bob))
	assert_eq(balloons.size(), 1, "one balloon over Bob")
	if balloons.is_empty():
		return
	assert_eq(
		PeopleFixture.balloon_pixels(balloons[0]),
		PeopleFixture.composed_pixels("0", "Bob : hello Hero"),
		"the balloon shows the line in the plain style",
	)
	# A second line replaces the balloon.
	client.harness.send(bob, ChatPackets.chat("again"))
	client.step(3)
	await wait_process_frames(1)
	balloons = client.balloons_over(remote_of(bob))
	assert_eq(balloons.size(), 1)
	assert_eq(
		PeopleFixture.balloon_pixels(balloons[0]),
		PeopleFixture.composed_pixels("0", "Bob : again"),
	)


func test_a_character_leaving_is_removed() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var bob: ClientSession = client.join_other("Bob", ServerHarness.HENESYS)
	var ann: ClientSession = client.join_other("Ann", ServerHarness.HENESYS)
	client.step(3)
	var remote: RemoteCharacter = remote_of(bob)
	assert_not_null(remote)
	# Bob walks to another map; Ann disconnects.
	client.harness.server.set_field(bob, 10001002)
	client.harness.send(bob, TransferPackets.enter_field(10001002))
	client.step(3)
	await wait_process_frames(1)
	assert_null(remote_of(bob))
	assert_false(is_instance_valid(remote), "its node is freed")
	assert_not_null(remote_of(ann))
	client.harness.server.disconnect_client(ann)
	client.step(3)
	assert_true(client.field.remote_characters.is_empty())


func test_own_map_chat_sends_the_line_and_echoes_it() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var bob: ClientSession = client.join_other("Bob", ServerHarness.HENESYS)
	client.step(3)
	ServerHarness.take(bob)
	var before: int = client.log_lines().size()
	client.field.hud.status_bar.chat_input.submitted.emit("hi all")
	assert_eq(client.sent_with_op(Packet.CHAT), [ChatPackets.chat("hi all")] as Array[Dictionary])
	client.step(3)
	assert_eq(
		client.log_lines_since(before),
		[[ChatType.NORMAL, "Hero : hi all"]] as Array[Array],
		"the line comes back from the server",
	)
	var balloons: Array[ChatBalloon] = client.balloons_over(client.field.player)
	assert_eq(balloons.size(), 1, "one balloon over the character")
	if not balloons.is_empty():
		assert_eq(
			PeopleFixture.balloon_pixels(balloons[0]),
			PeopleFixture.composed_pixels("0", "Hero : hi all"),
		)
	var heard: Array[Dictionary] = ServerHarness.with_op(ServerHarness.take(bob), Packet.USER_CHAT)
	assert_eq(heard.size(), 1, "Bob hears it")
	if not heard.is_empty():
		assert_eq(str(heard[0]["text"]), "hi all")
		assert_eq(int(heard[0]["character_id"]), client.connection.character_id)
