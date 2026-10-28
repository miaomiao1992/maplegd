## Crafting (server/server_crafting.gd, item/crafting.gd; ui-windows.md 84):
## the start checks (recipe, profession level, tool, materials, mesos), the
## count, busy / cancel / early and on-time finishes, map changes, cooldowns
## (by GameServer.get_unix_time) and profession EXP. A craft is timed in server
## time (ac2dff2), so ticking the harness finishes it.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
## Smithing (profession 0) recipe 1000: 5 × 4010000 and 100 mesos → 4010100.
const RECIPE: int = 1000
const ORE: int = 4010000
const SMITHING: int = 0
const SMITHING_SKILL: int = 92000000

var harness: Harness
var crafter: ClientSession


func before_each() -> void:
	GameServer.unix_time_override = -1.0
	harness = Harness.new()
	crafter = Social.join_all(harness, ["Crafter"], Harness.HENESYS, 1000)[0]


## Learns smithing and stands next to its tool (a house's crafting piece
## stands in for the station NPC).
func after_each() -> void:
	GameServer.unix_time_override = -1.0


func ready_to_craft(ore: int = 10) -> void:
	crafter.character.stats.skills[SMITHING_SKILL] = 1
	crafter.field.house_npcs.append(
		{ "npc_id": Crafting.get_station(SMITHING), "x": crafter.character.x, "y": crafter.character.y, "serial": 1 }
	)
	if ore > 0:
		Social.give(crafter, ORE, ore)


func start(count: int = 1, key: int = RECIPE, profession: int = SMITHING) -> Array[Dictionary]:
	harness.send(
		crafter,
		CraftPackets.craft(Crafting.START, { "profession": profession, "key": key, "additive": false, "count": count }),
	)
	return harness.step(crafter)


func code_of(messages: Array[Dictionary]) -> int:
	return int(Harness.first_op(messages, Packet.CRAFT_RESULT).get("code", -1))


func test_a_ready_crafter_starts_the_most_it_can() -> void:
	ready_to_craft()
	assert_eq(start(-1), [CraftPackets.craft_result(Crafting.START, Crafting.SUCCESS, { "key": RECIPE, "count": 2 })])
	assert_eq(int(crafter.crafting["left"]), 2)


func test_the_count_is_clamped_to_what_fits() -> void:
	ready_to_craft(25)
	assert_eq(int(Harness.first_op(start(9), Packet.CRAFT_RESULT)["count"]), 5)
	ServerCrafting.stop(crafter)
	assert_eq(int(Harness.first_op(start(0), Packet.CRAFT_RESULT)["count"]), 1)


func test_mesos_limit_the_count() -> void:
	ready_to_craft(25)
	crafter.character.stats.meso = 250
	assert_eq(int(Harness.first_op(start(-1), Packet.CRAFT_RESULT)["count"]), 2)


func test_start_refusals() -> void:
	assert_eq(code_of(start(1, 1)), Crafting.UNKNOWN, "no such recipe")
	assert_eq(code_of(start(1, RECIPE, 1)), Crafting.UNKNOWN, "another profession")
	assert_eq(code_of(start()), Crafting.SKILL_LEVEL)
	crafter.character.stats.skills[SMITHING_SKILL] = 1
	assert_eq(code_of(start()), Crafting.NOT_NEAR)
	ready_to_craft(4)
	assert_eq(code_of(start()), Crafting.MATERIALS)
	Social.give(crafter, ORE, 1)
	crafter.character.stats.meso = 99
	assert_eq(code_of(start()), Crafting.MESOS)
	assert_eq(crafter.crafting, { })


func test_a_second_start_is_busy() -> void:
	ready_to_craft()
	start()
	assert_eq(code_of(start()), Crafting.BUSY)


func test_finishing_too_early_stops_the_craft() -> void:
	ready_to_craft()
	start()
	harness.send(crafter, CraftPackets.craft(Crafting.FINISH))
	assert_eq(harness.step(crafter), [CraftPackets.craft_result(Crafting.FINISH, Crafting.TRY_AGAIN)])
	assert_eq(crafter.crafting, { })
	assert_eq(crafter.character.inventory.count_item(ORE), 10)


func test_finishing_without_a_craft_is_unknown() -> void:
	harness.send(crafter, CraftPackets.craft(Crafting.FINISH))
	assert_eq(harness.step(crafter), [CraftPackets.craft_result(Crafting.FINISH, Crafting.UNKNOWN)])


func test_cancel_and_map_changes_stop_the_craft() -> void:
	ready_to_craft()
	start()
	harness.send(crafter, CraftPackets.craft(Crafting.CANCEL))
	assert_eq(harness.step(crafter), [] as Array[Dictionary])
	assert_eq(crafter.crafting, { })
	start()
	harness.server.set_field(crafter, Social.OTHER_MAP)
	harness.send(crafter, TransferPackets.enter_field(Social.OTHER_MAP))
	harness.tick()
	assert_eq(crafter.crafting, { })


func test_profession_exp_learns_the_profession_at_level_one() -> void:
	ServerCrafting.add_exp(crafter, SMITHING, 3)
	assert_eq(
		Harness.take(crafter),
		[SkillPackets.skill_changed({ SMITHING_SKILL: 1 }), CraftPackets.profession(SMITHING_SKILL, 1, 3, false)],
	)


func test_profession_exp_levels_up_when_the_character_level_allows() -> void:
	crafter.character.stats.skills[SMITHING_SKILL] = 1
	crafter.character.stats.profession_exp[SMITHING_SKILL] = 45
	ServerCrafting.add_exp(crafter, SMITHING, 10)
	assert_eq(int(crafter.character.stats.skills[SMITHING_SKILL]), 2)
	assert_eq(int(crafter.character.stats.profession_exp[SMITHING_SKILL]), 5)
	assert_eq(Harness.take(crafter)[-1], CraftPackets.profession(SMITHING_SKILL, 2, 5, true))


func test_profession_exp_stops_at_full_below_the_level_needed() -> void:
	crafter.character.stats.level = 9
	crafter.character.stats.skills[SMITHING_SKILL] = 1
	ServerCrafting.add_exp(crafter, SMITHING, 500)
	assert_eq(int(crafter.character.stats.skills[SMITHING_SKILL]), 1)
	assert_eq(int(crafter.character.stats.profession_exp[SMITHING_SKILL]), 50, "the rest is lost")


func test_profession_tables() -> void:
	var table: Array = []
	for level: int in range(0, 10):
		table.append([level, Crafting.get_exp_needed(level), Crafting.get_required_level(level)])
	assert_eq(Crafting.get_exp_needed(1), 50)
	assert_eq(Crafting.get_exp_needed(2), 166)
	assert_eq(Crafting.get_exp_needed(8), 2214)
	assert_eq(Crafting.get_exp_needed(9), 0)
	assert_eq(Crafting.get_skill(3), 92030000)
	assert_eq(Crafting.get_profession_of_skill(92030000), 3)
	assert_eq(Crafting.get_profession_of_skill(92030001), -1)
	assert_eq(Crafting.get_profession_of_station(800012), 2)
	assert_true(Crafting.is_near(Vector2(0, 0), Vector2(90, -50)))
	assert_false(Crafting.is_near(Vector2(0, 0), Vector2(91, 0)))
	assert_snapshot("social/crafting_levels", table)


func test_max_count_takes_the_scarcest_input() -> void:
	var recipe: Dictionary = Crafting.get_recipe(RECIPE)
	var held: Dictionary = { ORE: 23 }
	var count_of: Callable = func(item_id: int) -> int:
		return int(held.get(item_id, 0))
	assert_eq(Crafting.get_max_count(recipe, count_of, 1000, false), 4)
	assert_eq(Crafting.get_max_count(recipe, count_of, 299, false), 2)
	assert_eq(Crafting.get_max_count(recipe, count_of, 0, false), 0)


func finish() -> Array[Dictionary]:
	harness.send(crafter, CraftPackets.craft(Crafting.FINISH))
	return harness.step(crafter)


## Recipe 1000 takes 3000 ms; a finish within FINISH_SLACK_MS of that counts.
## Each finish makes one ingot from 5 ore and 100 mesos, gives 3 EXP, and the
## craft goes on until its count is done.
func test_a_craft_finishes_in_server_time() -> void:
	ready_to_craft()
	start(2)
	var meso: int = crafter.character.stats.meso
	harness.tick(3000 - ServerCrafting.FINISH_SLACK_MS)
	var first: Array[Dictionary] = finish()
	assert_eq(
		Harness.first_op(first, Packet.CRAFT_RESULT),
		CraftPackets.craft_result(
			Crafting.FINISH,
			Crafting.SUCCESS,
			{ "key": RECIPE, "item_id": 4010100, "item_count": 1, "exp": 3, "left": 1 },
		),
	)
	assert_eq(crafter.character.inventory.count_item(4010100), 1)
	assert_eq(crafter.character.inventory.count_item(ORE), 5)
	assert_eq(crafter.character.stats.meso, meso - 100)
	assert_eq(int(crafter.crafting["left"]), 1, "the next one starts now")
	assert_eq(code_of(finish()), Crafting.TRY_AGAIN, "too early for the second")
	assert_eq(crafter.crafting, { })


func test_the_last_craft_ends_the_run() -> void:
	ready_to_craft(5)
	start(1)
	harness.tick(3000)
	assert_eq(code_of(finish()), Crafting.SUCCESS)
	assert_eq(crafter.crafting, { })
	assert_eq(crafter.character.inventory.count_item(ORE), 0)


## A recorded cooldown (Unix seconds in social "craft_cooldowns") refuses a
## start until the server clock passes it. No live recipe has one.
func test_a_cooldown_blocks_starting_until_it_ends() -> void:
	ready_to_craft()
	GameServer.unix_time_override = 1000000.0
	crafter.character.social["craft_cooldowns"] = { str(RECIPE): 1000060 }
	assert_eq(code_of(start()), Crafting.TRY_AGAIN)
	GameServer.unix_time_override = 1000060.0
	assert_eq(code_of(start()), Crafting.SUCCESS)


## The dev tools' "craft anywhere" switch skips the tool check (the user, 2026-10-28; the harness's local session
## is an admin).
func test_craft_anywhere_skips_the_tool() -> void:
	crafter.character.stats.skills[SMITHING_SKILL] = 1
	Social.give(crafter, ORE, 10)
	assert_eq(code_of(start()), Crafting.NOT_NEAR, "switch off")
	crafter.character.dev.craft_anywhere = true
	assert_eq(code_of(start()), Crafting.SUCCESS, "away from any tool")


## The dev tools' instant crafts finish every item of the count at once, with the start (the user, 2026-10-28).
func test_instant_craft_finishes_the_whole_count_at_once() -> void:
	crafter.character.stats.skills[SMITHING_SKILL] = 1
	crafter.character.dev.craft_anywhere = true
	crafter.character.dev.instant_craft = true
	Social.give(crafter, ORE, 10)
	var replies: Array[Dictionary] = start(2)
	var finished: Array = Harness.with_op(replies, Packet.CRAFT_RESULT).filter(
		func(message: Dictionary) -> bool:
			return int(message.get("action", -1)) == Crafting.FINISH,
	)
	assert_eq(finished.size(), 2, "both items")
	assert_eq(int(finished.back().get("left", -1)), 0)
	assert_eq(crafter.character.inventory.count_item(4010100), 2)
	assert_true(crafter.crafting.is_empty(), "the craft is over")
