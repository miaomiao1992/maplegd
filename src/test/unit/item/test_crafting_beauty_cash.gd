## Crafting rules (professions, stations, recipes, max count, EXP table,
## progress), Beauty (coupon kinds, pools, choices, apply / swap_look,
## names) and the Cash Shop catalog (categories, sale terms, priority order).
extends "res://test/fixtures/cw_test.gd"

## A fixed "now" for the catalog's sale terms (YYYYMMDDHH, UTC).
const NOW: int = 2026102600
const CATALOG_PATH: String = "res://assets_cw/etc/cash_shop.tres"


func test_profession_skills_and_stations() -> void:
	assert_eq(Crafting.get_skill(0), 92000000)
	assert_eq(Crafting.get_skill(5), 92050000)
	assert_eq(Crafting.get_profession_of_skill(92030000), 3)
	assert_eq(Crafting.get_profession_of_skill(92030001), -1)
	assert_eq(Crafting.get_profession_of_skill(92060000), -1, "only six")
	assert_eq(Crafting.get_profession_of_skill(2301003), -1)
	assert_eq(Crafting.get_station(2), 800012)
	assert_eq(Crafting.get_profession_of_station(800015), 5)
	assert_eq(Crafting.get_profession_of_station(800016), -1)
	assert_eq(Crafting.get_profession_of_station(800009), -1)


func test_tool_range() -> void:
	assert_true(Crafting.is_near(Vector2(90, -50), Vector2.ZERO))
	assert_false(Crafting.is_near(Vector2(91, 0), Vector2.ZERO))
	assert_false(Crafting.is_near(Vector2(0, 51), Vector2.ZERO))


func test_recipes_per_profession() -> void:
	var counts: Array[int] = []
	for profession: int in Crafting.PROFESSION_NAMES.size():
		var recipes: Array[Dictionary] = Crafting.get_recipes(profession)
		counts.append(recipes.size())
		for recipe: Dictionary in recipes:
			assert_eq(recipe["profession"], profession)
			assert_lte(recipe["level"], Crafting.MAX_LEVEL, "level 10 recipes aren't live")
	assert_snapshot("item/crafting_recipe_counts", counts)
	var first: Dictionary = Crafting.get_recipe(1000)
	assert_eq(first["result"], 4010100)
	assert_eq(first["ingredients"], [[4010000, 5]])
	assert_eq(first["meso"], 100)
	assert_eq(Crafting.get_recipe(1), { })
	assert_eq(Crafting.get_recipe(60004), { }, "a level 10 recipe: not live")
	assert_snapshot("item/crafting_recipe_58004", Crafting.get_recipe(58004))


func test_max_count_takes_the_scarcest_input() -> void:
	var recipe: Dictionary = Crafting.get_recipe(58004)
	var held: Dictionary = { 4003009: 7, 4000063: 45, 4020108: 30, 4130003: 2 }
	var count_of: Callable = func(item_id: int) -> int:
		return int(held.get(item_id, 0))
	# Ingredients allow 7, 4 and 10; the additive 2; 100000 mesos 5.
	assert_eq(Crafting.get_max_count(recipe, count_of, 100000, false), 4)
	assert_eq(Crafting.get_max_count(recipe, count_of, 100000, true), 2)
	assert_eq(Crafting.get_max_count(recipe, count_of, 60000, false), 3)
	assert_eq(Crafting.get_max_count(recipe, count_of, 0, false), 0)
	var plenty: Callable = func(_item_id: int) -> int:
		return 1000000
	var first: Dictionary = Crafting.get_recipe(1000)
	assert_eq(Crafting.get_max_count(first, plenty, 2000000000, true), Crafting.MAX_COUNT)


func test_exp_table_and_required_levels() -> void:
	var table: Array[int] = []
	for level: int in range(0, 10):
		table.append(Crafting.get_exp_needed(level))
	assert_eq(table, [0, 50, 166, 319, 521, 787, 1138, 1602, 2214, 0] as Array[int])
	assert_eq(Crafting.get_required_level(2), 10)
	assert_eq(Crafting.get_required_level(8), 40)


func test_progress_percent() -> void:
	assert_eq(Crafting.get_progress(1, 25), 50.0)
	assert_eq(Crafting.get_progress(1, 80), 100.0, "clamped")
	assert_eq(Crafting.get_progress(8, 0), 0.0)
	assert_eq(Crafting.get_progress(9, 5), 100.0, "past the table")
	assert_almost_eq(Crafting.get_progress(2, 83), 50.0, 0.000001)


func test_beauty_coupon_kinds() -> void:
	var table: Array = []
	for coupon: int in Beauty.COUPONS:
		table.append([coupon, Beauty.get_kind(coupon), Beauty.is_random(coupon)])
	assert_snapshot("item/beauty_coupons", table)
	assert_eq(Beauty.get_kind(5150000), Beauty.HAIR)
	assert_true(Beauty.is_random(5150000))
	assert_false(Beauty.is_random(5150100))
	assert_eq(Beauty.get_kind(2000000), "")
	assert_false(Beauty.is_random(2000000))


func test_beauty_color_digits() -> void:
	assert_eq(Beauty.get_hair_color(30035), 5)
	assert_eq(Beauty.get_eye_color(20300), 3)
	assert_eq(Beauty.get_eye_color(21026), 0)


func test_beauty_pools() -> void:
	var pools: Dictionary = { }
	for kind: String in [Beauty.HAIR, Beauty.FACE]:
		for random: bool in [true, false]:
			for gender: int in [0, 1]:
				var pool: Array[int] = Beauty.get_pool(kind, random, gender)
				# The Mystery lists rotate server-side (2026-10-28: 4 male and 2 female faces), so only non-empty.
				assert_false(pool.is_empty())
				pools["%s %s %d" % [kind, random, gender]] = pool
	assert_eq(Beauty.get_pool(Beauty.SKIN, false, 0), [] as Array[int])
	assert_snapshot("item/beauty_pools", pools)


func test_beauty_choices_keep_color_and_skip_current() -> void:
	var appearance: Dictionary = { "hair": 30033, "face": 20200, "skin": 2 }
	var hair: Array[int] = Beauty.get_choices(5150100, appearance, 0)
	for id: int in hair:
		assert_eq(Beauty.get_hair_color(id), 3, "keeps the hair color")
	var colors: Array[int] = Beauty.get_choices(5151100, appearance, 0)
	assert_false(colors.has(30033), "the current look left out")
	for id: int in colors:
		assert_eq(id - Beauty.get_hair_color(id), 30030)
	var skins: Array[int] = Beauty.get_choices(5153000, appearance, 0)
	assert_eq(skins, [0, 1, 3, 4, 5, 6] as Array[int])
	var choices: Dictionary = {
		"hair": hair,
		"hair_color": colors,
		"face": Beauty.get_choices(5152200, appearance, 1),
		"eye_color": Beauty.get_choices(5152100, appearance, 1),
		"mystery_face": Beauty.get_choices(5152000, appearance, 0),
	}
	assert_snapshot("item/beauty_choices", choices)


func test_beauty_apply_and_swap_look() -> void:
	var appearance: Dictionary = { "hair": 30030, "face": 20000, "skin": 0 }
	var changed: Dictionary = Beauty.apply(appearance, Beauty.HAIR_COLOR, 30035)
	assert_eq(changed["hair"], 30035)
	assert_eq(appearance["hair"], 30030, "copy")
	var look: Array = [
		["", Player.BODY_ID],
		["", Player.HEAD_ID],
		["Face", 20000],
		["Hair", 30030],
		["Coat", 1040002],
	]
	assert_eq(
		Beauty.swap_look(look, Beauty.SKIN, 3),
		[
			["", Player.BODY_ID + 3],
			["", Player.HEAD_ID + 3],
			["Face", 20000],
			["Hair", 30030],
			["Coat", 1040002],
		],
	)
	assert_eq(Beauty.swap_look(look, Beauty.EYE_COLOR, 20100)[2], ["Face", 20100])
	assert_eq(Beauty.swap_look(look, Beauty.HAIR, 30150)[3], ["Hair", 30150])
	assert_eq(look[3], ["Hair", 30030], "input untouched")


func test_beauty_names() -> void:
	assert_eq(Beauty.get_style_name(Beauty.SKIN, 3), "")
	assert_eq(Beauty.get_display_name(Beauty.SKIN, 3), "")
	var names: Array = []
	for pair: Array in [
		[Beauty.HAIR, 30030],
		[Beauty.HAIR, 30035],
		[Beauty.FACE, 20000],
		[Beauty.EYE_COLOR, 20300],
		[Beauty.HAIR, ColorMix.make(30030, 5, 40)],
		[Beauty.FACE, ColorMix.make(20000, 2, 25)],
	]:
		names.append(
			[
				pair[1],
				Beauty.get_style_name(pair[0], ColorMix.get_base(pair[1])),
				Beauty.get_display_name(pair[0], pair[1]),
			]
		)
	assert_true(str(names[1][2]).begins_with("Blue "), "color 5 is Blue")
	assert_true(str(names[4][2]).begins_with("ColorBlend "))
	assert_snapshot("item/beauty_names", names)


func test_cash_shop_category_codes() -> void:
	assert_eq(CashShopData.get_category_code(110000005), 100)
	assert_eq(CashShopData.get_category_code(170000020), 700)
	assert_eq(CashShopData.get_category_code(150100000), 501)


func test_cash_shop_catalog_listing() -> void:
	var catalog: CashShopData = load(CATALOG_PATH) as CashShopData
	assert_eq(catalog.categories.size(), 7)
	assert_true(catalog.is_package(9100000))
	assert_false(catalog.is_package(5150000))
	var listing: Dictionary = { }
	for category: Dictionary in catalog.categories:
		for sub: Dictionary in category["subs"]:
			var entries: Array[int] = catalog.get_sub_entries(sub, NOW)
			var last: int = 0x7FFFFFFF
			for sn: int in entries:
				assert_true(catalog.is_on_sale(sn, NOW))
				assert_lte(catalog.get_priority(sn), last, "highest priority first")
				last = catalog.get_priority(sn)
			listing["%s/%s" % [category["name"], sub["name"]]] = entries
	assert_snapshot("item/cash_shop_listing", listing)


func test_cash_shop_sale_terms() -> void:
	var catalog: CashShopData = load(CATALOG_PATH) as CashShopData
	# Commodity 110000000 sells until 2026102808 (exclusive).
	assert_true(catalog.is_on_sale(110000000, 2026102807))
	assert_false(catalog.is_on_sale(110000000, 2026102808))
	assert_false(catalog.is_on_sale(1, NOW), "unknown SN")
	var data := CashShopData.new()
	data.commodities = {
		1: { "OnSale": 0 },
		2: { "OnSale": 1, "termStart": 2026110100 },
		3: { "OnSale": 1, "Priority": 5 },
		4: { "OnSale": 1, "Priority": 5 },
		5: { "OnSale": 1, "Priority": 9 },
	}
	assert_false(data.is_on_sale(1, NOW))
	assert_false(data.is_on_sale(2, NOW), "not started")
	assert_true(data.is_on_sale(2, 2026110100))
	var entries: Array[int] = data.get_sub_entries({ "sns": [4, 1, 3, 5, 4] }, NOW)
	assert_eq(entries, [5, 4, 3] as Array[int], "priority, then listed order; no duplicates")
