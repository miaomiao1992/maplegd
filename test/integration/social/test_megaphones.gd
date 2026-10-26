## Megaphones (server/server_megaphones.gd, social.md "Megaphones and
## notices"): the channel megaphone, the world-wide super and item
## megaphones (links, the double one), noRemove, and the refusals.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
const MEGAPHONE: int = 5070000
const SUPER: int = 5070001
const ITEM_MEGAPHONE: int = 5070006
## Megaphone with "noRemove".
const KEPT_MEGAPHONE: int = 5070010
const DOUBLE_ITEM: int = 5070016
## Super Megaphone needing level 15.
const SUPER_15: int = 5070011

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


func shout(item_id: int, text: String, whisper: bool = true, count: int = 1) -> Array:
	var slot: int = Social.give(ann, item_id, count)
	return Social.exchange(harness, ann, Packet.megaphone(slot, item_id, text, whisper), everyone())


func lines(messages: Array) -> Array[Dictionary]:
	return Harness.with_op(messages, Packet.MEGAPHONE_LINE)


func test_megaphone_ids() -> void:
	assert_true(ServerMegaphones.is_megaphone(MEGAPHONE))
	assert_true(ServerMegaphones.is_megaphone(SUPER))
	assert_true(ServerMegaphones.is_megaphone(ITEM_MEGAPHONE))
	assert_false(ServerMegaphones.is_megaphone(5070002))
	assert_false(ServerMegaphones.is_megaphone(5080000))


func test_a_megaphone_reaches_its_channel_only() -> void:
	var replies: Array = shout(MEGAPHONE, "  hello channel  ")
	var line: Dictionary = Packet.megaphone_line(
		ServerMegaphones.KIND_MEGAPHONE,
		"Ann : hello channel",
		0,
		false,
	)
	assert_eq(lines(replies[0]), [line])
	assert_eq(lines(replies[1]), [line])
	assert_eq(lines(replies[2]), [] as Array[Dictionary])
	assert_false(ann.character.inventory.has(MEGAPHONE), "used up")
	assert_snapshot("social/megaphone_sender", replies[0])


func test_a_super_megaphone_reaches_the_world_with_the_channel_and_icon() -> void:
	var replies: Array = shout(SUPER, "world!", false)
	var line: Dictionary = Packet.megaphone_line(
		ServerMegaphones.KIND_SUPER,
		"Ann : world!",
		0,
		false,
	)
	for index: int in 3:
		assert_eq(lines(replies[index]), [line])


func test_no_remove_keeps_the_megaphone() -> void:
	var replies: Array = shout(KEPT_MEGAPHONE, "again")
	assert_true(ann.character.inventory.has(KEPT_MEGAPHONE))
	assert_eq(
		Harness.ops(replies[0]),
		[Packet.STAT_CHANGED, Packet.MEGAPHONE_SENT, Packet.MEGAPHONE_LINE],
	)


func test_refusals_only_free_the_client() -> void:
	var refused: Array[Dictionary] = [Packet.stat_changed({ }, true)]
	assert_eq(shout(MEGAPHONE, "   ")[0], refused, "empty")
	assert_eq(shout(MEGAPHONE, "x".repeat(61))[0], refused, "over 60")
	ann.character.stats.level = 9
	# A level change makes its own messages (the growth relay); drop them.
	Social.drain(harness, everyone())
	assert_eq(shout(MEGAPHONE, "hi")[0], refused, "below reqLevel 10")
	ann.character.stats.level = 14
	Social.drain(harness, everyone())
	assert_eq(shout(SUPER_15, "hi")[0], refused, "below reqLevel 15")
	ann.character.stats.level = 30
	Social.drain(harness, everyone())
	var wrong: Array = Social.exchange(
		harness,
		ann,
		Packet.megaphone(29, MEGAPHONE, "hi", true),
		everyone(),
	)
	assert_eq(wrong[0], refused, "empty slot")
	assert_eq(lines(wrong[1]), [] as Array[Dictionary])


func test_sixty_characters_pass() -> void:
	var replies: Array = shout(MEGAPHONE, "y".repeat(60))
	assert_eq(lines(replies[1]).size(), 1)


func test_an_item_megaphone_links_an_item_with_its_data() -> void:
	var stats: Dictionary = { "incSTR": 2 }
	var sword: int = int(ann.character.inventory.add(Social.SWORD, 1, 1, stats).keys()[0])
	var slot: int = Social.give(ann, ITEM_MEGAPHONE)
	var message: Dictionary = Packet.item_megaphone(
		slot,
		ITEM_MEGAPHONE,
		PackedStringArray(["look at this"]),
		[[ItemData.Tab.EQUIP, sword]],
		true,
	)
	var replies: Array = Social.exchange(harness, ann, message, everyone())
	var expected: Dictionary = Packet.item_megaphone_line(
		false,
		[{ "text": "Ann : look at this", "item": { "item_id": Social.SWORD, "data": stats } }],
		0,
		true,
	)
	assert_eq(lines(replies[2]), [expected])


func test_a_double_item_megaphone_sends_two_lines_and_skips_an_empty_second() -> void:
	var slot: int = Social.give(ann, DOUBLE_ITEM)
	var message: Dictionary = Packet.item_megaphone(
		slot,
		DOUBLE_ITEM,
		PackedStringArray(["one", "two", "three"]),
		[[], [ItemData.Tab.ETC, 9]],
		true,
	)
	var shown: Array = lines(Social.exchange(harness, ann, message, everyone())[1])[0]["lines"]
	assert_eq(shown, [{ "text": "Ann : one", "item": { } }, { "text": "Ann : two", "item": { } }])
	message = Packet.item_megaphone(slot, DOUBLE_ITEM, PackedStringArray(["solo"]), [], true)
	shown = lines(Social.exchange(harness, ann, message, everyone())[1])[0]["lines"]
	assert_eq(shown, [{ "text": "Ann : solo", "item": { } }])
	assert_true(bool(lines(Social.exchange(harness, ann, message, everyone())[1])[0]["double"]))
