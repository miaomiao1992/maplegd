## The client fixture plus what the people and social client tests share: a
## world with several channels, the HUD's request notices and room windows
## found by type, the chat log's lines without their clock stamps, the
## balloons over a speaker, and items given to another character.
##
## Usage:
##   const PeopleFixture := preload("res://test/integration/client/people_helpers.gd")
##   var client := PeopleFixture.new(self)
##   await client.start_world("Hero", ServerHarness.HENESYS, 2)
extends "res://test/integration/client/client_helpers.gd"


## As [method start], on a world with [param channel_count] channels (the
## client joins channel 0).
func start_world(
	character_name: String,
	map_id: int,
	channel_count: int,
	warm_up: int = 10,
) -> void:
	UiFixtures.redirect_options()
	GameClock.process_mode = Node.PROCESS_MODE_DISABLED
	harness = ServerHarness.new(channel_count)
	var stats: CharacterStats = ServerHarness.make_stats(character_name)
	connection = RecordingConnection.new(harness.server, sent)
	connection.join(stats, [] as Array[int], { } as Dictionary[int, int])
	field = Field.new()
	field.asset_root = ASSET_ROOT
	field.map_id = map_id
	field.player_stats = stats
	field.show_debug = false
	field.connection = connection
	test.add_child(field)
	step(warm_up)
	await test.wait_process_frames(2)


## Another character entering [param map_id] at the client's own spot (a
## character joined plainly stands at 0, 0 until it moves).
func join_beside(character_name: String, map_id: int) -> ClientSession:
	var stats: CharacterStats = ServerHarness.make_stats(character_name)
	var game: GameServer = harness.server
	var session: ClientSession = game.connect_client(
		stats,
		[] as Array[int],
		{ } as Dictionary[int, int],
	)
	session.local = true
	session.send_to_server(TransferPackets.enter_field(map_id, player_spot()))
	game.tick(ServerHarness.TICK_MS)
	session.take_from_server()
	return session


## Where the client's character stands, as an enter message's "at".
func player_spot() -> Dictionary:
	var controller: MovementController = field.player.controller
	return {
		"x": int(controller.x),
		"y": int(controller.y),
		"action": controller.move_action,
		"foothold": controller.foothold.id if controller.foothold != null else 0,
	}


## Where [param remote]'s playback stands now (its node follows in the next
## frame).
static func standing_at(remote: RemoteCharacter) -> Vector2i:
	return Vector2i(int(remote.playback.x), int(remote.playback.y))


## The client's own session on the server (on whichever channel it is now).
func own_session() -> ClientSession:
	for session: ClientSession in harness.world.get_all_sessions():
		if session.character != null and session.character.id == connection.character_id:
			return session
	return null


## The chat log's lines as [type, text] (without the clock stamp).
func log_lines() -> Array[Array]:
	var found: Array[Array] = []
	for line: Array in field.hud.chat_log.lines:
		found.append([int(line[0]), str(line[1])])
	return found


## The chat log's lines added after the first [param from] lines.
func log_lines_since(from: int) -> Array[Array]:
	return log_lines().slice(from)


## The nodes under the HUD that are [param type] (a script class) and not
## leaving the tree.
func hud_nodes(type: Variant) -> Array[Node]:
	var found: Array[Node] = []
	for node: Node in field.hud.find_children("*", "", true, false):
		if is_instance_of(node, type) and not node.is_queued_for_deletion():
			found.append(node)
	return found


## The request notices showing on the HUD.
func request_notices() -> Array[RequestNotice]:
	var found: Array[RequestNotice] = []
	for node: Node in hud_nodes(RequestNotice):
		found.append(node as RequestNotice)
	return found


## Presses a request notice's OK (true) or Cancel (false) button.
func answer_notice(notice: RequestNotice, accept: bool) -> void:
	var path: NodePath = RequestNotice.OK_NODE if accept else RequestNotice.CANCEL_NODE
	(notice.get_node(path) as BaseButton).pressed.emit()


## The chat balloons over [param speaker] in the field's balloon layer.
func balloons_over(speaker: Node2D) -> Array[ChatBalloon]:
	var found: Array[ChatBalloon] = []
	for node: Node in field.chat_balloon_layer.get_children():
		var balloon := node as ChatBalloon
		if balloon != null and balloon.speaker == speaker and not balloon.is_queued_for_deletion():
			found.append(balloon)
	return found


## The pixels of [param balloon]'s picture (its one sprite).
static func balloon_pixels(balloon: ChatBalloon) -> PackedByteArray:
	for child: Node in balloon.get_children():
		var sprite := child as Sprite2D
		if sprite != null and sprite.texture != null:
			return sprite.texture.get_image().get_data()
	return PackedByteArray()


## The pixels a balloon of [param style] showing [param text] has.
static func composed_pixels(style: String, text: String) -> PackedByteArray:
	var composed: Dictionary = ChatBalloon.compose(Assets.chat_balloon(style), text)
	return (composed["image"] as Image).get_data() if not composed.is_empty() else PackedByteArray()


## Puts [param count] of [param item_id] in [param session]'s inventory (no
## message); returns the first slot it changed, 0 when it didn't fit.
static func give(session: ClientSession, item_id: int, count: int = 1) -> int:
	var item: ItemData = Assets.item(item_id)
	var changed: Dictionary = session.character.inventory.add(item_id, count, item.get_slot_max())
	if changed.is_empty():
		return 0
	var slots: Array = changed.keys()
	slots.sort()
	return int(slots[0])
