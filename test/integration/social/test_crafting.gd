## Crafting (server/server_crafting.gd, item/crafting.gd; ui-windows.md 84):
## the start checks (recipe, profession level, tool, materials, mesos), the
## count, busy / cancel / early finish, map changes, and profession EXP.
## A finished craft can't be driven here: it waits ProcessTimeMS (3 s or
## more) of real time (Time.get_ticks_msec), not server time.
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
	harness = Harness.new()
	crafter = Social.join_all(harness, ["Crafter"], Harness.HENESYS, 1000)[0]


## Learns smithing and stands next to its tool (a house's crafting piece
## stands in for the station NPC).
func ready_to_craft(ore: int = 10) -> void:
	crafter.character.stats.skills[SMITHING_SKILL] = 1
	crafter.field.house_npcs.append(
		{
			"npc_id": Crafting.get_station(SMITHING),
			"x": crafter.character.x,
			"y": crafter.character.y,
			"serial": 1,
		}
	)
	if ore > 0:
		Social.give(crafter, ORE, ore)


func start(count: int = 1, key: int = RECIPE, profession: int = SMITHING) -> Array[Dictionary]:
	harness.send(
		crafter,
		Packet.craft(
			ServerCrafting.START,
			{ "profession": profession, "key": key, "additive": false, "count": count },
		),
	)
	return harness.step(crafter)


func code_of(messages: Array[Dictionary]) -> int:
	return int(Harness.first_op(messages, Packet.CRAFT_RESULT).get("code", -1))


func test_a_ready_crafter_starts_the_most_it_can() -> void:
	ready_to_craft()
	assert_eq(
		start(-1),
		[
			Packet.craft_result(
				ServerCrafting.START,
				ServerCrafting.SUCCESS,
				{ "key": RECIPE, "count": 2 },
			)
		],
	)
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
	assert_eq(code_of(start(1, 1)), ServerCrafting.UNKNOWN, "no such recipe")
	assert_eq(code_of(start(1, RECIPE, 1)), ServerCrafting.UNKNOWN, "another profession")
	assert_eq(code_of(start()), ServerCrafting.SKILL_LEVEL)
	crafter.character.stats.skills[SMITHING_SKILL] = 1
	assert_eq(code_of(start()), ServerCrafting.NOT_NEAR)
	ready_to_craft(4)
	assert_eq(code_of(start()), ServerCrafting.MATERIALS)
	Social.give(crafter, ORE, 1)
	crafter.character.stats.meso = 99
	assert_eq(code_of(start()), ServerCrafting.MESOS)
	assert_eq(crafter.crafting, { })


func test_a_second_start_is_busy() -> void:
	ready_to_craft()
	start()
	assert_eq(code_of(start()), ServerCrafting.BUSY)


func test_finishing_too_early_stops_the_craft() -> void:
	ready_to_craft()
	start()
	harness.send(crafter, Packet.craft(ServerCrafting.FINISH))
	assert_eq(
		harness.step(crafter),
		[Packet.craft_result(ServerCrafting.FINISH, ServerCrafting.TRY_AGAIN)],
	)
	assert_eq(crafter.crafting, { })
	assert_eq(crafter.character.inventory.count_item(ORE), 10)


func test_finishing_without_a_craft_is_unknown() -> void:
	harness.send(crafter, Packet.craft(ServerCrafting.FINISH))
	assert_eq(
		harness.step(crafter),
		[Packet.craft_result(ServerCrafting.FINISH, ServerCrafting.UNKNOWN)],
	)


func test_cancel_and_map_changes_stop_the_craft() -> void:
	ready_to_craft()
	start()
	harness.send(crafter, Packet.craft(ServerCrafting.CANCEL))
	assert_eq(harness.step(crafter), [] as Array[Dictionary])
	assert_eq(crafter.crafting, { })
	start()
	harness.server.set_field(crafter, Social.OTHER_MAP)
	harness.send(crafter, Packet.enter_field(Social.OTHER_MAP))
	harness.tick()
	assert_eq(crafter.crafting, { })


func test_profession_exp_learns_the_profession_at_level_one() -> void:
	ServerCrafting.add_exp(crafter, SMITHING, 3)
	assert_eq(
		Harness.take(crafter),
		[
			Packet.skill_changed({ SMITHING_SKILL: 1 }),
			Packet.profession(SMITHING_SKILL, 1, 3, false),
		],
	)


func test_profession_exp_levels_up_when_the_character_level_allows() -> void:
	crafter.character.stats.skills[SMITHING_SKILL] = 1
	crafter.character.stats.profession_exp[SMITHING_SKILL] = 45
	ServerCrafting.add_exp(crafter, SMITHING, 10)
	assert_eq(int(crafter.character.stats.skills[SMITHING_SKILL]), 2)
	assert_eq(int(crafter.character.stats.profession_exp[SMITHING_SKILL]), 5)
	assert_eq(Harness.take(crafter)[-1], Packet.profession(SMITHING_SKILL, 2, 5, true))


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
