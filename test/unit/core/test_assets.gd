## Assets (core/assets.gd) lookups against the converted CW data (res://assets_cw): known item,
## mob, skill and map ids, instanced-map templates (FieldGenerator.img) and missing ids.
extends "res://test/fixtures/cw_test.gd"

const HENESYS: int = 10001000


func test_root_is_classic_world() -> void:
	assert_eq(Assets.root, "res://assets_cw")
	assert_eq(Assets.get_client_name(Assets.root), "cw")
	assert_eq(Assets.get_client_name("res://assets_v83/"), "v83")


func test_known_item() -> void:
	var item: ItemData = Assets.item(2000000)
	assert_not_null(item)
	if item != null:
		assert_eq(item.id, 2000000)
		assert_eq(item.item_name, "Red Potion")
	assert_same(Assets.item(2000000), item, "cached")


func test_known_mobs_use_cw_ids() -> void:
	var snail: MobData = Assets.mob(2)
	assert_not_null(snail)
	if snail != null:
		assert_eq(snail.mob_name, "Snail")
		assert_eq(snail.get_info("maxHP"), 45)
	var blue: MobData = Assets.mob(3)
	assert_not_null(blue)
	if blue != null:
		assert_eq(blue.mob_name, "Blue Snail")


func test_known_skills() -> void:
	var skill: SkillData = Assets.skill(1000000)
	assert_not_null(skill)
	if skill != null:
		assert_eq(skill.skill_name, "Improved HP Recovery")
	var snails: SkillData = Assets.skill(1000)
	assert_not_null(snails)
	if snails != null:
		assert_eq(snails.skill_name, "Three Snails")


func test_known_map_data() -> void:
	var data: MapData = Assets.map_data(HENESYS)
	assert_not_null(data)
	if data != null:
		assert_eq(data.map_name, "Henesys")
		assert_eq(data.street_name, "Victoria Road")
	assert_true(Assets.has_map(HENESYS))
	assert_false(Assets.has_map(123456789))
	assert_null(Assets.map_data(123456789))


func test_map_reads_the_scene() -> void:
	var data: MapData = Assets.map(HENESYS)
	assert_not_null(data)
	if data != null:
		assert_eq(data.map_name, "Henesys")
		assert_gt(data.portals.size(), 0)
		assert_gt(data.footholds.size(), 0)


## field.md "Ships and instanced maps" 1: an instance reads its template map.
func test_instanced_maps_read_their_template() -> void:
	assert_eq(Assets.get_map_template(HENESYS), HENESYS)
	assert_eq(Assets.get_map_template(80000000), 80000000)
	assert_eq(Assets.get_map_template(80000057), 80000000)
	assert_eq(Assets.get_map_template(80000199), 80000100)
	assert_not_null(Assets.field_generator())


func test_missing_assets_are_null_with_a_warning() -> void:
	assert_null(Assets.item(3999999))
	assert_push_warning("Missing converted asset")
	assert_null(Assets.mob(9999998))
	assert_push_warning("Missing converted asset")


func test_shared_data_is_converted() -> void:
	assert_not_null(Assets.physics_constants())
	assert_not_null(Assets.creation_rules())
	assert_not_null(Assets.hit_effects())
	assert_not_null(Assets.avatar_layers())


## MobData.is_boss reads the template's "boss" info: Mushmom (700000) is one,
## the Snail (2) isn't.
func test_mob_is_boss() -> void:
	assert_true(Assets.mob(700000).is_boss())
	assert_eq(Assets.mob(700000).mob_name, "Mushmom")
	assert_false(Assets.mob(2).is_boss())
