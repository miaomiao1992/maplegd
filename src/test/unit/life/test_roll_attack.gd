## DamageFormulas.roll_attack (CalcDamage::PDamage): draws, hit rolls, the stat / base rolls within
## the weapon formula, skills (Lucky Seven, Power Knockback, Power Strike, Iron Arrow), defense,
## level scale, physical immunity, Darkness, crits, Spear Mastery's defense ignore and the damage
## cap.
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/life/life_helpers.gd")
const SWORD: int = 1302000
const DAGGER: int = 1332000
const SPEAR: int = 1432000
const BOW: int = 1452000
const CROSSBOW: int = 1462000
const CLAW: int = 1472000
const SWING_O1: int = 5
const STAB_O1: int = 16
const SHOOT1: int = 22
const PRONE_STAB: int = 25
const SEEDS: int = 40


func _plain_mob(level: int = 30, eva: int = 0, defense: int = 0) -> MobData:
	return Helpers.make_mob({ "level": level, "eva": eva, "PDDamage": defense })


func _random(seed_value: int) -> CRand32:
	return CRand32.new(seed_value * 7919, seed_value * 104729 + 1, seed_value * 1299709 + 2)


func _roll(
	stats: CharacterStats,
	weapon_id: int,
	action: int,
	mob: MobData,
	seed_value: int,
	lines: int = 3,
	skill: SkillData = null,
	skill_level: int = 0,
	mob_stats: TemporaryStats = null,
	target_index: int = 0,
) -> Array[int]:
	var result: Array[DamageFormulas.Line] = DamageFormulas.roll_attack(
		stats,
		weapon_id,
		action,
		mob,
		lines,
		_random(seed_value),
		0,
		skill,
		skill_level,
		mob_stats,
		target_index,
	)
	return Helpers.damages(result)


## Every line of a basic sword swing lies within the formula's bounds: (base + STR × M / 100 × 1.8 +
## DEX / 100) × weapon attack, M = 0.07 without mastery.
func test_basic_swing_within_formula_bounds() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	var low: int = int((0.8 + 100 * 0.07 / 100.0 * 1.8 + 0.5) * 50)
	var high: int = int((1.0 + 1.8 + 0.5) * 50)
	var seen: Array[int] = []
	for seed_value: int in SEEDS:
		for damage: int in _roll(stats, SWORD, SWING_O1, _plain_mob(), seed_value):
			assert_between(damage, low, high)
			seen.append(damage)
	assert_eq(seen.size(), SEEDS * 3)
	assert_gt(seen.max() - seen.min(), 40, "rolls spread over the range")


func test_takes_eleven_draws_per_mob() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	var used: CRand32 = _random(3)
	var twin: CRand32 = _random(3)
	DamageFormulas.roll_attack(stats, SWORD, SWING_O1, _plain_mob(), 6, used)
	for index: int in DamageFormulas.DRAWS_PER_MOB:
		twin.next()
	assert_eq(used.next(), twin.next())


## Worked by hand from the 11 draws of this seed (lines take draws 0-3, 4-7, 8-0 and 1-4).
func test_explicit_basic_swing_values() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	var result: Array[DamageFormulas.Line] = DamageFormulas.roll_attack(
		stats,
		SWORD,
		SWING_O1,
		_plain_mob(),
		4,
		CRand32.new(0x12345678, 0x9ABCDEF0, 0x0FEDCBA9),
	)
	assert_eq(
		Helpers.lines_to_array(result),
		[[130, false], [134, false], [121, false], [145, false]],
	)


## No weapon id: no stat terms (multiplier 0), only the base roll × weapon attack.
func test_no_weapon_hits_only_base_roll() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	stats.total_dexterity = 0
	for seed_value: int in SEEDS:
		for damage: int in _roll(stats, 0, SWING_O1, _plain_mob(), seed_value):
			assert_between(damage, 40, 50)


## proneStab: base 0.2-0.3, every term over 300 (attack power over 150), multiplier 1.
func test_prone_stab_crouch_bounds() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	for seed_value: int in SEEDS:
		for damage: int in _roll(stats, SWORD, PRONE_STAB, _plain_mob(), seed_value):
			assert_between(damage, 19, 40)


## Lucky Seven with a claw: LUK × 3.0 and its "z" / 1000 as mastery, whatever the weapon mastery.
func test_lucky_seven_ignores_mastery() -> void:
	var lucky_seven: SkillData = Assets.skill(DamageFormulas.LUCKY_SEVEN)
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	stats.job = 400
	var mastered: CharacterStats = Helpers.make_fighter(30, 999, 50)
	mastered.job = 400
	mastered.weapon_mastery = 10
	for seed_value: int in SEEDS:
		var plain: Array[int] = _roll(
			stats,
			CLAW,
			SWING_O1,
			_plain_mob(),
			seed_value,
			2,
			lucky_seven,
			1,
		)
		var with_mastery: Array[int] = _roll(
			mastered,
			CLAW,
			SWING_O1,
			_plain_mob(),
			seed_value,
			2,
			lucky_seven,
			1,
		)
		assert_eq(with_mastery, plain)


## Lucky Seven Lv 1: 60 % × (0.8..1.0 + LUK × 0.5..1 / 100 × 3 + (STR + DEX) / 100) × weapon attack.
func test_lucky_seven_bounds_use_luck() -> void:
	var lucky_seven: SkillData = Assets.skill(DamageFormulas.LUCKY_SEVEN)
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	var low: int = int(0.6 * (0.8 + 60 * 0.5 / 100.0 * 3.0 + 1.5) * 50)
	var high: int = int(0.6 * (1.0 + 60 / 100.0 * 3.0 + 1.5) * 50)
	for seed_value: int in SEEDS:
		var damages: Array[int] = _roll(
			stats,
			CLAW,
			SWING_O1,
			_plain_mob(),
			seed_value,
			2,
			lucky_seven,
			1,
		)
		for damage: int in damages:
			assert_between(damage, low, high)


## Without a claw Lucky Seven takes the weapon's own formula, so mastery matters.
func test_lucky_seven_without_claw_uses_weapon_mastery() -> void:
	var lucky_seven: SkillData = Assets.skill(DamageFormulas.LUCKY_SEVEN)
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	var mastered: CharacterStats = Helpers.make_fighter(30, 999, 50)
	mastered.weapon_mastery = 10
	var differs: bool = false
	for seed_value: int in SEEDS:
		var plain: Array[int] = _roll(
			stats,
			DAGGER,
			STAB_O1,
			_plain_mob(),
			seed_value,
			2,
			lucky_seven,
			1,
		)
		var with_mastery: Array[int] = _roll(
			mastered,
			DAGGER,
			STAB_O1,
			_plain_mob(),
			seed_value,
			2,
			lucky_seven,
			1,
		)
		differs = differs or plain != with_mastery
	assert_true(differs)


## Power Knockback (3001003) always crits, even at a 0 % critical rate.
func test_power_knockback_always_critical() -> void:
	var skill: SkillData = Assets.skill(3001003)
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	for seed_value: int in 10:
		var result: Array[DamageFormulas.Line] = DamageFormulas.roll_attack(
			stats,
			BOW,
			SHOOT1,
			_plain_mob(),
			2,
			_random(seed_value),
			0,
			skill,
			1,
		)
		for line: DamageFormulas.Line in result:
			assert_true(line.critical)


## A skill multiplies by its "damage" / 100 (Power Strike Lv 1: 160 %), same draws as a basic
## attack.
func test_power_strike_damage_rate() -> void:
	var skill: SkillData = Assets.skill(1001001)
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	for seed_value: int in SEEDS:
		var basic: Array[int] = _roll(stats, SWORD, SWING_O1, _plain_mob(), seed_value, 1)
		var strike: Array[int] = _roll(
			stats,
			SWORD,
			SWING_O1,
			_plain_mob(),
			seed_value,
			1,
			skill,
			1,
		)
		assert_almost_eq(float(strike[0]), basic[0] * 1.6, 2.0)


func test_high_avoid_mob_makes_every_line_miss() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	stats.critical_rate = 100
	for seed_value: int in SEEDS:
		var result: Array[DamageFormulas.Line] = DamageFormulas.roll_attack(
			stats,
			SWORD,
			SWING_O1,
			_plain_mob(30, 9999),
			3,
			_random(seed_value),
		)
		assert_eq(Helpers.lines_to_array(result), [[0, false], [0, false], [0, false]])


## Accuracy beyond avoid by the auto-hit margin always hits, except on bosses (accuracy 999 at the
## same level: 391.8 against 360 avoid, margin 31.8 ≥ 25).
func test_auto_hit_margin_not_for_bosses() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	var boss: MobData = Helpers.make_mob({ "level": 30, "eva": 360, "boss": 1 })
	var boss_misses: int = 0
	for seed_value: int in SEEDS:
		for damage: int in _roll(stats, SWORD, SWING_O1, _plain_mob(30, 360), seed_value):
			assert_gt(damage, 0)
		boss_misses += _roll(stats, SWORD, SWING_O1, boss, seed_value).count(0)
	assert_gt(boss_misses, 0)


## Process 128 (marker) always hits, bosses too.
func test_always_hit_process_hits_any_avoid() -> void:
	var skill: SkillData = Helpers.make_skill(
		1201004,
		{ "processtype": 1, "additional_process": { "0": 128 } },
		{ "damage": 100 },
	)
	var stats: CharacterStats = Helpers.make_fighter(30, 1, 50)
	var boss: MobData = Helpers.make_mob({ "level": 30, "eva": 99999, "boss": 1 })
	for seed_value: int in 10:
		for damage: int in _roll(stats, SWORD, SWING_O1, boss, seed_value, 3, skill, 1):
			assert_gt(damage, 0)


func test_mob_indie_avoid_makes_lines_miss() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	var mob_stats: TemporaryStats = TemporaryStats.for_mob()
	mob_stats.set_stat(TemporaryStats.MOB_INDIE_EVA, 9999, 1, TemporaryStats.NO_END)
	assert_eq(_roll(stats, SWORD, SWING_O1, _plain_mob(), 1, 3, null, 0, mob_stats), [0, 0, 0])


## Physically immune mobs take their PImmuneDamage (at least 1) on every line; never a miss or a
## crit.
func test_physical_immunity_deals_pimmune_damage() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 1, 50)
	stats.critical_rate = 100
	var immune: MobData = Helpers.make_mob(
		{ "level": 30, "eva": 9999, "PImmune": 1, "PImmuneDamage": 7 }
	)
	var result: Array[DamageFormulas.Line] = DamageFormulas.roll_attack(
		stats,
		SWORD,
		SWING_O1,
		immune,
		3,
		_random(5),
	)
	assert_eq(Helpers.lines_to_array(result), [[7, false], [7, false], [7, false]])
	var no_value: MobData = Helpers.make_mob({ "level": 30, "PImmune": 1, "PImmuneDamage": 0 })
	assert_eq(_roll(stats, SWORD, SWING_O1, no_value, 5), [1, 1, 1])
	var mob_stats: TemporaryStats = TemporaryStats.for_mob()
	mob_stats.set_stat(TemporaryStats.MOB_PIMMUNE, 1, 140, TemporaryStats.NO_END)
	assert_eq(_roll(stats, SWORD, SWING_O1, _plain_mob(), 5, 2, null, 0, mob_stats), [1, 1])


## Damage × 100 / (defense + 100): 100 defense halves it.
func test_mob_defense_halves_at_one_hundred() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	for seed_value: int in SEEDS:
		var open: Array[int] = _roll(stats, SWORD, SWING_O1, _plain_mob(), seed_value)
		var armored: Array[int] = _roll(stats, SWORD, SWING_O1, _plain_mob(30, 0, 100), seed_value)
		for index: int in open.size():
			assert_almost_eq(float(armored[index]), open[index] / 2.0, 1.0)


func test_mob_indie_defense_applies() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	var mob_stats: TemporaryStats = TemporaryStats.for_mob()
	mob_stats.set_stat(TemporaryStats.MOB_INDIE_PDD, 100, 1, TemporaryStats.NO_END)
	var open: Array[int] = _roll(stats, SWORD, SWING_O1, _plain_mob(), 9)
	var buffed: Array[int] = _roll(stats, SWORD, SWING_O1, _plain_mob(), 9, 3, null, 0, mob_stats)
	for index: int in open.size():
		assert_almost_eq(float(buffed[index]), open[index] / 2.0, 1.0)


## A mob 10 levels higher divides damage by 1.5 (accuracy 999 still hits).
func test_level_scale_divides_damage() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	for seed_value: int in SEEDS:
		var even: Array[int] = _roll(stats, SWORD, SWING_O1, _plain_mob(30), seed_value)
		var higher: Array[int] = _roll(stats, SWORD, SWING_O1, _plain_mob(40), seed_value)
		for index: int in even.size():
			assert_almost_eq(float(higher[index]), even[index] / 1.5, 1.0)


## Darkness n: a line hits only when its draw > n / 100; at 100 nothing hits, at 0 there is no
## check.
func test_darkness_blocks_hits() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	var reason: int = 121 | (1 << 16)
	stats.temporary.set_stat(TemporaryStats.DARKNESS, 100, reason, TemporaryStats.NO_END)
	assert_eq(_roll(stats, SWORD, SWING_O1, _plain_mob(), 2), [0, 0, 0])
	stats.temporary.set_stat(TemporaryStats.DARKNESS, 0, reason, TemporaryStats.NO_END)
	for damage: int in _roll(stats, SWORD, SWING_O1, _plain_mob(), 2):
		assert_gt(damage, 0)
	stats.temporary.set_stat(TemporaryStats.DARKNESS, 50, reason, TemporaryStats.NO_END)
	var misses: int = 0
	var hits: int = 0
	for seed_value: int in SEEDS:
		var damages: Array[int] = _roll(stats, SWORD, SWING_O1, _plain_mob(), seed_value)
		misses += damages.count(0)
		hits += damages.size() - damages.count(0)
	assert_gt(misses, 0)
	assert_gt(hits, 0)


## A crit multiplies by (critical damage + 100) / 100; the first line has the same draws either way.
func test_critical_multiplies_first_line() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	var critical: CharacterStats = Helpers.make_fighter(30, 999, 50)
	critical.critical_rate = 100
	critical.critical_damage = 50
	for seed_value: int in SEEDS:
		var plain: Array[int] = _roll(stats, SWORD, SWING_O1, _plain_mob(), seed_value, 1)
		var result: Array[DamageFormulas.Line] = DamageFormulas.roll_attack(
			critical,
			SWORD,
			SWING_O1,
			_plain_mob(),
			1,
			_random(seed_value),
		)
		assert_true(result[0].critical)
		assert_almost_eq(float(result[0].damage), plain[0] * 1.5, 1.5)


## Iron Arrow loses 20 % per target along the arrow: × 0.8^index.
func test_iron_arrow_falloff_per_target() -> void:
	var skill: SkillData = Assets.skill(SkillData.IRON_ARROW)
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	for seed_value: int in SEEDS:
		var first: Array[int] = _roll(
			stats,
			CROSSBOW,
			23,
			_plain_mob(),
			seed_value,
			1,
			skill,
			1,
			null,
			0,
		)
		var third: Array[int] = _roll(
			stats,
			CROSSBOW,
			23,
			_plain_mob(),
			seed_value,
			1,
			skill,
			1,
			null,
			2,
		)
		assert_almost_eq(float(third[0]), first[0] * 0.64, 1.0)


## Other skills ignore the target index.
func test_target_index_ignored_without_iron_arrow() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	var first: Array[int] = _roll(stats, SWORD, SWING_O1, _plain_mob(), 4, 3, null, 0, null, 0)
	var third: Array[int] = _roll(stats, SWORD, SWING_O1, _plain_mob(), 4, 3, null, 0, null, 2)
	assert_eq(third, first)


func test_damage_capped_at_max() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 1000000)
	assert_eq(_roll(stats, SWORD, SWING_O1, _plain_mob(), 1), [99999, 99999, 99999])


func test_damage_at_least_one() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 1)
	assert_eq(_roll(stats, SWORD, SWING_O1, _plain_mob(30, 0, 99999), 1), [1, 1, 1])


## Spear Mastery: spearmen with a spear ignore the mob's defense on its "prop" % of mobs (the first
## draw).
func test_spear_mastery_ignores_defense_sometimes() -> void:
	var stats: CharacterStats = Helpers.make_fighter(30, 999, 50)
	stats.job = 130
	stats.skills[Passives.SPEAR_MASTERY] = 20
	var fortress: MobData = _plain_mob(30, 0, 99999)
	var ignored: int = 0
	for seed_value: int in 200:
		var damages: Array[int] = _roll(stats, SPEAR, STAB_O1, fortress, seed_value, 2)
		if damages.max() > 1:
			ignored += 1
			assert_true(damages.min() > 1, "the ignore covers every line of the mob")
	assert_between(ignored, 15, 70)
	# Without a spear, or as a Fighter, the check doesn't run.
	assert_eq(_roll(stats, SWORD, STAB_O1, fortress, 3, 2).max(), 1)
	stats.job = 110
	for seed_value: int in 50:
		assert_eq(_roll(stats, SPEAR, STAB_O1, fortress, seed_value, 2).max(), 1)


func test_roll_attack_snapshot_table() -> void:
	var lucky_seven: SkillData = Assets.skill(DamageFormulas.LUCKY_SEVEN)
	var power_strike: SkillData = Assets.skill(1001001)
	var double_stab: SkillData = Assets.skill(4001002)
	var stats: CharacterStats = Helpers.make_fighter(25, 120, 45)
	stats.critical_rate = 15
	stats.attack_power = 6
	stats.weapon_mastery = 3
	var mobs: Array[MobData] = [Assets.mob(8), Assets.mob(22), Assets.mob(24), Assets.mob(700004)]
	var configs: Array = [
		[SWORD, SWING_O1, null, 0],
		[SWORD, STAB_O1, power_strike, 5],
		[DAGGER, STAB_O1, double_stab, 3],
		[CLAW, SWING_O1, lucky_seven, 10],
		[BOW, SHOOT1, null, 0],
		[SPEAR, PRONE_STAB, null, 0],
		[0, SWING_O1, null, 0],
	]
	var table: Array = []
	for config: Array in configs:
		for mob: MobData in mobs:
			for seed_value: int in 6:
				var result: Array[DamageFormulas.Line] = DamageFormulas.roll_attack(
					stats,
					int(config[0]),
					int(config[1]),
					mob,
					3,
					_random(seed_value),
					4,
					config[2] as SkillData,
					int(config[3]),
				)
				table.append(
					[config[0], config[1], mob.id, seed_value, Helpers.lines_to_array(result)]
				)
	assert_snapshot("life/roll_attack_table", table)
