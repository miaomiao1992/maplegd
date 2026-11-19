## Forgotten Hollow's NPCs (CW v2.0.0): the shops of Luma, Torin and Nyroth (NiaMeowDB's lists of 2026-11-19),
## Nyroth's Mystery Deco Box, and the two bluebells that carry the character to their twins outside the Hollow.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

const FORGOTTEN_HOLLOW: int = 10006000
const SANCTUARY: int = 10006001
const STORE: int = 10006002
const LUMA: int = 700
const TORIN: int = 709
const NYROTH: int = 707
const FULL_BLUEBELL: int = 705
const BLUEBELL_BUD: int = 706
const SLEEPY_DUNGEON_1: int = 10005050
const NORTH_OF_ELLINIA: int = 10002050
const DECO_BOX: int = 2430001
const HOLLOW_SCROLL_NAME: String = "Return Scroll to Forgotten Hollow"

var harness: Harness


func before_each() -> void:
	seed(23)
	harness = Harness.new()


func _shop_of(map_id: int, npc_id: int) -> Dictionary:
	var session: ClientSession = harness.join("Customer%d" % npc_id, map_id)
	harness.send(session, Helpers.talk(map_id, npc_id))
	return Harness.first_op(harness.step(session), Packet.SHOP_OPEN)


func test_the_hollow_shops_open_with_their_goods() -> void:
	var luma: Array = _shop_of(STORE, LUMA)["goods"]
	assert_eq(luma.size(), 13)
	var names: Array = luma.map(
		func(entry: Dictionary) -> String:
			return Assets.item(int(entry["item_id"])).item_name,
	)
	assert_has(names, HOLLOW_SCROLL_NAME)
	var scroll: Dictionary = luma[names.find(HOLLOW_SCROLL_NAME)]
	assert_eq(scroll["price"], 800)
	var torin: Array = _shop_of(STORE, TORIN)["goods"]
	assert_eq(torin.size(), 30)
	assert_eq(torin[0]["price"], 12000)
	assert_true(
		torin.all(
			func(entry: Dictionary) -> bool:
				return Assets.item(int(entry["item_id"])) != null,
		),
		"every piece is converted",
	)
	var nyroth: Array = _shop_of(SANCTUARY, NYROTH)["goods"]
	assert_eq(nyroth.size(), 1)
	assert_eq([nyroth[0]["item_id"], nyroth[0]["price"]], [DECO_BOX, 5000])


func test_the_deco_box_holds_hollow_furniture() -> void:
	var entry: Dictionary = ScriptItemTable.ITEMS[DECO_BOX]
	assert_eq(entry["kind"], "random")
	var ids: Array = (entry["pool"] as Array).map(
		func(row: Array) -> int:
			return int(row[0]),
	)
	assert_eq(ids, range(3000072, 3000080))
	for item_id: int in ids:
		assert_not_null(Assets.item(item_id), str(item_id))
	assert_eq(ScriptItemTable.ITEMS[2430002]["pool"], ScriptItemTable.ITEMS[2430000]["pool"], "Zelya's Magic Box")


func _ask(npc_id: int) -> ClientSession:
	var session: ClientSession = harness.join("Walker%d" % npc_id, FORGOTTEN_HOLLOW)
	harness.send(session, Helpers.talk(FORGOTTEN_HOLLOW, npc_id))
	var asked: Dictionary = Harness.first_op(harness.step(session), Packet.NPC_DIALOG)
	assert_eq(asked["type"], NpcDialogs.YES_NO)
	assert_string_contains(str(asked["text"]), "Take a closer look?")
	return session


func test_the_bluebell_bud_leads_to_sleepy_dungeon() -> void:
	var session: ClientSession = _ask(BLUEBELL_BUD)
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.YES_NO, NpcDialogs.YES))
	var twin: Vector2i = Helpers.npc_position(SLEEPY_DUNGEON_1, 616)
	var sent: Dictionary = Harness.first_op(harness.step(session), Packet.SET_FIELD)
	assert_eq(sent["map_id"], SLEEPY_DUNGEON_1)
	assert_almost_eq(float(sent["x"]), float(twin.x), 1.0, "at the bud there")
	assert_almost_eq(float(sent["y"]), float(twin.y), 16.0)


func test_the_full_bluebell_leads_north_of_ellinia_and_no_stays() -> void:
	var session: ClientSession = _ask(FULL_BLUEBELL)
	harness.send(session, NpcPackets.npc_dialog_reply(NpcDialogs.YES_NO, NpcDialogs.YES))
	var twin: Vector2i = Helpers.npc_position(NORTH_OF_ELLINIA, 321)
	var sent: Dictionary = Harness.first_op(harness.step(session), Packet.SET_FIELD)
	assert_eq(sent["map_id"], NORTH_OF_ELLINIA)
	assert_almost_eq(float(sent["x"]), float(twin.x), 1.0)
	var staying: ClientSession = _ask(BLUEBELL_BUD)
	harness.send(staying, NpcPackets.npc_dialog_reply(NpcDialogs.YES_NO, NpcDialogs.NO))
	assert_eq(Harness.with_op(harness.step(staying), Packet.SET_FIELD), [] as Array[Dictionary])
