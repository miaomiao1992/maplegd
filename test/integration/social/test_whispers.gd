## Whispers and find across two channels (server/server_whispers.gd,
## social.md "Whispers and find"): delivery with the sender's channel, the
## not-found, blacklist and hidden cases, the receiver's block, and where
## find says a character is.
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
	cid = Social.join_all(harness, ["Cid"], Social.OTHER_MAP, 0, 1)[0]
	Social.drain(harness, everyone())


func everyone() -> Array[ClientSession]:
	return [ann, ben, cid]


func whisper(from: ClientSession, target: String, text: String) -> Array:
	return Social.exchange(harness, from, ChatPackets.whisper(target, text), everyone())


func find(from: ClientSession, target: String) -> Array[Dictionary]:
	return Social.exchange(harness, from, FindPackets.find(target), everyone())[everyone().find(from)]


func test_a_whisper_reaches_the_target_on_the_same_channel() -> void:
	var replies: Array = whisper(ann, "ben", "psst")
	assert_eq(replies[1], [ChatPackets.whisper_in("Ann", 0, "Windia-1", true, "psst", false)])
	assert_eq(replies[0], [ChatPackets.whisper_result("Ben", true)], "the target's own spelling")


func test_a_whisper_crosses_channels() -> void:
	var replies: Array = whisper(cid, "Ann", "from ch2")
	assert_eq(replies[0], [ChatPackets.whisper_in("Cid", 1, "Windia-2", false, "from ch2", false)])
	assert_eq(replies[2], [ChatPackets.whisper_result("Ann", true)])


func test_whispers_are_cut_to_70() -> void:
	var replies: Array = whisper(ann, "Ben", "w".repeat(90))
	assert_eq(str(replies[1][0]["text"]), "w".repeat(70))


func test_missing_self_or_empty_whispers_are_not_found() -> void:
	assert_eq(whisper(ann, "Nobody", "hi")[0], [ChatPackets.whisper_result("Nobody", false)])
	assert_eq(whisper(ann, "Ann", "hi")[0], [ChatPackets.whisper_result("Ann", false)])
	assert_eq(whisper(ann, "Ben", "")[0], [ChatPackets.whisper_result("Ben", false)])


func test_a_blacklisted_sender_gets_the_echo_then_disabled() -> void:
	ServerBuddies.get_social(ben.character)["blacklist"].append({ "name": "Ann", "memo": "" })
	var replies: Array = whisper(ann, "ben", "hi")
	assert_eq(
		replies[0],
		[ChatPackets.whisper_result("Ben", true), ChatPackets.whisper_result("Ben", false, true)],
	)
	assert_eq(replies[1], [] as Array[Dictionary])


func test_a_gm_whispers_past_the_blacklist() -> void:
	var gm: ClientSession = harness.join(
		"Admin",
		Harness.HENESYS,
		Harness.make_stats("Admin", 200, 900),
	)
	Social.drain(harness, everyone())
	ServerBuddies.get_social(ben.character)["blacklist"].append({ "name": "Admin", "memo": "" })
	harness.send(gm, ChatPackets.whisper("Ben", "hello"))
	harness.tick()
	assert_eq(Harness.take(ben), [ChatPackets.whisper_in("Admin", 0, "Windia-1", true, "hello", true)])


func test_appearing_offline_hides_the_target() -> void:
	ServerBuddies.get_social(ben.character)["invisible"] = true
	var replies: Array = whisper(ann, "Ben", "hi")
	assert_eq(replies[0], [ChatPackets.whisper_result("Ben", false)])
	assert_eq(replies[1], [] as Array[Dictionary])


func test_a_receiver_with_whispers_off_tells_the_sender() -> void:
	var replies: Array = Social.exchange(harness, ben, ChatPackets.whisper_block("ann"), everyone())
	assert_eq(replies[0], [ChatPackets.whisper_result("Ben", false, true)])
	assert_eq(
		Social.exchange(harness, ben, ChatPackets.whisper_block("Ben"), everyone())[1],
		[] as Array[Dictionary],
	)


func test_find_names_the_map_on_the_same_channel() -> void:
	assert_eq(find(ann, "BEN"), [FindPackets.find_result("Ben", FindPackets.MAP, Harness.HENESYS, 0)])


func test_find_names_another_channel() -> void:
	assert_eq(find(ann, "cid"), [FindPackets.find_result("Cid", FindPackets.OTHER_CHANNEL, 0, 1)])


func test_find_in_the_cash_shop_or_nowhere() -> void:
	ben.in_cash_shop = true
	assert_eq(find(ann, "Ben"), [FindPackets.find_result("Ben", FindPackets.CASH_SHOP, 0, 0)])
	assert_eq(find(ann, "Ghost"), [FindPackets.find_result("Ghost", FindPackets.NOT_FOUND)])
