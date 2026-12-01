## Smaller field services: reactors and their loot (server_field.gd), effect items
## (server_effect_items.gd), the pet potion setting, Portable Storage refusals, ship requests and
## the debug mob spawn.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

## Rainbow Street's field west of Amherst: 5 reactors.
const REACTOR_MAP: int = 1000
const EFFECT_ITEM: int = 5010006

var harness: Harness


func before_each() -> void:
	seed(43)
	harness = Harness.new()


func test_reactors_are_shown_on_entry() -> void:
	var session: ClientSession = Helpers.connect_to(harness, "Viewer")
	var replies: Array[Dictionary] = Helpers.enter(harness, session, REACTOR_MAP)
	var reactors: Array[Dictionary] = Harness.with_op(replies, Packet.REACTOR_ENTER)
	assert_eq(reactors.size(), 5)
	assert_eq(session.field.reactors.size(), 5)
	assert_snapshot("field/misc_reactor_entries", reactors)


func test_hitting_a_reactor_until_it_breaks() -> void:
	var session: ClientSession = harness.join("Breaker", REACTOR_MAP)
	harness.tick(5000)
	Harness.take(session)
	var reactor: Dictionary = session.field.reactors[1]
	var trail: Array = []
	for index: int in 10:
		harness.send(session, ReactorPackets.reactor_hit(1, 0, 0, 0))
		var replies: Array[Dictionary] = harness.step(session, 1000)
		trail.append(Harness.ops(replies))
		if not reactor["alive"]:
			break
	assert_false(reactor["alive"], "it breaks within 10 hits")
	assert_snapshot("field/misc_reactor_break_ops", trail)
	var loot: Array = []
	for drop: ServerDrop in session.field.drops.values():
		loot.append([drop.item_id, drop.meso, drop.source_id, drop.own_type])
	assert_snapshot("field/misc_reactor_loot_seeded", loot)


func test_reactor_hit_before_it_fades_in_is_ignored() -> void:
	var session: ClientSession = harness.join("Hasty", REACTOR_MAP)
	var reactor: Dictionary = session.field.reactors[1]
	reactor["entered_ms"] = harness.server.now_ms
	harness.send(session, ReactorPackets.reactor_hit(1, 0, 0, 0))
	assert_eq(harness.step(session), [] as Array[Dictionary])
	assert_eq(int(reactor["state"]), 0)


func test_effect_item_turns_on_and_off() -> void:
	var session: ClientSession = harness.join(
		"Shiny",
		Helpers.HENESYS,
		null,
		[],
		{ EFFECT_ITEM: 1 },
	)
	var watcher: ClientSession = harness.join("Watcher", Helpers.HENESYS)
	harness.step(session)
	Harness.take(watcher)
	harness.send(session, InventoryPackets.effect_item_use(EFFECT_ITEM, 1))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(session.character.effect_item, EFFECT_ITEM)
	assert_eq(int(replies[0]["quest_id"]), EffectItems.RECORD)
	assert_snapshot("field/misc_effect_item_on", replies)
	assert_eq(
		Harness.take(watcher),
		[InventoryPackets.effect_item(session.character.id, EFFECT_ITEM)] as Array[Dictionary],
	)
	harness.send(session, InventoryPackets.effect_item_use(0, 0))
	replies = harness.step(session)
	assert_eq(replies, [QuestPackets.quest_ex(EffectItems.RECORD, "")] as Array[Dictionary])
	assert_eq(session.character.effect_item, 0)


func test_effect_item_not_held_turns_it_off() -> void:
	var session: ClientSession = harness.join("Without", Helpers.HENESYS)
	harness.send(session, InventoryPackets.effect_item_use(EFFECT_ITEM, 1))
	assert_eq(harness.step(session), [QuestPackets.quest_ex(EffectItems.RECORD, "")] as Array[Dictionary])
	assert_eq(session.character.effect_item, 0)


func test_saved_effect_item_comes_back_on_entry() -> void:
	var session: ClientSession = Helpers.connect_to(harness, "Saved", null, [], { EFFECT_ITEM: 1 })
	session.character.quests.ex[EffectItems.RECORD] = QuestRecords.format_ex(
		{ EffectItems.KEY: EFFECT_ITEM }
	)
	var replies: Array[Dictionary] = Helpers.enter(harness, session, Helpers.HENESYS)
	assert_true(InventoryPackets.effect_item(session.character.id, EFFECT_ITEM) in replies)
	assert_eq(session.character.effect_item, EFFECT_ITEM)


func test_pet_potion_setting() -> void:
	var session: ClientSession = harness.join("Owner", Helpers.HENESYS)
	var potions: Array[int] = session.character.key_settings.pet_potions
	harness.send(session, PetPackets.set_pet_potion(0, 2000000))
	harness.send(session, PetPackets.set_pet_potion(1, 2000003))
	harness.step(session)
	assert_eq(potions, [2000000, 2000003] as Array[int])
	harness.send(session, PetPackets.set_pet_potion(0, 2000003))
	harness.send(session, PetPackets.set_pet_potion(0, 1302000))
	harness.send(session, PetPackets.set_pet_potion(2, 2000000))
	harness.step(session)
	assert_eq(
		potions,
		[2000000, 2000003] as Array[int],
		"an MP potion, a sword and a bad kind are refused",
	)
	harness.send(session, PetPackets.set_pet_potion(1, 0))
	harness.step(session)
	assert_eq(potions, [2000000, 0] as Array[int])


func test_pet_pouch_needs_a_pet() -> void:
	var session: ClientSession = harness.join("Petless", Helpers.HENESYS, null, [], { 2000000: 3 })
	harness.send(session, PetPackets.pet(Pets.Action.POTION, { "slot": 1, "item_id": 2000000 }))
	assert_eq(harness.step(session), [CharacterPackets.stat_changed({ }, true)] as Array[Dictionary])
	assert_eq(session.character.inventory.count_item(2000000), 3)


func test_portable_storage_without_the_item_only_unlocks() -> void:
	var session: ClientSession = harness.join("Porter", Helpers.HENESYS)
	harness.send(session, InventoryPackets.portable_storage(1))
	assert_eq(harness.step(session), [CharacterPackets.stat_changed({ }, true)] as Array[Dictionary])
	assert_eq(session.character.storage_npc, 0)


## Maple Island maps bar Portable Storage ("limitUseTrunk", CW v2.1.0): a notice, no storage and no cooldown; off the
## island the item opens it.
func test_portable_storage_is_refused_on_maple_island() -> void:
	var item: int = StorageRules.PORTABLE_STORAGE
	var islander: ClientSession = harness.join("Islander", Helpers.SNAIL_GROUND, Helpers.make_stats("Islander", 30), [], { item: 1 })
	harness.send(islander, InventoryPackets.portable_storage(1))
	assert_eq(
		harness.step(islander),
		[
			CharacterPackets.stat_changed({ }, true),
			CharacterPackets.notice(ServerStorage.PORTABLE_REFUSED),
		] as Array[Dictionary],
	)
	assert_eq(islander.character.storage_npc, 0)
	assert_eq(islander.character.portable_storage_ready, 0, "no cooldown")
	var mainlander: ClientSession = harness.join("Mainlander", Helpers.HENESYS, Helpers.make_stats("Mainlander", 30), [], { item: 1 })
	harness.send(mainlander, InventoryPackets.portable_storage(1))
	harness.step(mainlander)
	assert_ne(mainlander.character.storage_npc, 0, "Henesys: it opens")


func test_ship_request_on_a_map_without_a_ship() -> void:
	var session: ClientSession = harness.join("Sailor", Helpers.HENESYS)
	harness.send(session, ShipPackets.ship_request())
	assert_eq(harness.step(session), [] as Array[Dictionary])


func test_debug_mob_spawn_in_a_debug_build() -> void:
	var session: ClientSession = harness.join("Debugger", Helpers.HENESYS)
	harness.send(session, MobPackets.debug_spawn_mob(Helpers.MOB_TUTORIAL, 100, 0, 0))
	var replies: Array[Dictionary] = harness.step(session)
	if OS.is_debug_build():
		assert_eq(session.field.mobs.size(), 1)
		assert_eq(
			Harness.ops(replies),
			[Packet.MOB_ENTER_FIELD, Packet.MOB_CHANGE_CONTROLLER] as Array[int],
		)
	else:
		assert_eq(replies, [] as Array[Dictionary])
