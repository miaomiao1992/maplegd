## CharacterGrowth (server/character_growth.gd; cw-systems.md §3): level ups, job advancements (late
## catch-up, the warrior's rolled 2nd-job grant), AP spending and resets, SP books, raising and
## resets; and CW's EXP table.
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/life/life_helpers.gd")
const EXP_TABLE_PATH: String = "res://server/data/exp_table_cw.tres"

var _randomize_hp_mp: bool = true


func before_each() -> void:
	_randomize_hp_mp = ServerRules.randomize_hp_mp


func after_each() -> void:
	ServerRules.randomize_hp_mp = _randomize_hp_mp


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _levelled(job: int, level: int) -> CharacterStats:
	var stats := CharacterStats.new()
	stats.job = job
	stats.level = level
	return stats


func test_beginner_level_up() -> void:
	var stats := CharacterStats.new()
	var changed: Array[String] = CharacterGrowth.level_up(stats)
	assert_eq(changed, ["level", "max_hp", "max_mp", "ap"] as Array[String])
	assert_eq([stats.level, stats.max_hp, stats.max_mp, stats.ap], [2, 66, 17, 5])
	assert_eq(stats.sp.size(), 0)


## Up to level 10 the Beginner rates apply whatever the job; then the branch's.
func test_level_up_rates_by_branch() -> void:
	var expected: Dictionary = {
		100: [28, 12],
		200: [16, 22],
		300: [22, 17],
		400: [22, 17],
		0: [16, 12],
	}
	for job: int in expected:
		var stats: CharacterStats = _levelled(job, 20)
		var before: Array = [stats.max_hp, stats.max_mp]
		CharacterGrowth.level_up(stats)
		assert_eq(
			[stats.max_hp - int(before[0]), stats.max_mp - int(before[1])],
			expected[job],
			"job %d" % job,
		)
	var early: CharacterStats = _levelled(100, 9)
	CharacterGrowth.level_up(early)
	assert_eq([early.max_hp, early.max_mp], [66, 17])


## 3 SP per level within the job's range: 1st job up to 30, 2nd up to 70.
func test_level_up_sp_ranges() -> void:
	var first: CharacterStats = _levelled(100, 29)
	assert_true("sp" in CharacterGrowth.level_up(first))
	assert_eq(first.sp[100], 3)
	assert_false("sp" in CharacterGrowth.level_up(first))
	var second: CharacterStats = _levelled(110, 69)
	CharacterGrowth.level_up(second)
	assert_eq(second.sp[110], 3)
	CharacterGrowth.level_up(second)
	assert_eq(second.sp[110], 3)


func test_sp_gain_table() -> void:
	assert_eq(CharacterGrowth.get_sp_gain(0, 5), 0)
	assert_eq(CharacterGrowth.get_sp_gain(100, 30), 3)
	assert_eq(CharacterGrowth.get_sp_gain(100, 31), 0)
	assert_eq(CharacterGrowth.get_sp_gain(110, 70), 3)
	assert_eq(CharacterGrowth.get_sp_gain(110, 71), 0)
	assert_eq(CharacterGrowth.get_sp_gain(111, 120), 3)


func test_job_grade() -> void:
	var expected: Dictionary = { 0: 0, 1000: 0, 100: 1, 900: 1, 110: 2, 111: 3, 112: 4, 232: 4 }
	for job: int in expected:
		assert_eq(CharacterGrowth.get_job_grade(job), expected[job], "job %d" % job)


## CW: a level 11 Warrior has 572 HP (job rates from level 11 whenever the job came).
func test_level_eleven_warrior_has_572_hp() -> void:
	var stats := CharacterStats.new()
	for level: int in 10:
		CharacterGrowth.level_up(stats)
	assert_eq(stats.level, 11)
	var changed: Array[String] = CharacterGrowth.advance_job(stats, 100)
	assert_eq(changed, ["job", "max_hp", "max_mp", "sp"] as Array[String])
	assert_eq(stats.max_hp, 572)
	assert_eq(stats.job, 100)


func test_first_job_on_time() -> void:
	var stats: CharacterStats = _levelled(0, 10)
	CharacterGrowth.advance_job(stats, 100)
	assert_eq([stats.max_hp, stats.max_mp, stats.sp[100]], [400, 155, 1])


## Late at level 15: the job's extra per-level gains for levels 11-15 and 3 SP for each level past
## 10.
func test_first_job_late_catch_up() -> void:
	var warrior: CharacterStats = _levelled(0, 15)
	CharacterGrowth.advance_job(warrior, 100)
	assert_eq([warrior.max_hp, warrior.max_mp, warrior.sp[100]], [460, 155, 16])
	var magician: CharacterStats = _levelled(0, 15)
	CharacterGrowth.advance_job(magician, 200)
	assert_eq([magician.max_hp, magician.max_mp, magician.sp[200]], [200, 405, 16])
	var thief: CharacterStats = _levelled(0, 40)
	CharacterGrowth.advance_job(thief, 400)
	assert_eq([thief.max_hp, thief.max_mp, thief.sp[400]], [480, 405, 61])


## A warrior's 2nd job rolls 300-350 HP / 150-200 MP; with the rule off it takes the highest.
func test_warrior_second_job_grant() -> void:
	ServerRules.randomize_hp_mp = false
	var stats: CharacterStats = _levelled(100, 30)
	CharacterGrowth.advance_job(stats, 110, _rng(1))
	assert_eq([stats.max_hp, stats.max_mp, stats.sp[110]], [400, 205, 1])
	ServerRules.randomize_hp_mp = true
	var rolls: Array = []
	for seed_value: int in 20:
		var rolled: CharacterStats = _levelled(100, 35)
		CharacterGrowth.advance_job(rolled, 120, _rng(seed_value))
		assert_between(rolled.max_hp, 350, 400)
		assert_between(rolled.max_mp, 155, 205)
		assert_eq(rolled.sp[120], 16)
		rolls.append([rolled.max_hp, rolled.max_mp])
	assert_snapshot("life/warrior_second_job_rolls", rolls)


func test_other_second_jobs_fixed() -> void:
	var stats: CharacterStats = _levelled(200, 30)
	CharacterGrowth.advance_job(stats, 210, _rng(3))
	assert_eq([stats.max_hp, stats.max_mp], [200, 355])
	var bowman: CharacterStats = _levelled(300, 30)
	CharacterGrowth.advance_job(bowman, 310, null)
	assert_eq([bowman.max_hp, bowman.max_mp], [300, 255])


func test_advancement_caps_hp_mp() -> void:
	var stats: CharacterStats = _levelled(0, 10)
	stats.max_hp = 29900
	stats.max_mp = 29990
	CharacterGrowth.advance_job(stats, 100)
	assert_eq([stats.max_hp, stats.max_mp], [30000, 30000])


func test_spend_ap_basic_stats() -> void:
	var stats := CharacterStats.new()
	var rng: RandomNumberGenerator = _rng(1)
	assert_false(CharacterGrowth.spend_ap(stats, "strength", 1, rng), "no AP")
	stats.ap = 5
	assert_true(CharacterGrowth.spend_ap(stats, "strength", 3, rng))
	assert_eq([stats.strength, stats.ap], [15, 2])
	assert_false(CharacterGrowth.spend_ap(stats, "strength", 0, rng))
	assert_false(CharacterGrowth.spend_ap(stats, "level", 1, rng))
	assert_false(CharacterGrowth.spend_ap(stats, "luck", 3, rng), "more than the AP left")
	stats.dexterity = 998
	assert_false(CharacterGrowth.spend_ap(stats, "dexterity", 2, rng), "partly fitting is refused")
	assert_true(CharacterGrowth.spend_ap(stats, "dexterity", 1, rng))
	assert_eq([stats.dexterity, stats.ap], [999, 1])


## Max HP / MP AP take the range's highest with the rule off, and are remembered for an AP Reset.
func test_spend_ap_hp_mp_highest() -> void:
	ServerRules.randomize_hp_mp = false
	var stats: CharacterStats = _levelled(100, 30)
	stats.ap = 5
	assert_true(CharacterGrowth.spend_ap(stats, "max_hp", 2, null))
	assert_eq([stats.max_hp, stats.hp_mp_ap, stats.ap_max_hp, stats.ap], [98, 2, 48, 3])
	assert_true(CharacterGrowth.spend_ap(stats, "max_mp", 1, null))
	assert_eq([stats.max_mp, stats.hp_mp_ap, stats.ap_max_mp], [9, 3, 4])
	var beginner := CharacterStats.new()
	beginner.ap = 1
	CharacterGrowth.spend_ap(beginner, "max_mp", 1, null)
	assert_eq(beginner.max_mp, 13)


func test_spend_ap_hp_cap() -> void:
	ServerRules.randomize_hp_mp = false
	var stats: CharacterStats = _levelled(100, 30)
	stats.ap = 5
	stats.max_hp = 30000
	assert_false(CharacterGrowth.spend_ap(stats, "max_hp", 1, null))
	stats.max_hp = 29990
	assert_true(CharacterGrowth.spend_ap(stats, "max_hp", 1, null))
	assert_eq([stats.max_hp, stats.ap_max_hp], [30000, 10])


func test_spend_ap_rolled_ranges() -> void:
	ServerRules.randomize_hp_mp = true
	var gains: Array = []
	for job: int in [0, 100, 200, 300, 400]:
		var stats: CharacterStats = _levelled(job, 30)
		stats.ap = 40
		var rng: RandomNumberGenerator = _rng(job + 7)
		CharacterGrowth.spend_ap(stats, "max_hp", 20, rng)
		CharacterGrowth.spend_ap(stats, "max_mp", 20, rng)
		@warning_ignore("integer_division")
		var branch: int = job / 100
		var hp_range: Array = CharacterGrowth.HP_PER_AP[branch]
		var mp_range: Array = CharacterGrowth.MP_PER_AP[branch]
		assert_between(stats.ap_max_hp, 20 * int(hp_range[0]), 20 * int(hp_range[1]))
		assert_between(stats.ap_max_mp, 20 * int(mp_range[0]), 20 * int(mp_range[1]))
		gains.append([job, stats.ap_max_hp, stats.ap_max_mp])
	assert_snapshot("life/ap_hp_mp_rolls", gains)


func test_can_reset_ap() -> void:
	var stats := CharacterStats.new()
	assert_true(CharacterGrowth.can_reset_ap(stats))
	stats.strength = 4
	stats.dexterity = 4
	assert_false(CharacterGrowth.can_reset_ap(stats))
	stats.hp_mp_ap = 1
	assert_true(CharacterGrowth.can_reset_ap(stats))
	stats.hp_mp_ap = CharacterGrowth.RESET_AP_LIMIT + 1
	assert_false(CharacterGrowth.can_reset_ap(stats))


func test_reset_ap_returns_everything() -> void:
	var stats: CharacterStats = Helpers.make_stats(30, 100, 20, 10, 4, 6)
	stats.ap = 3
	stats.max_hp = 500
	stats.max_mp = 100
	stats.hp = 500
	stats.mp = 100
	stats.hp_mp_ap = 2
	stats.ap_max_hp = 48
	stats.ap_max_mp = 0
	var changed: Array[String] = CharacterGrowth.reset_ap(stats)
	assert_eq(
		changed,
		["ap", "max_hp", "max_mp", "hp", "mp", "strength", "dexterity", "intelligence", "luck"]
		as Array[String],
	)
	assert_eq([stats.strength, stats.dexterity, stats.intelligence, stats.luck], [4, 4, 4, 4])
	assert_eq([stats.ap, stats.max_hp, stats.hp, stats.max_mp, stats.mp], [29, 452, 452, 100, 100])
	assert_eq([stats.hp_mp_ap, stats.ap_max_hp, stats.ap_max_mp], [0, 0, 0])


func test_books() -> void:
	assert_eq(CharacterGrowth.get_books(0), [0] as Array[int])
	assert_eq(CharacterGrowth.get_books(100), [0, 100] as Array[int])
	assert_eq(CharacterGrowth.get_books(110), [0, 100, 110] as Array[int])
	assert_eq(CharacterGrowth.get_books(112), [0, 100, 110] as Array[int])
	assert_eq(CharacterGrowth.get_books(900), [0, 900] as Array[int])
	assert_eq(CharacterGrowth.get_book(1001001), 100)
	assert_eq(CharacterGrowth.get_book(1000), 0)


## Beginner SP = min(level, 10) − 1 − the three beginner skills' levels, never below 0.
func test_beginner_book_sp_is_computed() -> void:
	var stats: CharacterStats = _levelled(0, 5)
	assert_eq(CharacterGrowth.get_book_sp(stats, 0), 4)
	stats.level = 25
	assert_eq(CharacterGrowth.get_book_sp(stats, 0), 9)
	stats.skills[1000] = 3
	stats.skills[1001] = 3
	stats.skills[1002] = 3
	assert_eq(CharacterGrowth.get_book_sp(stats, 0), 0)
	stats.skills[1002] = 9
	assert_eq(CharacterGrowth.get_book_sp(stats, 0), 0)
	stats.sp[100] = 7
	assert_eq(CharacterGrowth.get_book_sp(stats, 100), 7)


func test_raise_state_and_listing() -> void:
	var stats: CharacterStats = _levelled(100, 20)
	var slash_blast: SkillData = Assets.skill(1001002)
	assert_eq(CharacterGrowth.get_raise_state(stats, slash_blast), 0, "needs Power Strike Lv 1")
	stats.skills[1001001] = 1
	assert_eq(CharacterGrowth.get_raise_state(stats, slash_blast), 1)
	stats.skills[1001002] = 20
	assert_eq(CharacterGrowth.get_raise_state(stats, slash_blast), -1)
	var hidden: SkillData = Assets.skill(2101005)
	assert_false(CharacterGrowth.is_listed(stats, hidden))
	stats.skills[2101005] = 1
	assert_true(CharacterGrowth.is_listed(stats, hidden))
	var never: SkillData = Helpers.make_skill(1001009, { "invisibleEvenSkillLevel": 1 }, { })
	stats.skills[1001009] = 1
	assert_false(CharacterGrowth.is_listed(stats, never))


func test_raisable_and_spend_sp() -> void:
	var stats: CharacterStats = _levelled(100, 20)
	stats.sp[100] = 5
	var power_strike: SkillData = Assets.skill(1001001)
	assert_eq(CharacterGrowth.get_raisable(stats, power_strike), 5)
	assert_false(CharacterGrowth.spend_sp(stats, power_strike, 6))
	assert_false(CharacterGrowth.spend_sp(stats, power_strike, 0))
	assert_true(CharacterGrowth.spend_sp(stats, power_strike, 3))
	assert_eq([stats.skills[1001001], stats.sp[100]], [3, 2])
	# Another job's book, or null.
	stats.sp[200] = 5
	assert_eq(CharacterGrowth.get_raisable(stats, Assets.skill(2001002)), 0)
	assert_eq(CharacterGrowth.get_raisable(stats, null), 0)
	# Room left before the max level caps it.
	stats.sp[100] = 50
	assert_eq(CharacterGrowth.get_raisable(stats, power_strike), 17)


## Beginner skills spend the computed SP (nothing stored).
func test_spend_beginner_sp() -> void:
	var stats: CharacterStats = _levelled(0, 10)
	var three_snails: SkillData = Assets.skill(SkillData.THREE_SNAILS)
	assert_eq(CharacterGrowth.get_raisable(stats, three_snails), 3)
	assert_true(CharacterGrowth.spend_sp(stats, three_snails, 2))
	assert_eq(stats.skills[SkillData.THREE_SNAILS], 2)
	assert_eq(stats.sp.size(), 0)
	assert_eq(CharacterGrowth.get_book_sp(stats, 0), 7)


## SP Reset: the job books' skills back to 0 and their SP to the books; beginner skills stay.
func test_reset_sp() -> void:
	var stats: CharacterStats = _levelled(110, 40)
	stats.skills[1001001] = 5
	stats.skills[1100000] = 3
	stats.skills[1000] = 1
	stats.skills[2001002] = 2
	stats.skills[1001002] = 0
	stats.sp[110] = 1
	assert_eq(CharacterGrowth.get_resettable_skills(stats), [1001001, 1100000] as Array[int])
	var cleared: Dictionary = CharacterGrowth.reset_sp(stats)
	assert_eq(cleared, { 1001001: 0, 1100000: 0 })
	assert_eq([stats.sp[100], stats.sp[110]], [5, 4])
	assert_eq([stats.skills[1001001], stats.skills[1000], stats.skills[2001002]], [0, 1, 2])


func test_exp_table_known_values() -> void:
	var table: ExpTableData = load(EXP_TABLE_PATH) as ExpTableData
	assert_not_null(table)
	assert_eq(table.get_max_level(), 100)
	assert_eq(table.get_exp_to_next(1), 15)
	assert_eq(table.get_exp_to_next(2), 34)
	assert_eq(table.get_exp_to_next(9), 1242)
	assert_eq(table.get_exp_to_next(10), 1716)
	assert_eq(table.get_exp_to_next(50), 709716)
	assert_eq(table.get_exp_to_next(0), -1)
	assert_eq(table.get_exp_to_next(100), -1)
	assert_gt(table.get_exp_to_next(99), 0)


func test_exp_table_snapshot() -> void:
	var table: ExpTableData = load(EXP_TABLE_PATH) as ExpTableData
	var rows: Array = []
	for level: int in range(1, 201):
		rows.append(table.get_exp_to_next(level))
	assert_snapshot("life/exp_table_cw", rows)
	for level: int in range(2, table.get_max_level()):
		assert_true(
			table.get_exp_to_next(level) > table.get_exp_to_next(level - 1),
			"rises at %d" % level,
		)
