## DamageFormulas' spells: roll_magic (CalcDamage::MDamage: fixed damage, mastery, elements, magic
## defense, crits), Heal's pool and its damage on undead (get_heal_pool, roll_heal), and the DoT
## formula (roll_dot).
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/life/life_helpers.gd")
const ENERGY_BOLT: int = 2001002
const FIRE_ARROW: int = 2101003
const SEEDS: int = 40


func _random(seed_value: int) -> CRand32:
	return CRand32.new(seed_value * 7919, seed_value * 104729 + 1, seed_value * 1299709 + 2)


func _mage() -> CharacterStats:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 0)
	stats.job = 200
	return stats


func _mob(level: int = 30, element: String = "", magic_defense: int = 0) -> MobData:
	return Helpers.make_mob(
		{ "level": level, "eva": 0, "MDDamage": magic_defense, "elemAttr": element }
	)


func _cast(
	stats: CharacterStats,
	mob: MobData,
	skill_id: int,
	seed_value: int,
	lines: int = 3,
	skill_level: int = 1,
	mob_stats: TemporaryStats = null,
) -> Array[int]:
	var result: Array[DamageFormulas.Line] = DamageFormulas.roll_magic(
		stats,
		mob,
		lines,
		_random(seed_value),
		Assets.skill(skill_id),
		skill_level,
		mob_stats,
	)
	return Helpers.damages(result)


## Three Snails' "fixdamage" always lands for exactly that much, whatever the avoid.
func test_three_snails_fixed_damage() -> void:
	var stats: CharacterStats = _mage()
	stats.accuracy = 1
	var mob: MobData = Helpers.make_mob({ "level": 99, "eva": 9999, "MDDamage": 500 })
	assert_eq(_cast(stats, mob, SkillData.THREE_SNAILS, 1), [15, 15, 15])
	assert_eq(_cast(stats, mob, SkillData.THREE_SNAILS, 1, 1, 3), [40])


## Energy Bolt Lv 1: 90 % × MAD × (INT × 0.14..1 / 125 + 1).
func test_energy_bolt_bounds() -> void:
	for seed_value: int in SEEDS:
		for damage: int in _cast(_mage(), _mob(), ENERGY_BOLT, seed_value):
			assert_between(damage, 75, 95)


## Worked by hand from this seed's draws (lines take draws 0-2, 3-5, 6-8).
func test_explicit_energy_bolt_values() -> void:
	var result: Array[DamageFormulas.Line] = DamageFormulas.roll_magic(
		_mage(),
		_mob(),
		3,
		CRand32.new(0x12345678, 0x9ABCDEF0, 0x0FEDCBA9),
		Assets.skill(ENERGY_BOLT),
		1,
	)
	assert_eq(Helpers.lines_to_array(result), [[87, false], [94, false], [77, false]])


func test_magic_takes_eleven_draws() -> void:
	var used: CRand32 = _random(8)
	var twin: CRand32 = _random(8)
	DamageFormulas.roll_magic(_mage(), _mob(), 5, used, Assets.skill(ENERGY_BOLT), 1)
	for index: int in DamageFormulas.DRAWS_PER_MOB:
		twin.next()
	assert_eq(used.next(), twin.next())


func test_fire_arrow_weak_mob_takes_more() -> void:
	for seed_value: int in SEEDS:
		var neutral: Array[int] = _cast(_mage(), _mob(), FIRE_ARROW, seed_value)
		var weak: Array[int] = _cast(_mage(), _mob(30, "F3"), FIRE_ARROW, seed_value)
		var resist: Array[int] = _cast(_mage(), _mob(30, "F2"), FIRE_ARROW, seed_value)
		for index: int in neutral.size():
			assert_almost_eq(float(weak[index]), neutral[index] * 1.25, 1.0)
			assert_almost_eq(float(resist[index]), neutral[index] * 0.75, 1.0)


## An immune mob (rate 0) still takes the 1-damage floor on every line that hits.
func test_immune_element_deals_one() -> void:
	assert_eq(_cast(_mage(), _mob(30, "F1"), FIRE_ARROW, 2), [1, 1, 1])


func test_elemental_crash_lifts_immunity() -> void:
	var crashed: TemporaryStats = TemporaryStats.for_mob()
	crashed.set_stat(DamageFormulas.ELEMENTAL_CRASH, 1, 1, TemporaryStats.NO_END)
	var neutral: Array[int] = _cast(_mage(), _mob(), FIRE_ARROW, 2)
	assert_eq(_cast(_mage(), _mob(30, "F1"), FIRE_ARROW, 2, 3, 1, crashed), neutral)


func test_magic_defense_halves_at_one_hundred() -> void:
	for seed_value: int in SEEDS:
		var open: Array[int] = _cast(_mage(), _mob(), ENERGY_BOLT, seed_value)
		var armored: Array[int] = _cast(_mage(), _mob(30, "", 100), ENERGY_BOLT, seed_value)
		for index: int in open.size():
			assert_almost_eq(float(armored[index]), open[index] / 2.0, 1.0)


func test_magic_misses_high_avoid() -> void:
	var stats: CharacterStats = _mage()
	stats.accuracy = 10
	var mob: MobData = Helpers.make_mob({ "level": 30, "eva": 9999 })
	assert_eq(_cast(stats, mob, ENERGY_BOLT, 4), [0, 0, 0])


func test_magic_critical_first_line() -> void:
	var critical: CharacterStats = _mage()
	critical.critical_rate = 100
	for seed_value: int in SEEDS:
		var plain: Array[int] = _cast(_mage(), _mob(), ENERGY_BOLT, seed_value, 1)
		var result: Array[DamageFormulas.Line] = DamageFormulas.roll_magic(
			critical,
			_mob(),
			1,
			_random(seed_value),
			Assets.skill(ENERGY_BOLT),
			1,
		)
		assert_true(result[0].critical)
		assert_almost_eq(float(result[0].damage), plain[0] * 1.2, 1.5)


func test_roll_magic_snapshot_table() -> void:
	var stats: CharacterStats = _mage()
	stats.accuracy = 90
	stats.magic_attack = 140
	stats.total_intelligence = 160
	stats.critical_rate = 10
	var table: Array = []
	for skill_id: int in [
		ENERGY_BOLT,
		2001003,
		FIRE_ARROW,
		2201003,
		2201004,
		2301004,
		SkillData.THREE_SNAILS,
	]:
		for mob_id: int in [6, 21, 30, 25, 700001]:
			for seed_value: int in 5:
				var result: Array[DamageFormulas.Line] = DamageFormulas.roll_magic(
					stats,
					Assets.mob(mob_id),
					2,
					_random(seed_value),
					Assets.skill(skill_id),
					10,
				)
				table.append([skill_id, mob_id, seed_value, Helpers.lines_to_array(result)])
	assert_snapshot("life/roll_magic_table", table)


## Pool = trunc(((INT · r + LUK) / 1000 + 2.5) × MAD × x / 100 × ((t − 1) · 0.5 + 1)); Heal Lv 1 x =
## 40.
func test_heal_pool_formula() -> void:
	var stats: CharacterStats = _mage()
	stats.total_intelligence = 500
	stats.total_luck = 500
	stats.magic_attack = 100
	var heal: SkillData = Assets.skill(SkillData.HEAL)
	assert_eq(DamageFormulas.get_heal_pool(stats, heal, 1, 1, 1.0), 140)
	assert_eq(DamageFormulas.get_heal_pool(stats, heal, 1, 3, 1.0), 280)
	assert_eq(DamageFormulas.get_heal_pool(stats, heal, 1, 6, 1.0), 490)


## Heal on undead: pool / t / 1.5 with r in 0.1 .. 1.2, one line.
func test_roll_heal_within_pool_bounds() -> void:
	var stats: CharacterStats = _mage()
	stats.total_intelligence = 300
	stats.total_luck = 40
	stats.magic_attack = 120
	var heal: SkillData = Assets.skill(SkillData.HEAL)
	var mob: MobData = _mob(30, "H3")
	for t: int in [1, 2, 4]:
		var low: int = int(DamageFormulas.get_heal_pool(stats, heal, 10, t, 0.1) / float(t) / 1.5)
		var high: int = int(DamageFormulas.get_heal_pool(stats, heal, 10, t, 1.2) / float(t) / 1.5)
		for seed_value: int in SEEDS:
			var result: Array[DamageFormulas.Line] = DamageFormulas.roll_heal(
				stats,
				mob,
				_random(seed_value),
				heal,
				10,
				t,
			)
			assert_eq(result.size(), 1)
			assert_between(result[0].damage, low, high + 1)


## Without a critical rate Heal takes one draw; with one, a second for the crit.
func test_roll_heal_draws() -> void:
	var stats: CharacterStats = _mage()
	var heal: SkillData = Assets.skill(SkillData.HEAL)
	var used: CRand32 = _random(2)
	var twin: CRand32 = _random(2)
	DamageFormulas.roll_heal(stats, _mob(), used, heal, 1, 1)
	twin.next()
	assert_eq(used.next(), twin.next())
	stats.critical_rate = 50
	used = _random(2)
	twin = _random(2)
	DamageFormulas.roll_heal(stats, _mob(), used, heal, 1, 1)
	twin.next()
	twin.next()
	assert_eq(used.next(), twin.next())


func test_roll_heal_snapshot() -> void:
	var stats: CharacterStats = _mage()
	stats.total_intelligence = 250
	stats.total_luck = 30
	stats.magic_attack = 150
	stats.critical_rate = 20
	var heal: SkillData = Assets.skill(SkillData.HEAL)
	var table: Array = []
	for mob_id: int in [21, 43, 700002]:
		for t: int in [1, 3]:
			for seed_value: int in 5:
				var result: Array[DamageFormulas.Line] = DamageFormulas.roll_heal(
					stats,
					Assets.mob(mob_id),
					_random(seed_value),
					heal,
					15,
					t,
				)
				table.append([mob_id, t, seed_value, Helpers.lines_to_array(result)])
	assert_snapshot("life/roll_heal_table", table)


## DoT: dot / 100 × MAD × (INT / 125 + 1) × element rate (Invincible Lv 1: dot 10).
func test_dot_formula() -> void:
	var stats: CharacterStats = _mage()
	stats.magic_attack = 100
	stats.total_intelligence = 125
	stats.critical_rate = 0
	var invincible: SkillData = Assets.skill(2301002)
	assert_eq(DamageFormulas.roll_dot(stats, invincible, 1, _mob(30), null, 0), [20, false])


## A mob above the character divides by the level scale (1 + 0.005 × gap² under 10 levels, 1 + 0.05 × gap from 10);
## a crit draw below the rate multiplies.
func test_dot_level_gap_and_critical() -> void:
	var stats: CharacterStats = _mage()
	stats.magic_attack = 100
	stats.total_intelligence = 125
	stats.critical_rate = 30
	stats.critical_damage = 20
	var invincible: SkillData = Assets.skill(2301002)
	assert_eq(DamageFormulas.roll_dot(stats, invincible, 1, _mob(40), null, 99), [13, false])
	assert_eq(DamageFormulas.roll_dot(stats, invincible, 1, _mob(35), null, 99), [17, false])
	assert_eq(DamageFormulas.roll_dot(stats, invincible, 1, _mob(30), null, 29), [24, true])
	assert_eq(DamageFormulas.roll_dot(stats, invincible, 1, _mob(30), null, 30), [20, false])
	assert_eq(DamageFormulas.roll_dot(stats, invincible, 1, _mob(20), null, 99), [20, false])


## An immune element deals nothing (not the 1 floor).
func test_dot_immune_element_is_zero() -> void:
	var poison: SkillData = Helpers.make_skill(1, { "elemAttr": "s" }, { "dot": 10 })
	assert_eq(DamageFormulas.roll_dot(_mage(), poison, 1, Assets.mob(13), null, 0), [0, false])
	var tiny: SkillData = Helpers.make_skill(1, { }, { "dot": 0 })
	assert_eq(DamageFormulas.roll_dot(_mage(), tiny, 1, _mob(), null, 99), [1, false])
