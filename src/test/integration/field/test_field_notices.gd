## Character info and fame (server_fame.gd), reports (server_reports.gd), megaphones
## (server_megaphones.gd) and item weather (server_weather.gd).
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

const MEGAPHONE: int = 5070000
## Snow weather (Map/MapHelper.img/weather/snow).
const SNOW: int = 5120000

var harness: Harness


func before_each() -> void:
	seed(29)
	harness = Harness.new(2)


func test_character_info_of_someone_on_the_map() -> void:
	var equipment: Array[int] = [1302000]
	var target: ClientSession = harness.join(
		"Shown",
		Helpers.HENESYS,
		Helpers.make_stats("Shown", 12),
		equipment,
	)
	var asker: ClientSession = harness.join("Asker", Helpers.HENESYS)
	harness.step(target)
	harness.send(asker, FamePackets.character_info_request(target.character.id, true))
	var replies: Array[Dictionary] = harness.step(asker)
	assert_eq(Harness.ops(replies), [Packet.CHARACTER_INFO] as Array[int])
	var info: Dictionary = replies[0].duplicate()
	assert_eq(info["name"], "Shown")
	assert_eq(int(info["level"]), 12)
	assert_true(bool(info["show_pet"]))
	info.erase("character_id")
	assert_snapshot("field/notices_character_info", info)


func test_character_info_of_someone_elsewhere_is_ignored() -> void:
	var target: ClientSession = harness.join("Away", Helpers.EMPTY_HOUSE)
	var asker: ClientSession = harness.join("Asker", Helpers.HENESYS)
	harness.send(asker, FamePackets.character_info_request(target.character.id))
	assert_eq(harness.step(asker), [] as Array[Dictionary])


func test_fame_raises_the_target_once_a_day() -> void:
	var giver: ClientSession = harness.join(
		"Giver",
		Helpers.HENESYS,
		Helpers.make_stats("Giver", 15),
	)
	var taker: ClientSession = harness.join("Taker", Helpers.HENESYS)
	harness.step(giver)
	Harness.take(taker)
	harness.send(giver, FamePackets.fame(taker.character.id, true))
	var replies: Array[Dictionary] = harness.step(giver)
	var given: Dictionary = FamePackets.fame_result(
		FamePackets.RESULT_GIVEN,
		"Taker",
		true,
		1,
		taker.character.id,
	)
	assert_eq(replies, [given] as Array[Dictionary])
	assert_eq(taker.character.stats.fame, 1)
	var received: Array[Dictionary] = [
		CharacterPackets.stat_changed({ "fame": 1 }),
		FamePackets.fame_result(FamePackets.RESULT_RECEIVED, "Giver", true),
	]
	assert_eq(Harness.take(taker), received)
	var other: ClientSession = harness.join("Other", Helpers.HENESYS)
	Harness.take(giver)
	harness.send(giver, FamePackets.fame(other.character.id, false))
	assert_eq(
		harness.step(giver),
		[FamePackets.fame_result(FamePackets.RESULT_TODAY)] as Array[Dictionary],
	)
	assert_eq(other.character.stats.fame, 0)


func test_fame_refusals() -> void:
	var low: ClientSession = harness.join("Low", Helpers.HENESYS, Helpers.make_stats("Low", 9))
	var target: ClientSession = harness.join("Target", Helpers.HENESYS)
	Harness.take(low)
	harness.send(low, FamePackets.fame(target.character.id, true))
	assert_eq(
		harness.step(low),
		[FamePackets.fame_result(FamePackets.RESULT_LOW_LEVEL)] as Array[Dictionary],
	)
	harness.send(low, FamePackets.fame(low.character.id, true))
	assert_eq(
		harness.step(low),
		[FamePackets.fame_result(FamePackets.RESULT_BAD_NAME)] as Array[Dictionary],
		"self",
	)
	harness.send(low, FamePackets.fame(424242, true))
	assert_eq(
		harness.step(low),
		[FamePackets.fame_result(FamePackets.RESULT_BAD_NAME)] as Array[Dictionary],
	)


func test_fame_for_the_same_target_waits_a_month() -> void:
	var giver: ClientSession = harness.join(
		"Giver",
		Helpers.HENESYS,
		Helpers.make_stats("Giver", 15),
	)
	var taker: ClientSession = harness.join("Taker", Helpers.HENESYS)
	harness.send(giver, FamePackets.fame(taker.character.id, true))
	harness.step(giver)
	# A new day, the same target.
	ServerBuddies.get_social(giver.character)["fame_day"] = "2000-01-01"
	harness.send(giver, FamePackets.fame(taker.character.id, true))
	var expected: Array[Dictionary] = [FamePackets.fame_result(FamePackets.RESULT_THIS_MONTH)]
	assert_eq(harness.step(giver), expected)
	assert_eq(taker.character.stats.fame, 1)


func test_report_counts_against_the_daily_limit() -> void:
	var reporter: ClientSession = harness.join("Reporter", Helpers.HENESYS)
	harness.join("Spammer", Helpers.EMPTY_HOUSE)
	var records: Array = [{ "sender": "Spammer", "text": "buy mesos", "kind": 0 }]
	harness.send(reporter, ReportPackets.report(1, "spammer", "spam", records))
	var replies: Array[Dictionary] = harness.step(reporter)
	assert_eq(
		replies,
		[ReportPackets.report_result(ReportPackets.SUCCESS, ServerReports.DAILY_LIMIT, 1)]
		as Array[Dictionary],
	)
	assert_eq(harness.server.reports.get_used(reporter), 1)


func test_report_refusals() -> void:
	var reporter: ClientSession = harness.join("Reporter", Helpers.HENESYS)
	harness.join("Elsewhere", Helpers.HENESYS, null, [], { }, 1)
	var cases: Array = [
		[ReportPackets.report(2, "Elsewhere", "", []), ReportPackets.TRY_LATER, "an unknown reason"],
		[ReportPackets.report(1, "", "", []), ReportPackets.TRY_LATER, "no name"],
		[ReportPackets.report(1, "reporter", "", []), ReportPackets.SELF, "self"],
		[ReportPackets.report(1, "Nobody", "", []), ReportPackets.CHECK_NAME, "offline"],
		[ReportPackets.report(1, "Elsewhere", "", []), ReportPackets.OTHER_CHANNEL, "another channel"],
	]
	for entry: Array in cases:
		harness.send(reporter, entry[0])
		assert_eq(
			harness.step(reporter),
			[ReportPackets.report_result(int(entry[1]))] as Array[Dictionary],
			entry[2],
		)
	reporter.account_data[ServerReports.DAY_KEY] = Time.get_date_string_from_system(true)
	reporter.account_data[ServerReports.USED_KEY] = ServerReports.DAILY_LIMIT
	harness.join("Target", Helpers.HENESYS)
	Harness.take(reporter)
	harness.send(reporter, ReportPackets.report(1, "Target", "", []))
	var limit: Dictionary = ReportPackets.report_result(
		ReportPackets.LIMIT,
		ServerReports.DAILY_LIMIT,
		ServerReports.DAILY_LIMIT,
	)
	assert_eq(harness.step(reporter), [limit] as Array[Dictionary])


func test_megaphone_reaches_the_channel_only() -> void:
	assert_not_null(Assets.item(MEGAPHONE))
	var stats: CharacterStats = Helpers.make_stats("Shouter", 10)
	var shouter: ClientSession = harness.join(
		"Shouter",
		Helpers.HENESYS,
		stats,
		[],
		{ MEGAPHONE: 2 },
	)
	var near: ClientSession = harness.join("Near", Helpers.EMPTY_HOUSE)
	var far: ClientSession = harness.join("Far", Helpers.HENESYS, null, [], { }, 1)
	harness.step(shouter)
	Harness.take(near)
	Harness.take(far)
	harness.send(shouter, ChatPackets.megaphone(1, MEGAPHONE, "hello all", false))
	var replies: Array[Dictionary] = harness.step(shouter)
	var line: Dictionary = ChatPackets.megaphone_line(
		Megaphones.KIND_MEGAPHONE,
		"Shouter : hello all",
		0,
		false,
	)
	var expected: Array[Dictionary] = [
		InventoryPackets.inventory_operation(ItemData.Tab.CASH, { 1: [MEGAPHONE, 1] }, true),
		ChatPackets.megaphone_sent(),
		line,
	]
	assert_eq(replies, expected)
	assert_eq(Harness.take(near), [line] as Array[Dictionary])
	assert_eq(Harness.take(far), [] as Array[Dictionary])


func test_megaphone_refusals() -> void:
	var stats: CharacterStats = Helpers.make_stats("Quiet", 10)
	var session: ClientSession = harness.join("Quiet", Helpers.HENESYS, stats, [], { MEGAPHONE: 1 })
	var refused: Array[Dictionary] = [CharacterPackets.stat_changed({ }, true)]
	harness.send(session, ChatPackets.megaphone(1, MEGAPHONE, "   ", false))
	assert_eq(harness.step(session), refused, "empty text")
	harness.send(
		session,
		ChatPackets.megaphone(1, MEGAPHONE, "x".repeat(Megaphones.MAX_LENGTH + 1), false),
	)
	assert_eq(harness.step(session), refused, "too long")
	harness.send(session, ChatPackets.megaphone(2, MEGAPHONE, "hi", false))
	assert_eq(harness.step(session), refused, "an empty slot")
	assert_eq(session.character.inventory.count_item(MEGAPHONE), 1)


func test_weather_runs_on_the_map_for_30_seconds() -> void:
	var session: ClientSession = harness.join("Snowy", Helpers.HENESYS, null, [], { SNOW: 1 })
	var watcher: ClientSession = harness.join("Watcher", Helpers.HENESYS)
	harness.step(session)
	Harness.take(watcher)
	harness.send(session, InventoryPackets.weather_use(1, SNOW, "let it snow"))
	var replies: Array[Dictionary] = harness.step(session)
	var shown: Dictionary = InventoryPackets.weather(SNOW, "Snowy", "let it snow", WeatherItems.DURATION_S)
	var expected: Array[Dictionary] = [
		InventoryPackets.inventory_operation(ItemData.Tab.CASH, { 1: [SNOW, 0] }, true),
		shown,
	]
	assert_eq(replies, expected)
	assert_eq(Harness.take(watcher), [shown] as Array[Dictionary])
	# A newcomer gets the weather with what is left of it.
	harness.tick(10000)
	var late: ClientSession = Helpers.connect_to(harness, "Late")
	var entry: Array[Dictionary] = Helpers.enter(harness, late, Helpers.HENESYS)
	assert_eq(int(Harness.first_op(entry, Packet.WEATHER)["seconds"]), 19)
	harness.tick(WeatherItems.DURATION_S * 1000)
	assert_true(InventoryPackets.weather(0) in Harness.take(watcher), "it ends for everyone")
	assert_true(session.field.weather.is_empty())


func test_weather_refusals() -> void:
	var session: ClientSession = harness.join("Dry", Helpers.HENESYS, null, [], { SNOW: 1 })
	var refused: Array[Dictionary] = [CharacterPackets.stat_changed({ }, true)]
	harness.send(session, InventoryPackets.weather_use(1, SNOW, ""))
	assert_eq(harness.step(session), refused, "no text")
	harness.send(session, InventoryPackets.weather_use(1, SNOW, "x".repeat(WeatherItems.MAX_LENGTH + 1)))
	assert_eq(harness.step(session), refused, "too long")
	harness.send(session, InventoryPackets.weather_use(1, MEGAPHONE, "hi"))
	assert_eq(harness.step(session), refused, "not a weather item")
	assert_eq(session.character.inventory.count_item(SNOW), 1)
