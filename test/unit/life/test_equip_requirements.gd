## CharacterStats' equipment requirements (CItemInfo::IsAbleToEquip; items.md "Equipment" 3): gender
## from the id, level, stats with other items' bonuses, fame, the reqJob bit mask, GMs, and the base
## accuracy by branch.
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/life/life_helpers.gd")


## (id / 1000) % 10: 0 / 5 male, 1 / 6 female, anything else either.
func test_fits_gender_by_id_digit() -> void:
	var male := CharacterStats.new()
	var female := CharacterStats.new()
	female.gender = 1
	for item_id: int in [1040000, 1045000, 1050000]:
		assert_true(male.fits_gender(item_id), str(item_id))
		assert_false(female.fits_gender(item_id), str(item_id))
	for item_id: int in [1041000, 1046000]:
		assert_false(male.fits_gender(item_id), str(item_id))
		assert_true(female.fits_gender(item_id), str(item_id))
	for item_id: int in [1002000, 1092000, 1302000, 1472000, 1049000, 0]:
		assert_true(male.fits_gender(item_id), str(item_id))
		assert_true(female.fits_gender(item_id), str(item_id))


func test_level_and_stat_requirements() -> void:
	var stats: CharacterStats = Helpers.make_stats(10, 100, 30, 10, 4, 4)
	assert_true(stats.meets_stat_requirements({ "reqLevel": 10, "reqSTR": 30 }))
	assert_false(stats.meets_stat_requirements({ "reqLevel": 11 }))
	assert_false(stats.meets_stat_requirements({ "reqSTR": 31 }))
	assert_false(stats.meets_stat_requirements({ "reqDEX": 11 }))
	assert_false(stats.meets_stat_requirements({ "reqINT": 5 }))
	assert_false(stats.meets_stat_requirements({ "reqLUK": 5 }))


## The base stats count plus the other items' "inc" bonus (never the totals).
func test_stat_requirements_with_bonus() -> void:
	var stats: CharacterStats = Helpers.make_stats(10, 100, 30, 10, 4, 4)
	stats.total_strength = 999
	assert_false(stats.meets_stat_requirements({ "reqSTR": 35 }))
	assert_true(stats.meets_stat_requirements({ "reqSTR": 35 }, { "incSTR": 5 }))
	assert_true(stats.meets_stat_requirements({ "reqLUK": 10 }, { "incLUK": 6 }))


## Fame counts only when reqPOP isn't 0.
func test_fame_requirement() -> void:
	var stats: CharacterStats = Helpers.make_stats(10, 100, 30, 10, 4, 4)
	stats.fame = -5
	assert_true(stats.meets_stat_requirements({ "reqPOP": 0 }))
	assert_false(stats.meets_stat_requirements({ "reqPOP": 1 }))
	stats.fame = 3
	assert_true(stats.meets_stat_requirements({ "reqPOP": 3 }))
	assert_false(stats.meets_stat_requirements({ "reqPOP": 4 }))


func test_gender_counts_as_stat_requirement() -> void:
	var stats: CharacterStats = Helpers.make_stats(10, 100, 30, 10, 4, 4)
	stats.gender = 1
	assert_false(stats.meets_stat_requirements({ }, { }, 1040000))
	assert_true(stats.meets_stat_requirements({ }, { }, 1041000))


## reqJob: 0 anyone, −1 beginners only, else the bit of the branch (1 << (branch − 1)); GMs always.
func test_job_requirement_table() -> void:
	var jobs: Array[int] = [0, 100, 110, 200, 232, 300, 400, 420, 800, 900]
	var masks: Array[int] = [0, -1, 1, 2, 4, 8, 13, 16, 31]
	var table: Array = []
	var stats := CharacterStats.new()
	for job: int in jobs:
		stats.job = job
		var row: Array = [job]
		for mask: int in masks:
			row.append(stats.meets_job_requirement({ "reqJob": mask }))
		table.append(row)
	assert_snapshot("life/job_requirement_table", table)
	stats.job = 300
	assert_true(stats.meets_job_requirement({ "reqJob": 4 }))
	assert_false(stats.meets_job_requirement({ "reqJob": 8 }))
	assert_true(stats.meets_job_requirement({ "reqJob": 13 }))
	assert_false(stats.meets_job_requirement({ "reqJob": -1 }))
	stats.job = 0
	assert_true(stats.meets_job_requirement({ "reqJob": -1 }))
	assert_false(stats.meets_job_requirement({ "reqJob": 31 }))


func test_gm_meets_everything() -> void:
	var stats: CharacterStats = Helpers.make_stats(1, 900, 4, 4, 4, 4)
	stats.gender = 1
	assert_true(
		stats.meets_requirements({ "reqLevel": 200, "reqSTR": 999, "reqJob": 8 }, { }, 1040000)
	)
	stats.job = 400
	assert_false(stats.meets_requirements({ "reqJob": 8, "reqLevel": 2 }))
	assert_false(stats.meets_requirements({ "reqJob": 1 }))
	assert_true(stats.meets_requirements({ "reqJob": 8 }))


## Accuracy by branch with DEX 20, LUK 10, INT 30 at level 10 (common = DEX × 1.2 + 2 × level + LUK
## × 0.6 = 50).
func test_base_accuracy_by_branch() -> void:
	var stats: CharacterStats = Helpers.make_stats(10, 0, 4, 4, 4, 4)
	stats.total_dexterity = 20
	stats.total_luck = 10
	stats.total_intelligence = 30
	var expected: Dictionary = { 0: 25, 100: 30, 200: 32, 300: 30, 400: 27, 900: 25 }
	for job: int in expected:
		stats.job = job
		assert_eq(stats.get_base_accuracy(), expected[job], "job %d" % job)
