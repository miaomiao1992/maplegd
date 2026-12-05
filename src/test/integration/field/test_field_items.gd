## Using items (game_server.gd _use_item): potions, cooldowns and their shared groups, the
## NO_POTIONS field limit, buff items and their expiry, return scrolls, script items
## (server_script_items.gd) and the AP / SP Reset (server_stat_reset.gd).
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

const RED_POTION: int = 2000000
const BLUE_POTION: int = 2000003
## 50 % of max MP, cooldown 30 s shared with group 2000004.
const MP_ELIXIR: int = 2000006
const ELIXIR_GROUP: int = 2000004
## Warrior Pill: +10 weapon attack for 600 s.
const ATTACK_PILL: int = 2002000
const NEAREST_TOWN_SCROLL: int = 2030000
const LITH_SCROLL: int = 2030001
## A box with one random jewel ore (a script item: Zelya's Magic Box).
const JEWEL_BOX: int = 2430002
## The Kerning party quest's reward box.
const KPQ_BOX: int = 2430000
const AP_RESET: int = 5050100
const SP_RESET: int = 5051001
const LITH_HARBOR: int = 10000000
## Henesys Townstreet: An Empty House's return map.
const TOWNSTREET: int = 10001001
## Florina Beach: return scrolls are blocked there.
const FLORINA: int = 10007000

var harness: Harness


func before_each() -> void:
	seed(21)
	harness = Harness.new()


func _refused() -> Array[Dictionary]:
	return [CharacterPackets.stat_changed({ }, true)] as Array[Dictionary]


func test_red_potion_heals_and_is_used_up() -> void:
	var session: ClientSession = harness.join("Drinker", Helpers.EMPTY_HOUSE, null, [], { RED_POTION: 3 })
	session.character.stats.hp = 10
	harness.send(session, InventoryPackets.use_item(1, RED_POTION))
	var replies: Array[Dictionary] = harness.step(session)
	var expected: Array[Dictionary] = [
		InventoryPackets.inventory_operation(ItemData.Tab.USE, { 1: [RED_POTION, 2] }),
		CharacterPackets.stat_changed({ "hp": 50, "mp": 5 }, true),
	]
	assert_eq(replies, expected, "100 HP, capped at the maximum")
	assert_eq(session.character.inventory.count_item(RED_POTION), 2)


func test_last_potion_empties_its_slot() -> void:
	var session: ClientSession = harness.join("Last", Helpers.EMPTY_HOUSE, null, [], { BLUE_POTION: 1 })
	session.character.stats.mp = 0
	harness.send(session, InventoryPackets.use_item(1, BLUE_POTION))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(replies[0], InventoryPackets.inventory_operation(ItemData.Tab.USE, { 1: [BLUE_POTION, 0] }))
	assert_eq(session.character.stats.mp, 5)
	assert_false(Helpers.slots(session, ItemData.Tab.USE).has(1))


func test_potion_refusals() -> void:
	var session: ClientSession = harness.join("Refused", Helpers.EMPTY_HOUSE, null, [], { RED_POTION: 3 })
	harness.send(session, InventoryPackets.use_item(2, RED_POTION))
	assert_eq(harness.step(session), _refused(), "an empty slot")
	harness.send(session, InventoryPackets.use_item(1, BLUE_POTION))
	assert_eq(harness.step(session), _refused(), "another item in the slot")
	session.character.stats.hp = 0
	harness.send(session, InventoryPackets.use_item(1, RED_POTION))
	assert_eq(harness.step(session), _refused(), "dead")
	assert_eq(session.character.inventory.count_item(RED_POTION), 3)


func test_no_potions_field_limit_refuses_recovery_items() -> void:
	var session: ClientSession = harness.join("Booth", Helpers.TRUTH_BOOTH, null, [], { RED_POTION: 3 })
	session.character.stats.hp = 10
	harness.send(session, InventoryPackets.use_item(1, RED_POTION))
	assert_eq(harness.step(session), _refused())
	assert_eq(session.character.stats.hp, 10)


func test_item_without_an_effect_is_refused() -> void:
	var session: ClientSession = harness.join("Odd", Helpers.EMPTY_HOUSE, null, [], { 2060000: 10 })
	harness.send(session, InventoryPackets.use_item(1, 2060000))
	assert_eq(harness.step(session), _refused(), "arrows can't be used")
	assert_eq(session.character.inventory.count_item(2060000), 10)


## 2100000 is a summoning sack: used up, its mobs appear below the character on their prob
## (GameServer.random, seeded).
func test_summoning_sack_is_used_up_and_summons() -> void:
	var session: ClientSession = harness.join("Summoner", Helpers.EMPTY_HOUSE, null, [], { 2100000: 1 })
	var before: Array = Helpers.mob_ids(session)
	harness.send(session, InventoryPackets.use_item(1, 2100000))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(replies[0], InventoryPackets.inventory_operation(ItemData.Tab.USE, { 1: [2100000, 0] }))
	assert_eq(replies[-1], CharacterPackets.stat_changed({ "hp": 50, "mp": 5 }, true))
	var summoned: Array = []
	for mob_id: int in Helpers.mob_ids(session):
		if mob_id not in before:
			summoned.append(session.field.mobs[mob_id].data.id)
	assert_snapshot("field/items_summoning_sack_seeded", summoned)


## A Black Sack's monster leaves after the sack's "removeMobAfter" (300 s, CW v2.1.0) if it is still alive.
func test_black_sack_monster_leaves_after_five_minutes() -> void:
	var stats: CharacterStats = Helpers.make_stats("Summoner", 30)
	var session: ClientSession = harness.join("Summoner", Helpers.EMPTY_HOUSE, stats, [], { 2100010: 1 })
	var before: Array = Helpers.mob_ids(session)
	harness.send(session, InventoryPackets.use_item(1, 2100010))
	harness.step(session)
	var summoned: Array = Helpers.mob_ids(session).filter(
		func(mob_id: int) -> bool:
			return mob_id not in before,
	)
	assert_eq(summoned.size(), 1, "Mano")
	var mob: ServerMob = session.field.mobs[summoned[0]]
	assert_eq(mob.remove_at_ms - harness.server.now_ms, 300 * 1000)


func test_percent_potion_starts_the_shared_cooldown() -> void:
	var stats: CharacterStats = Helpers.make_stats("Elixir")
	stats.max_mp = 100
	var session: ClientSession = harness.join("Elixir", Helpers.EMPTY_HOUSE, stats, [], { MP_ELIXIR: 2 })
	session.character.stats.mp = 0
	harness.send(session, InventoryPackets.use_item(1, MP_ELIXIR))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(session.character.stats.mp, 50, "50 % of 100")
	assert_eq(replies[-1], InventoryPackets.item_cooldown(ELIXIR_GROUP, false, 30000))
	assert_eq(session.character.cooldowns, { ELIXIR_GROUP: harness.server.now_ms + 30000 } as Dictionary[int, int])
	harness.send(session, InventoryPackets.use_item(1, MP_ELIXIR))
	assert_eq(harness.step(session), _refused(), "still cooling down")
	assert_eq(session.character.stats.mp, 50)
	harness.tick(30000 - 2 * Harness.TICK_MS)
	assert_eq(harness.step(session), [InventoryPackets.item_cooldown(ELIXIR_GROUP, true)] as Array[Dictionary])
	harness.send(session, InventoryPackets.use_item(1, MP_ELIXIR))
	harness.step(session)
	assert_eq(session.character.stats.mp, 100)


func test_buff_item_sets_its_stat_and_expires() -> void:
	var session: ClientSession = harness.join("Pill", Helpers.EMPTY_HOUSE, null, [], { ATTACK_PILL: 1 })
	harness.send(session, InventoryPackets.use_item(1, ATTACK_PILL))
	var replies: Array[Dictionary] = harness.step(session)
	var buff: Dictionary = Harness.first_op(replies, Packet.TEMPORARY_STAT_SET)
	assert_snapshot("field/items_attack_pill_buff", buff)
	var temporary: TemporaryStats = session.character.stats.temporary
	assert_eq(temporary.get_reason(TemporaryStats.PAD), -ATTACK_PILL, "an item's reason is −its id")
	assert_eq(temporary.get_n(TemporaryStats.PAD), 10)
	# A stat ends on the update at its end time (20116d6; it used to be one
	# tick late).
	harness.tick(600000 - Harness.TICK_MS)
	assert_true(temporary.has_stat(TemporaryStats.PAD), "still on one tick before its end")
	var expired: Array[Dictionary] = harness.step(session)
	assert_eq(expired, [SkillPackets.temporary_stat_reset({ TemporaryStats.PAD: [-ATTACK_PILL] })] as Array[Dictionary])
	assert_false(temporary.has_stat(TemporaryStats.PAD))


func test_nearest_town_scroll_goes_to_the_return_map() -> void:
	var session: ClientSession = harness.join("Scroller", Helpers.EMPTY_HOUSE, null, [], { NEAREST_TOWN_SCROLL: 1 })
	harness.send(session, InventoryPackets.use_item(1, NEAREST_TOWN_SCROLL))
	var replies: Array[Dictionary] = harness.step(session)
	var expected: Array[Dictionary] = [
		InventoryPackets.inventory_operation(ItemData.Tab.USE, { 1: [NEAREST_TOWN_SCROLL, 0] }),
		TransferPackets.set_field(TOWNSTREET, ""),
	]
	assert_eq(replies, expected)


func test_nearest_town_scroll_refused_in_a_town() -> void:
	var session: ClientSession = harness.join("InTown", Helpers.HENESYS, null, [], { NEAREST_TOWN_SCROLL: 1 })
	harness.send(session, InventoryPackets.use_item(1, NEAREST_TOWN_SCROLL))
	assert_eq(harness.step(session), _refused(), "the return map is the map itself")


func test_town_scroll_goes_to_its_town() -> void:
	var session: ClientSession = harness.join("Sailor", Helpers.EMPTY_HOUSE, null, [], { LITH_SCROLL: 1 })
	harness.send(session, InventoryPackets.use_item(1, LITH_SCROLL))
	assert_eq(harness.step(session)[-1], TransferPackets.set_field(LITH_HARBOR, ""))


func test_return_scrolls_refused_where_the_map_blocks_them() -> void:
	var session: ClientSession = harness.join("Beach", FLORINA, null, [], { LITH_SCROLL: 1 })
	harness.send(session, InventoryPackets.use_item(1, LITH_SCROLL))
	assert_eq(harness.step(session), _refused())


func test_script_item_gives_a_random_jewel() -> void:
	var session: ClientSession = harness.join("Opener", Helpers.HENESYS, null, [], { JEWEL_BOX: 2 })
	harness.send(session, InventoryPackets.script_item(ItemData.Tab.USE, 1, JEWEL_BOX))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(replies[0], CharacterPackets.stat_changed({ }, true))
	assert_eq(replies[1], InventoryPackets.inventory_operation(ItemData.Tab.USE, { 1: [JEWEL_BOX, 1] }))
	var gained: Dictionary = Harness.first_op(replies, Packet.USER_EFFECT)
	var jewel: int = int(gained["entries"][0][0])
	assert_between(jewel, 4020000, 4020008)
	assert_eq(session.character.inventory.count_item(jewel), 1)
	assert_snapshot("field/items_jewel_box_seeded", Harness.ops(replies) + [jewel])
	assert_null(session.character.conversation, "the script ended")


## The Companion's Magic Box gives one of its listed rewards in the listed amount; the Black Sacks weigh a fifth of
## the rest (CW v2.1.0: back at a decreased chance).
func test_kpq_box_gives_a_listed_reward() -> void:
	var session: ClientSession = harness.join("Winner", Helpers.HENESYS, null, [], { KPQ_BOX: 1 })
	harness.send(session, InventoryPackets.script_item(ItemData.Tab.USE, 1, KPQ_BOX))
	var gained: Array = Harness.first_op(harness.step(session), Packet.USER_EFFECT)["entries"][0]
	var listed: Array = ScriptItemTable.KPQ_BOX.filter(
		func(entry: Array) -> bool:
			return entry[0] == gained[0],
	)
	assert_eq(listed.size(), 1, "a listed reward")
	assert_eq(session.character.inventory.count_item(int(gained[0])), int(listed[0][1]), "the listed amount")
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var sacks: int = 0
	for draw: int in 4000:
		var picked: Array = ScriptItemScript.pick_weighted(ScriptItemTable.KPQ_BOX, random)
		if picked[3] == ScriptItemTable.KPQ_BOX_SACK:
			sacks += 1
	# 3 sacks of weight 1 against 50 rewards of weight 5: 3 / 253 of the draws, about 47.
	assert_between(sacks, 25, 75)


func test_script_item_refused_from_the_wrong_slot() -> void:
	var session: ClientSession = harness.join("Wrong", Helpers.HENESYS, null, [], { JEWEL_BOX: 1 })
	harness.send(session, InventoryPackets.script_item(ItemData.Tab.USE, 2, JEWEL_BOX))
	assert_eq(harness.step(session), _refused())
	assert_eq(session.character.inventory.count_item(JEWEL_BOX), 1)


func test_ap_reset_frees_the_spent_stats() -> void:
	var stats: CharacterStats = Helpers.make_stats("Reset", 10)
	stats.strength = 20
	var session: ClientSession = harness.join("Reset", Helpers.HENESYS, stats, [], { AP_RESET: 1 })
	harness.send(session, InventoryPackets.stat_reset(1, AP_RESET))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(session.character.stats.ap, 17, "STR 20 and DEX 5 back to 4")
	assert_eq(session.character.stats.strength, 4)
	assert_eq(replies[-1], InventoryPackets.stat_reset_result(AP_RESET, true))
	assert_eq(session.character.inventory.count_item(AP_RESET), 0)
	assert_snapshot("field/items_ap_reset_replies", replies)


func test_ap_reset_refused_below_level_10() -> void:
	var stats: CharacterStats = Helpers.make_stats("Young", 9)
	stats.strength = 20
	var session: ClientSession = harness.join("Young", Helpers.HENESYS, stats, [], { AP_RESET: 1 })
	harness.send(session, InventoryPackets.stat_reset(1, AP_RESET))
	var expected: Array[Dictionary] = _refused()
	expected.append(InventoryPackets.stat_reset_result(AP_RESET, false))
	assert_eq(harness.step(session), expected)
	assert_eq(session.character.inventory.count_item(AP_RESET), 1)


func test_sp_reset_needs_a_job_skill() -> void:
	var session: ClientSession = harness.join("NoSkills", Helpers.HENESYS, null, [], { SP_RESET: 1 })
	harness.send(session, InventoryPackets.stat_reset(1, SP_RESET))
	assert_eq(harness.step(session)[-1], InventoryPackets.stat_reset_result(SP_RESET, false))


func test_sp_reset_clears_the_job_skills() -> void:
	var stats: CharacterStats = Helpers.make_stats("Warrior", 15, 100)
	stats.skills[1000000] = 5
	stats.skills[1000] = 1
	stats.sp[100] = 2
	var session: ClientSession = harness.join("Warrior", Helpers.HENESYS, stats, [], { SP_RESET: 1 })
	harness.send(session, InventoryPackets.stat_reset(1, SP_RESET))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(int(session.character.stats.skills.get(1000000, 0)), 0)
	assert_eq(int(session.character.stats.skills.get(1000, 0)), 1, "beginner skills stay")
	assert_eq(int(session.character.stats.sp[100]), 7)
	assert_eq(replies[-1], InventoryPackets.stat_reset_result(SP_RESET, true))
	assert_true(SkillPackets.skill_changed({ 1000000: 0 }, true) in replies)
