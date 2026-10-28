## The server helpers other server code calls (wave 1B: 1d1df23 ... ac2dff2):
## the meso cap (ServerCharacter.add_mesos, NpcScript.gain_mesos),
## GameServer.give_item / consume / unlock / leave_field / get_world_sessions,
## saving every session (GameServer.save_sessions, WorldServer.save_all) to a
## temporary SqliteStore, Inventory.count_in / make_item_stats, and the
## injected clock and serials (GameServer.get_unix_time, make_serial).
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
const TMP_DIR: String = "user://gut_tmp/field"
const RED_POTION: int = 2000000
const SWORD: int = 1302000

var harness: Harness
var db_path: String = ""


func before_each() -> void:
	GameServer.unix_time_override = -1.0
	harness = Harness.new(2)


func after_each() -> void:
	GameServer.unix_time_override = -1.0
	if harness.world.store != null:
		harness.world.store.close()
		harness.world.store = null
	if not db_path.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(db_path))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(db_path + "-journal"))
		db_path = ""


func test_add_mesos_refuses_past_the_cap_or_below_zero() -> void:
	var character: ServerCharacter = harness.join("Rich").character
	character.stats.meso = ServerCharacter.MESO_CAP - 10
	assert_true(character.add_mesos(10))
	assert_eq(character.stats.meso, ServerCharacter.MESO_CAP)
	assert_false(character.add_mesos(1), "past the cap")
	assert_eq(character.stats.meso, ServerCharacter.MESO_CAP, "unchanged")
	character.stats.meso = 5
	assert_false(character.add_mesos(-6), "below zero")
	assert_true(character.add_mesos(-5))
	assert_eq(character.stats.meso, 0)


## An NPC script's meso gain is refused past the cap (1B), and only a granted
## gain is sent.
func test_npc_script_gain_mesos_is_capped() -> void:
	var session: ClientSession = harness.join("Quester")
	var script := NpcScript.new()
	script.session = session
	script.server = harness.server
	session.character.stats.meso = ServerCharacter.MESO_CAP - 100
	assert_false(script.gain_mesos(101))
	assert_eq(Harness.take(session), [] as Array[Dictionary])
	assert_true(script.gain_mesos(100))
	assert_eq(
		Harness.take(session),
		[CharacterPackets.stat_changed({ "meso": ServerCharacter.MESO_CAP }), MessagePackets.inc_meso(100)]
		as Array[Dictionary],
		"with the gray chat line",
	)


## An NPC's item exchanges show their gray chat lines: "earned" for what it gives, "has been lost" for what it takes
## (live, the user 2026-10-28).
func test_npc_script_item_exchanges_show_their_lines() -> void:
	var session: ClientSession = harness.join("Trader")
	var script := NpcScript.new()
	script.session = session
	script.server = harness.server
	assert_true(script.give_item(RED_POTION, 3))
	var messages: Array[Dictionary] = Harness.take(session)
	assert_eq(messages[-1], UserEffectPackets.quest_items_effect([[RED_POTION, 3]]))
	assert_true(script.take_item(RED_POTION, 2))
	messages = Harness.take(session)
	assert_eq(messages[-1], UserEffectPackets.quest_items_effect([[RED_POTION, -2]]))
	assert_true(script.gain_mesos(-0))
	assert_eq(Harness.take(session).size(), 1, "no line for nothing")


func test_give_item_adds_and_sends_the_slots() -> void:
	var session: ClientSession = harness.join("Taker")
	var changed: Dictionary = GameServer.give_item(session, RED_POTION, 3)
	assert_false(changed.is_empty())
	assert_eq(session.character.inventory.count_item(RED_POTION), 3)
	assert_eq(
		Harness.take(session),
		[InventoryPackets.inventory_operation(ItemData.Tab.USE, changed)] as Array[Dictionary],
	)
	assert_eq(GameServer.give_item(session, 1, 1), { }, "an unknown item")
	assert_eq(Harness.take(session), [] as Array[Dictionary])


## A new equip gets its template's stats (Inventory.make_item_stats, no
## variance); other items get none.
func test_new_items_get_their_template_stats() -> void:
	var sword: ItemData = Assets.item(SWORD)
	assert_eq(Inventory.make_item_stats(sword), EquipSlots.make_stats(sword.info))
	assert_false(Inventory.make_item_stats(sword).is_empty())
	assert_eq(Inventory.make_item_stats(Assets.item(RED_POTION)), { })
	var session: ClientSession = harness.join("Wielder")
	var changed: Dictionary = GameServer.give_item(session, SWORD, 1)
	var slot: int = int(changed.keys()[0])
	var entry: Array = session.character.inventory.tabs[ItemData.Tab.EQUIP][slot]
	assert_eq(entry[0], SWORD)


func test_consume_takes_from_a_slot_and_sends_what_is_left() -> void:
	var session: ClientSession = harness.join("User")
	var changed: Dictionary = GameServer.give_item(session, RED_POTION, 3)
	var slot: int = int(changed.keys()[0])
	Harness.take(session)
	assert_eq(GameServer.consume(session, ItemData.Tab.USE, slot, 2), [RED_POTION, 2])
	assert_eq(
		Harness.take(session),
		[InventoryPackets.inventory_operation(ItemData.Tab.USE, { slot: [RED_POTION, 1] })] as Array[Dictionary],
	)
	assert_eq(GameServer.consume(session, ItemData.Tab.USE, slot, 5, true), [RED_POTION, 1], "all of it")
	assert_eq(
		Harness.take(session),
		[InventoryPackets.inventory_operation(ItemData.Tab.USE, { slot: [RED_POTION, 0] }, true)] as Array[Dictionary],
	)
	assert_eq(GameServer.consume(session, ItemData.Tab.USE, slot), [], "an empty slot")
	assert_eq(Harness.take(session), [] as Array[Dictionary])


func test_unlock_sends_an_empty_exclusive_stat_change() -> void:
	var session: ClientSession = harness.join("Locked")
	GameServer.unlock(session)
	assert_eq(Harness.take(session), [CharacterPackets.stat_changed({ }, true)] as Array[Dictionary])


func test_leave_field_takes_the_character_out_of_its_map() -> void:
	var session: ClientSession = harness.join("Leaver")
	var field: ServerField = session.field
	assert_has(field.sessions, session)
	harness.server.leave_field(session)
	assert_does_not_have(field.sessions, session)


func test_world_sessions_span_every_channel() -> void:
	var first: ClientSession = harness.join("First")
	var second: ClientSession = harness.join("Second", Harness.HENESYS, null, [], { }, 1)
	var on_channel_0: Array[ClientSession] = harness.world.channels[0].sessions
	assert_eq(on_channel_0, [first] as Array[ClientSession])
	var everyone: Array[ClientSession] = harness.server.get_world_sessions()
	assert_eq(everyone.size(), 2)
	assert_has(everyone, first)
	assert_has(everyone, second)


## Without a store nothing is saved, but every character is gone through;
## with one, each character's record is written.
func test_save_all_saves_every_channel() -> void:
	harness.join("First")
	var second: ClientSession = harness.join("Second", Harness.HENESYS, null, [], { }, 1)
	assert_eq(harness.world.save_all(), 2)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TMP_DIR))
	db_path = "%s/save_all_%d.db" % [TMP_DIR, OS.get_process_id()]
	var store := SqliteStore.new()
	assert_true(store.open(db_path))
	harness.world.store = store
	var record_id: int = store.create_character(0, 0, "Second", { })
	second.character.id = record_id
	second.character.stats.level = 7
	assert_eq(harness.world.channels[1].save_sessions(), 1)
	assert_eq(int(store.get_character(record_id)["level"]), 7)


## The server clock (ac2dff2): the system's Unix time unless a test sets
## unix_time_override; make_serial draws from the generator it's given.
func test_unix_time_override_and_serials() -> void:
	GameServer.unix_time_override = 1793030164.0
	assert_eq(GameServer.get_unix_time(), 1793030164.0)
	GameServer.unix_time_override = -1.0
	assert_almost_eq(GameServer.get_unix_time(), Time.get_unix_time_from_system(), 5.0)
	var one := RandomNumberGenerator.new()
	one.seed = 3
	var two := RandomNumberGenerator.new()
	two.seed = 3
	assert_eq(GameServer.make_serial(one), GameServer.make_serial(two))
	assert_ne(GameServer.make_serial(one), GameServer.make_serial(one))


## Inventory.count_in counts an item in its tab; worn equipment (negative
## slots) only when asked.
func test_count_in_counts_held_and_optionally_worn_items() -> void:
	var tabs: Dictionary = {
		ItemData.Tab.USE: { 1: [RED_POTION, 30], 4: [RED_POTION, 5], 2: [2000001, 9] },
		ItemData.Tab.EQUIP: { 1: [SWORD, 1], -11: [SWORD, 1] },
	}
	assert_eq(Inventory.count_in(tabs, RED_POTION), 35)
	assert_eq(Inventory.count_in(tabs, SWORD), 1)
	assert_eq(Inventory.count_in(tabs, SWORD, true), 2, "the worn one too")
	assert_eq(Inventory.count_in(tabs, 4000000), 0)
