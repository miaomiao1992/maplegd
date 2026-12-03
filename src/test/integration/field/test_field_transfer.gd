## Leaving a map: portal transfers and script portals (server_portals.gd), channel changes
## (world_server.gd), logging out to character select and disconnecting.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

var harness: Harness


func before_each() -> void:
	seed(7)
	harness = Harness.new()


## The exclusive empty stat change that unlocks the client after a request that leads nowhere.
func _unlock() -> Array[Dictionary]:
	return [CharacterPackets.stat_changed({ }, true)] as Array[Dictionary]


func test_portal_sends_the_character_to_its_target() -> void:
	var session: ClientSession = harness.join("Walker", Helpers.HENESYS)
	harness.send(session, Helpers.through_portal(Helpers.HENESYS, "in00"))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(replies, [TransferPackets.set_field(Helpers.HENESYS_MARKET, "out00")] as Array[Dictionary])
	assert_eq(session.pending_map_id, Helpers.HENESYS_MARKET)
	Helpers.follow(harness, session, replies)
	assert_eq(session.field.map_id, Helpers.HENESYS_MARKET)


func test_portal_out_of_reach_only_unlocks() -> void:
	var session: ClientSession = harness.join("Far", Helpers.HENESYS)
	var portal: PortalData = Assets.map(Helpers.HENESYS).find_portal("in00")
	var x: int = portal.x + ServerPortals.REACH_X + 1
	harness.send(session, TransferPackets.transfer_field("in00", x, portal.y))
	assert_eq(harness.step(session), _unlock())
	assert_eq(session.pending_map_id, -1)
	# Exactly at the reach still counts.
	harness.send(session, TransferPackets.transfer_field("in00", portal.x - ServerPortals.REACH_X, portal.y))
	assert_eq(harness.step(session), [TransferPackets.set_field(Helpers.HENESYS_MARKET, "out00")] as Array[Dictionary])


func test_unknown_and_spawn_portals_only_unlock() -> void:
	var session: ClientSession = harness.join("Lost", Helpers.HENESYS)
	harness.send(session, TransferPackets.transfer_field("nowhere", 0, 0))
	assert_eq(harness.step(session), _unlock())
	var spawn: PortalData = Assets.map(Helpers.HENESYS).find_portal("sp")
	harness.send(session, TransferPackets.transfer_field("sp", spawn.x, spawn.y))
	assert_eq(harness.step(session), _unlock())


func test_dead_character_cannot_use_portals() -> void:
	var session: ClientSession = harness.join("Dead", Helpers.HENESYS)
	session.character.stats.hp = 0
	harness.send(session, Helpers.through_portal(Helpers.HENESYS, "in00"))
	assert_eq(harness.step(session), _unlock())
	assert_eq(session.pending_map_id, -1)


func test_in_map_teleport_portal_only_unlocks() -> void:
	# up00 leads to out00 of the same map: the client moves the character itself.
	var session: ClientSession = harness.join("Hopper", Helpers.EMPTY_HOUSE)
	harness.send(session, Helpers.through_portal(Helpers.EMPTY_HOUSE, "up00"))
	assert_eq(harness.step(session), _unlock())


func test_portal_to_a_missing_map_is_closed() -> void:
	var session: ClientSession = harness.join("Closed", Helpers.HENESYS)
	# A copy of the map whose in00 leads to a map that was never converted.
	var data: MapData = session.field.data.duplicate()
	var portals: Array[PortalData] = []
	for portal: PortalData in session.field.data.portals:
		var copy: PortalData = portal.duplicate()
		if copy.portal_name == "in00":
			copy.target_map = 123456789
		portals.append(copy)
	data.portals = portals
	session.field.data = data
	harness.send(session, Helpers.through_portal(Helpers.HENESYS, "in00"))
	assert_eq(harness.step(session), [TransferPackets.transfer_ignored(TransferPackets.CLOSED)] as Array[Dictionary])


func test_transfer_request_on_a_script_portal_only_unlocks() -> void:
	var session: ClientSession = harness.join("Shopper", Helpers.HENESYS_MARKET)
	harness.send(session, Helpers.through_portal(Helpers.HENESYS_MARKET, "market00"))
	assert_eq(harness.step(session), _unlock())


## Both ways into Forgotten Hollow are open to everyone (by choice), each to the portal that leads back.
func test_forgotten_hollow_entrances_lead_in_and_back() -> void:
	for way: Array in [[10002071, 10006060, "east00"], [10005054, 10006071, "top00"]]:
		var session: ClientSession = harness.join("Diver%d" % way[0], way[0])
		var portal: PortalData = Assets.map(way[0]).find_portal("down00")
		harness.send(session, TransferPackets.script_portal("down00", portal.x, portal.y))
		var replies: Array[Dictionary] = harness.step(session)
		assert_eq(Harness.with_op(replies, Packet.SET_FIELD), [TransferPackets.set_field(way[1], way[2])])
		Helpers.follow(harness, session, replies)
		assert_eq(session.field.map_id, way[1])
		# The arrival portal is the way back out.
		assert_eq(Assets.map(way[1]).find_portal(way[2]).target_map, way[0])


func test_free_market_script_portal_remembers_the_map() -> void:
	var session: ClientSession = harness.join("Shopper", Helpers.HENESYS_MARKET)
	var portal: PortalData = Assets.map(Helpers.HENESYS_MARKET).find_portal("market00")
	harness.send(session, TransferPackets.script_portal("market00", portal.x, portal.y))
	var replies: Array[Dictionary] = harness.step(session)
	# The script plays the portal sound as it sends the character on (live).
	assert_eq(
		replies,
		[UserEffectPackets.portal_sound_effect(), TransferPackets.set_field(80002000, "out00")] as Array[Dictionary],
	)
	assert_eq(session.character.saved_locations["free_market"], Helpers.HENESYS_MARKET)
	Helpers.follow(harness, session, replies)
	# The entrance's exit goes back to the saved map's market00 and forgets it.
	var exit: PortalData = Assets.map(80002000).find_portal("out00")
	harness.send(session, TransferPackets.script_portal("out00", exit.x, exit.y))
	replies = harness.step(session)
	assert_eq(
		replies,
		[UserEffectPackets.portal_sound_effect(), TransferPackets.set_field(Helpers.HENESYS_MARKET, "market00")]
		as Array[Dictionary],
	)
	assert_false(session.character.saved_locations.has("free_market"))


func test_script_portal_without_a_script_says_todo() -> void:
	var session: ClientSession = harness.join("Todo", 10004133)
	var portal: PortalData = Assets.map(10004133).find_portal("pt00")
	harness.send(session, TransferPackets.script_portal("pt00", portal.x, portal.y))
	var expected: Dictionary = TransferPackets.transfer_ignored(TransferPackets.TEXT, "[TODO_PORTAL] s4hitman")
	assert_eq(harness.step(session), [expected] as Array[Dictionary])


func test_script_request_on_an_ordinary_portal_only_unlocks() -> void:
	var session: ClientSession = harness.join("Plain", Helpers.HENESYS)
	var portal: PortalData = Assets.map(Helpers.HENESYS).find_portal("in00")
	harness.send(session, TransferPackets.script_portal("in00", portal.x, portal.y))
	assert_eq(harness.step(session), _unlock())


func test_channel_change_moves_the_character_to_the_other_channel() -> void:
	harness = Harness.new(2)
	var session: ClientSession = harness.join("Hopper", Helpers.HENESYS)
	session.character.stats.meso = 1234
	var character: ServerCharacter = session.character
	var old_field: ServerField = session.field
	harness.send(session, ChannelPackets.change_channel(1))
	var replies: Array[Dictionary] = harness.step(session)
	var changed: Dictionary = replies[-1]
	assert_eq(int(changed["op"]), Packet.CHANNEL_CHANGED)
	assert_eq(int(changed["channel"]), 1)
	assert_eq(int(changed["map_id"]), Helpers.HENESYS)
	assert_eq(session.channel, 1)
	assert_null(session.field)
	assert_same(session.character, character, "the character itself moves")
	assert_false(session in harness.server.sessions)
	assert_true(session in harness.world.channels[1].sessions)
	assert_false(session in old_field.sessions)
	# The client then enters its map on the new channel as on a first login.
	var entered: Array[Dictionary] = Helpers.enter(harness, session, Helpers.HENESYS)
	var data: Dictionary = Harness.first_op(entered, Packet.CHARACTER_DATA)
	assert_eq(int(data["channel"]), 1)
	assert_eq(int(data["stats"]["meso"]), 1234)
	# No welcome line: that is a login's.
	assert_eq(Harness.with_op(entered, Packet.CHAT_LINE), [] as Array[Dictionary], "no welcome line")
	assert_eq(session.field.map_id, Helpers.HENESYS)
	assert_same(session.field, harness.world.channels[1].fields[Helpers.HENESYS])


func test_channel_change_lands_at_the_nearest_spawn_point() -> void:
	harness = Harness.new(2)
	var session: ClientSession = harness.join("Lander", Helpers.HENESYS)
	session.character.x = 3000
	session.character.y = -100
	var nearest: PortalData = harness.server.get_nearest_spawn_point(session)
	harness.send(session, ChannelPackets.change_channel(1))
	var changed: Dictionary = Harness.first_op(harness.step(session), Packet.CHANNEL_CHANGED)
	var expected: Dictionary = ChannelPackets.channel_changed(
		1,
		Helpers.HENESYS,
		nearest.portal_name,
		Vector2i(nearest.x, nearest.y),
	)
	assert_eq(changed, expected)


## A map with a forcedReturn must not be re-entered from the outside, so the migration lands in that return map at
## its default spawn (field.md: the server alone handles forcedReturn).
func test_channel_change_from_a_forced_return_map_lands_in_the_return_map() -> void:
	harness = Harness.new(2)
	var session: ClientSession = harness.join("Hunter", Helpers.MUSHMOM_HOUSE)
	var spawn: PortalData = GameServer.get_default_spawn_point(Helpers.HENESYS)
	assert_not_null(spawn, "Henesys has a spawn point")
	harness.send(session, ChannelPackets.change_channel(1))
	var changed: Dictionary = Harness.first_op(harness.step(session), Packet.CHANNEL_CHANGED)
	var expected: Dictionary = ChannelPackets.channel_changed(
		1,
		Helpers.HENESYS,
		spawn.portal_name,
		Vector2i(spawn.x, spawn.y),
	)
	assert_eq(changed, expected)
	assert_eq(session.character.map_id, Helpers.HENESYS)
	# The client enters the return map on the new channel, not the one it left.
	Helpers.enter(harness, session, Helpers.HENESYS)
	assert_eq(session.field.map_id, Helpers.HENESYS)


## A map without a forcedReturn keeps the character where it stood.
func test_channel_change_from_an_ordinary_map_keeps_the_map() -> void:
	harness = Harness.new(2)
	var session: ClientSession = harness.join("Stayer", Helpers.SNAIL_GROUND)
	assert_eq(GameServer.get_forced_return(Helpers.SNAIL_GROUND), Helpers.SNAIL_GROUND, "no forcedReturn")
	harness.send(session, ChannelPackets.change_channel(1))
	var changed: Dictionary = Harness.first_op(harness.step(session), Packet.CHANNEL_CHANGED)
	assert_eq(int(changed["map_id"]), Helpers.SNAIL_GROUND)
	assert_eq(session.character.map_id, Helpers.SNAIL_GROUND)
	Helpers.enter(harness, session, Helpers.SNAIL_GROUND)
	assert_eq(session.field.map_id, Helpers.SNAIL_GROUND)


func test_channel_change_refusals() -> void:
	harness = Harness.new(2)
	var session: ClientSession = harness.join("Stuck", Helpers.HENESYS)
	var refused: Array[Dictionary] = [ChannelPackets.channel_change_refused(ChannelPackets.REFUSED)]
	harness.send(session, ChannelPackets.change_channel(0))
	assert_eq(harness.step(session), refused, "the same channel")
	harness.send(session, ChannelPackets.change_channel(2))
	assert_eq(harness.step(session), refused, "no such channel")
	harness.send(session, ChannelPackets.change_channel(-1))
	assert_eq(harness.step(session), refused, "a negative channel")
	session.character.stats.hp = 0
	harness.send(session, ChannelPackets.change_channel(1))
	assert_eq(harness.step(session), refused, "dead")
	assert_eq(session.channel, 0)


func test_channel_change_refused_on_a_no_migrate_map() -> void:
	harness = Harness.new(2)
	var session: ClientSession = harness.join("Farmer", Helpers.PIG_FARM)
	harness.send(session, ChannelPackets.change_channel(1))
	var expected: Array[Dictionary] = [ChannelPackets.channel_change_refused(ChannelPackets.REFUSED_ON_MAP)]
	assert_eq(harness.step(session), expected)
	assert_eq(session.channel, 0)


func test_logout_hands_the_session_back_to_select() -> void:
	var session: ClientSession = harness.join("Leaver", Helpers.EMPTY_HOUSE)
	var other: ClientSession = harness.join("Stayer", Helpers.EMPTY_HOUSE)
	harness.step(session)
	var field: ServerField = session.field
	var character_id: int = session.character.id
	harness.send(session, LoginPackets.logout())
	harness.send(session, LoginPackets.world_list_request())
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(replies, [LoginPackets.go_to_select(GameServer.RELOGIN_TOKEN, -1, 0)] as Array[Dictionary])
	assert_null(session.character)
	assert_null(session.field)
	assert_false(session in harness.server.sessions)
	assert_false(session in field.sessions)
	# What came after the logout stays for the login server.
	assert_eq(Harness.ops(session.take_from_client()), [Packet.WORLD_LIST_REQUEST] as Array[int])
	var to_other: Array[Dictionary] = harness.step(other)
	assert_eq(Harness.first_op(to_other, Packet.USER_LEAVE), UserPackets.user_leave(character_id))
	assert_eq(Harness.with_op(to_other, Packet.MOB_CHANGE_CONTROLLER).size(), 6)


func test_disconnect_leaves_the_field_and_the_server() -> void:
	var session: ClientSession = harness.join("Gone", Helpers.EMPTY_HOUSE)
	var field: ServerField = session.field
	harness.server.disconnect_client(session)
	assert_null(session.character)
	assert_null(session.field)
	assert_false(session in harness.server.sessions)
	assert_true(field.sessions.is_empty())
	for mob: ServerMob in field.mobs.values():
		assert_null(mob.controller, "nobody left to control the mobs")
	# A second disconnect does nothing.
	harness.server.disconnect_client(session)
	assert_null(session.character)


func test_unknown_message_is_ignored_with_a_warning() -> void:
	var session: ClientSession = harness.join("Odd", Helpers.HENESYS)
	harness.send(session, { "op": 424242 })
	assert_eq(harness.step(session), [] as Array[Dictionary])
	assert_not_null(session.character)
