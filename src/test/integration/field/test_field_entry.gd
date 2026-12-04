## Entering fields (game_server.gd ENTER_FIELD, set_field), what the server sends on entry, other
## players entering and leaving, map clocks and time limits, and unloading empty fields.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

var harness: Harness


func before_each() -> void:
	seed(7)
	harness = Harness.new()


func test_first_stage_sends_the_whole_character() -> void:
	var session: ClientSession = Helpers.connect_to(harness, "First")
	var replies: Array[Dictionary] = Helpers.enter(harness, session, Helpers.HENESYS)
	assert_eq(session.field.map_id, Helpers.HENESYS)
	assert_eq(session.character.map_id, Helpers.HENESYS)
	assert_eq(session.pending_map_id, -1)
	var kept: Array[Dictionary] = Helpers.without_wall_clock(replies)
	assert_snapshot("field/entry_first_stage_ops", Harness.ops(kept))
	var data: Dictionary = Harness.first_op(replies, Packet.CHARACTER_DATA)
	assert_eq(data["stats"]["character_name"], "First")
	assert_eq(int(data["channel"]), 0)
	assert_false(Harness.first_op(replies, Packet.KEY_MAP).is_empty(), "key map on the first stage")
	assert_false(Harness.first_op(replies, Packet.WORLD_LIST).is_empty(), "channel list")
	assert_false(Harness.first_op(replies, Packet.QUEST_RECORDS).is_empty(), "quest records")
	# One inventory operation per tab, after the slot counts.
	assert_eq(Harness.with_op(replies, Packet.INVENTORY_OPERATION).size(), ItemData.Tab.size())


func test_first_stage_stat_change_lists_the_growth_stats() -> void:
	var session: ClientSession = Helpers.connect_to(harness, "Stats")
	var replies: Array[Dictionary] = Helpers.enter(harness, session, Helpers.HENESYS)
	var changed: Dictionary = Harness.first_op(replies, Packet.STAT_CHANGED)
	assert_snapshot("field/entry_stat_change", changed)
	assert_false(bool(changed["exclusive"]))
	assert_eq(int(changed["stats"]["hp"]), 50, "a new beginner starts at full HP")


func test_later_stage_skips_character_data_and_key_map() -> void:
	var session: ClientSession = harness.join("Later", Helpers.HENESYS)
	harness.server.set_field(session, Helpers.EMPTY_HOUSE)
	assert_eq(session.pending_map_id, Helpers.EMPTY_HOUSE)
	harness.step(session)
	var replies: Array[Dictionary] = Helpers.enter(harness, session, Helpers.EMPTY_HOUSE)
	assert_eq(session.field.map_id, Helpers.EMPTY_HOUSE)
	assert_eq(session.pending_map_id, -1)
	assert_true(Harness.first_op(replies, Packet.CHARACTER_DATA).is_empty())
	assert_true(Harness.first_op(replies, Packet.KEY_MAP).is_empty())
	assert_true(Harness.first_op(replies, Packet.WORLD_LIST).is_empty())
	assert_true(Harness.first_op(replies, Packet.QUEST_RECORDS).is_empty())
	assert_snapshot("field/entry_later_stage_ops", Harness.ops(Helpers.without_wall_clock(replies)))


func test_enter_field_ignored_for_a_map_the_server_did_not_send() -> void:
	var session: ClientSession = harness.join("Sneaky", Helpers.HENESYS)
	var replies: Array[Dictionary] = Helpers.enter(harness, session, Helpers.EMPTY_HOUSE)
	assert_eq(replies, [] as Array[Dictionary])
	assert_eq(session.field.map_id, Helpers.HENESYS)
	assert_false(harness.server.fields.has(Helpers.EMPTY_HOUSE))


func test_set_field_sends_the_map_and_portal_and_stands_up() -> void:
	var session: ClientSession = harness.join("Mover", Helpers.HENESYS)
	session.character.chair_id = 3010000
	session.character.seat_id = 2
	harness.server.set_field(session, Helpers.EMPTY_HOUSE, "out00")
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(replies, [TransferPackets.set_field(Helpers.EMPTY_HOUSE, "out00")] as Array[Dictionary])
	assert_eq(session.character.chair_id, 0)
	assert_eq(session.character.seat_id, -1)
	# Still in the old map until the client enters the new one.
	assert_eq(session.field.map_id, Helpers.HENESYS)


func test_saved_map_redirects_the_first_stage() -> void:
	var session: ClientSession = Helpers.connect_to(harness, "Saved")
	session.character.map_id = Helpers.EMPTY_HOUSE
	var replies: Array[Dictionary] = Helpers.enter(harness, session, Helpers.HENESYS)
	assert_eq(replies, [TransferPackets.set_field(Helpers.EMPTY_HOUSE, "")] as Array[Dictionary])
	assert_null(session.field)
	assert_eq(session.pending_map_id, Helpers.EMPTY_HOUSE)
	Helpers.enter(harness, session, Helpers.EMPTY_HOUSE)
	assert_eq(session.field.map_id, Helpers.EMPTY_HOUSE)


func test_saved_map_that_does_not_exist_is_ignored() -> void:
	var session: ClientSession = Helpers.connect_to(harness, "Ghost")
	session.character.map_id = 123456789
	Helpers.enter(harness, session, Helpers.HENESYS)
	assert_eq(session.field.map_id, Helpers.HENESYS)


func test_entering_a_mob_map_spawns_and_assigns_its_mobs() -> void:
	var session: ClientSession = Helpers.connect_to(harness, "Hunter")
	var replies: Array[Dictionary] = Helpers.enter(harness, session, Helpers.EMPTY_HOUSE)
	var mobs: Array[Dictionary] = Harness.with_op(replies, Packet.MOB_ENTER_FIELD)
	var controls: Array[Dictionary] = Harness.with_op(replies, Packet.MOB_CHANGE_CONTROLLER)
	# Its six ordinary points, all within its capacity.
	assert_eq(mobs.size(), 6)
	assert_eq(controls.size(), 6)
	assert_eq(session.field.mobs.size(), 6)
	for message: Dictionary in mobs:
		assert_eq(int(message["template_id"]), Helpers.MOB_EMPTY_HOUSE)
		assert_eq(int(message["hp"]), 142)
		assert_eq(int(message["appear_type"]), MobPackets.APPEAR_NORMAL)
	for message: Dictionary in controls:
		assert_eq(int(message["level"]), MobPackets.CONTROL)
	for mob: ServerMob in session.field.mobs.values():
		assert_eq(mob.controller, session)
	assert_snapshot("field/entry_mob_messages", mobs + controls)


func test_second_character_is_told_about_the_first_and_the_mobs() -> void:
	var first: ClientSession = harness.join("Alpha", Helpers.EMPTY_HOUSE)
	var second: ClientSession = Helpers.connect_to(harness, "Beta")
	var replies: Array[Dictionary] = Helpers.enter(harness, second, Helpers.EMPTY_HOUSE)
	var entered: Array[Dictionary] = Harness.with_op(replies, Packet.USER_ENTER)
	assert_eq(entered.size(), 1)
	assert_eq(entered[0]["name"], "Alpha")
	assert_eq(Harness.with_op(replies, Packet.MOB_ENTER_FIELD).size(), 6)
	# The mobs stay with the first character; no new spawns for the second one's arrival.
	assert_eq(Harness.with_op(replies, Packet.MOB_CHANGE_CONTROLLER).size(), 0)
	var to_first: Array[Dictionary] = harness.step(first)
	assert_eq(Harness.ops(to_first), [Packet.USER_ENTER] as Array[int])
	assert_eq(to_first[0]["name"], "Beta")
	# Character ids are world-wide counters: left out.
	var shown: Dictionary = to_first[0].duplicate()
	shown.erase("character_id")
	assert_snapshot("field/entry_user_info", shown)


func test_leaving_tells_the_others_and_hands_over_the_mobs() -> void:
	var first: ClientSession = harness.join("Alpha", Helpers.EMPTY_HOUSE)
	var second: ClientSession = harness.join("Beta", Helpers.EMPTY_HOUSE)
	harness.step(first)
	harness.server.set_field(first, Helpers.HENESYS)
	harness.step(first)
	Helpers.enter(harness, first, Helpers.HENESYS)
	var to_second: Array[Dictionary] = harness.step(second)
	assert_eq(int(to_second[0]["op"]), Packet.USER_LEAVE)
	assert_eq(int(to_second[0]["character_id"]), first.character.id)
	var controls: Array[Dictionary] = Harness.with_op(to_second, Packet.MOB_CHANGE_CONTROLLER)
	assert_eq(controls.size(), 6)
	for mob: ServerMob in second.field.mobs.values():
		assert_eq(mob.controller, second)


func test_empty_field_unloads_after_the_keep_time() -> void:
	var session: ClientSession = harness.join("Visitor", Helpers.EMPTY_HOUSE)
	harness.server.set_field(session, Helpers.HENESYS)
	harness.step(session)
	Helpers.enter(harness, session, Helpers.HENESYS)
	assert_true(harness.server.fields.has(Helpers.EMPTY_HOUSE))
	harness.tick(GameServer.EMPTY_FIELD_KEEP_MS - 100)
	assert_true(harness.server.fields.has(Helpers.EMPTY_HOUSE), "kept for a quick return")
	harness.tick(200)
	assert_false(harness.server.fields.has(Helpers.EMPTY_HOUSE))
	# No timed points on the map: nothing to keep.
	assert_eq(harness.server.spawn_timers.get(Helpers.EMPTY_HOUSE), { })


func test_returning_before_unload_keeps_the_field() -> void:
	var session: ClientSession = harness.join("Back", Helpers.EMPTY_HOUSE)
	var field: ServerField = session.field
	harness.server.set_field(session, Helpers.HENESYS)
	harness.step(session)
	Helpers.enter(harness, session, Helpers.HENESYS)
	harness.tick(1000)
	harness.server.set_field(session, Helpers.EMPTY_HOUSE)
	harness.step(session)
	Helpers.enter(harness, session, Helpers.EMPTY_HOUSE)
	assert_same(session.field, field)
	harness.tick(GameServer.EMPTY_FIELD_KEEP_MS)
	assert_true(harness.server.fields.has(Helpers.EMPTY_HOUSE), "a field with someone in it stays")


func test_time_limit_map_starts_a_timer_and_sends_back() -> void:
	var session: ClientSession = Helpers.connect_to(harness, "Timed")
	var replies: Array[Dictionary] = Helpers.enter(harness, session, Helpers.SUBWAY_DEPOT)
	assert_eq(Harness.first_op(replies, Packet.CLOCK), ClockPackets.clock_timer(5940))
	assert_eq(session.time_limit_end_ms, harness.server.now_ms + 5940 * 1000)
	harness.tick(5940 * 1000 - 100)
	assert_eq(session.pending_map_id, -1)
	var sent: Array[Dictionary] = harness.step(session, 100)
	assert_eq(Harness.first_op(sent, Packet.SET_FIELD), TransferPackets.set_field(Helpers.KERNING, ""))
	assert_eq(session.time_limit_end_ms, 0)


func test_clock_map_sends_the_time_of_day() -> void:
	var session: ClientSession = Helpers.connect_to(harness, "Clock")
	var replies: Array[Dictionary] = Helpers.enter(harness, session, Helpers.ELLINIA_STATION)
	var clock: Dictionary = Harness.first_op(replies, Packet.CLOCK)
	assert_eq(int(clock["type"]), ClockPackets.TIME_OF_DAY)
	assert_eq(session.time_limit_end_ms, 0)


func test_town_without_clock_sends_none() -> void:
	var session: ClientSession = Helpers.connect_to(harness, "NoClock")
	var replies: Array[Dictionary] = Helpers.enter(harness, session, Helpers.HENESYS)
	assert_true(Harness.first_op(replies, Packet.CLOCK).is_empty())


func test_buffs_are_sent_only_on_the_first_stage() -> void:
	var session: ClientSession = Helpers.connect_to(harness, "Buffed")
	session.character.stats.temporary.set_stat(TemporaryStats.SPEED, 10, 1001, 60000)
	var first: Array[Dictionary] = Helpers.enter(harness, session, Helpers.HENESYS)
	var buffs: Dictionary = Harness.first_op(first, Packet.TEMPORARY_STAT_SET)
	assert_false(buffs.is_empty())
	assert_eq(buffs["regular"][TemporaryStats.SPEED][0], 10)
	harness.server.set_field(session, Helpers.EMPTY_HOUSE)
	harness.step(session)
	var later: Array[Dictionary] = Helpers.enter(harness, session, Helpers.EMPTY_HOUSE)
	assert_true(Harness.first_op(later, Packet.TEMPORARY_STAT_SET).is_empty())


## A character reported below the map is put back on the nearest spawn point, and the one who fell is told to
## bring the map back behind a fade; the others only see the move.
func test_falling_below_the_map_lands_on_the_nearest_spawn_behind_a_fade() -> void:
	var faller: ClientSession = harness.join("Faller", Helpers.HENESYS)
	var watcher: ClientSession = harness.join("Watcher", Helpers.HENESYS)
	harness.step(faller)
	Harness.take(watcher)
	var field: ServerField = faller.field
	var element := MovePath.Element.new()
	element.x = faller.character.x
	element.y = field.space.bottom + ServerField.FALL_MARGIN + 100
	var path: Array = [element.to_array()]
	harness.send(faller, UserPackets.user_move(path))
	harness.tick()
	var spawn: PortalData = ServerField.find_nearest_spawn(field.data, Vector2i(element.x, element.y))
	assert_not_null(spawn)
	assert_eq(
		Harness.take(faller),
		[TransferPackets.position_teleport(spawn.x, spawn.y, true)] as Array[Dictionary],
		"moved behind the fade",
	)
	assert_eq(faller.character.x, spawn.x, "and the server has it there")
	assert_eq(faller.character.y, spawn.y)
	assert_eq(
		Harness.with_op(Harness.take(watcher), Packet.POSITION_TELEPORT),
		[] as Array[Dictionary],
		"nobody else fades",
	)


func test_user_move_updates_position_and_relays_the_path() -> void:
	var first: ClientSession = harness.join("Walker", Helpers.HENESYS)
	var second: ClientSession = harness.join("Watcher", Helpers.HENESYS)
	harness.step(first)
	var element := MovePath.Element.new()
	element.x = 120
	element.y = 210
	element.action = 3
	element.foothold = 7
	var path: Array = [element.to_array()]
	harness.send(first, UserPackets.user_move(path))
	harness.tick()
	assert_eq(first.character.x, 120)
	assert_eq(first.character.y, 210)
	assert_eq(first.character.action, 3)
	assert_eq(first.character.foothold, 7)
	var relayed: Array[Dictionary] = Harness.take(second)
	assert_eq(relayed, [UserPackets.user_moved(first.character.id, path)] as Array[Dictionary])
	assert_eq(Harness.take(first), [] as Array[Dictionary], "the mover gets no echo")


func test_emotion_relays_to_the_others_only_in_range() -> void:
	var first: ClientSession = harness.join("Face", Helpers.HENESYS)
	var second: ClientSession = harness.join("Seer", Helpers.HENESYS)
	harness.step(first)
	harness.send(first, UserPackets.emotion(3, 5000))
	harness.send(first, UserPackets.emotion(0, 5000))
	harness.send(first, UserPackets.emotion(UserPackets.MAX_EXPRESSION + 1, 5000))
	harness.tick()
	assert_eq(
		Harness.take(second),
		[UserPackets.user_emotion(first.character.id, 3, 5000)] as Array[Dictionary],
	)


func test_chat_reaches_everyone_cut_to_the_limit() -> void:
	var first: ClientSession = harness.join("Talker", Helpers.HENESYS)
	var second: ClientSession = harness.join("Hearer", Helpers.HENESYS)
	harness.step(first)
	var long_line: String = "a".repeat(80)
	harness.send(first, ChatPackets.chat(long_line))
	harness.send(first, ChatPackets.chat("   "))
	harness.send(first, ChatPackets.chat("café"))
	harness.tick()
	var expected: Dictionary = ChatPackets.user_chat(
		first.character.id,
		"Talker",
		false,
		"a".repeat(ServerField.CHAT_MAX_LENGTH),
		ChatPackets.LOG | ChatPackets.BALLOON,
	)
	assert_eq(Harness.take(first), [expected] as Array[Dictionary])
	assert_eq(Harness.take(second), [expected] as Array[Dictionary])


func test_teleport_report_moves_the_character_between_known_portals() -> void:
	var session: ClientSession = harness.join("Porter", Helpers.EMPTY_HOUSE)
	var data: MapData = Assets.map(Helpers.EMPTY_HOUSE)
	var from: PortalData = data.find_portal("up00")
	var to: PortalData = data.find_portal("out00")
	harness.send(session, TransferPackets.teleport_report(from, to, false))
	harness.tick()
	assert_eq(session.character.x, to.x)
	assert_eq(session.character.y, to.y)
	var unknown := PortalData.new()
	unknown.portal_name = "nowhere"
	unknown.x = 9999
	harness.send(session, TransferPackets.teleport_report(from, unknown, false))
	harness.tick()
	assert_eq(session.character.x, to.x, "an unknown portal is ignored")
