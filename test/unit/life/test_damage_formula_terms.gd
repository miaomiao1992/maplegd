## DamageFormulas' building blocks: mastery, level scale, action types, the weapon formula table,
## mob defense / avoid, element rates (incl. Elemental Crash), physical immunity and the stat
## window's range.
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/life/life_helpers.gd")

const ALL_WEAPON_TYPES: Array[int] = [
	0,
	30,
	31,
	32,
	33,
	37,
	38,
	39,
	40,
	41,
	42,
	43,
	44,
	45,
	46,
	47,
	48,
	49,
]
const ALL_ACTION_TYPES: Array[int] = [0, 1, 2, 3, 4, 6]


func after_each() -> void:
	ClientRules.client = ClientRules.Client.CLASSIC_WORLD


func test_mastery_rate_formula() -> void:
	assert_almost_eq(DamageFormulas.get_mastery_rate(0), 0.07, 1e-9)
	assert_almost_eq(DamageFormulas.get_mastery_rate(1), 0.14, 1e-9)
	assert_almost_eq(DamageFormulas.get_mastery_rate(10), 0.77, 1e-9)


func test_level_scale_is_one_when_mob_not_higher() -> void:
	assert_eq(DamageFormulas.get_level_scale(10, 10), 1.0)
	assert_eq(DamageFormulas.get_level_scale(5, 30), 1.0)
	# A mob level of 0 (missing) never scales.
	assert_eq(DamageFormulas.get_level_scale(0, 1), 1.0)


## Gap below 10: 1 + gap² × 0.005; from 10: 1 + gap × 0.05.
func test_level_scale_quadratic_then_linear() -> void:
	assert_almost_eq(DamageFormulas.get_level_scale(11, 10), 1.005, 1e-9)
	assert_almost_eq(DamageFormulas.get_level_scale(19, 10), 1.405, 1e-9)
	assert_almost_eq(DamageFormulas.get_level_scale(20, 10), 1.5, 1e-9)
	assert_almost_eq(DamageFormulas.get_level_scale(50, 10), 3.0, 1e-9)


func test_level_scale_table() -> void:
	var table: Array = []
	for gap: int in range(-2, 25):
		table.append([gap, DamageFormulas.get_level_scale(30 + gap, 30)])
	assert_snapshot("life/level_scale_table", table)


## CW action numbers: swings (shoot with a claw), stabs, shots, proneStab crouches, savage stabs,
## avenger shoots, others are mixed.
func test_action_type_by_action_name() -> void:
	var sword: WeaponAttack.WeaponType = WeaponAttack.WeaponType.ONE_HANDED_SWORD
	assert_eq(DamageFormulas.get_action_type(5, sword), DamageFormulas.ActionType.SWING)
	assert_eq(
		DamageFormulas.get_action_type(5, WeaponAttack.WeaponType.CLAW),
		DamageFormulas.ActionType.SHOOT,
	)
	assert_eq(DamageFormulas.get_action_type(16, sword), DamageFormulas.ActionType.STAB)
	assert_eq(
		DamageFormulas.get_action_type(22, WeaponAttack.WeaponType.BOW),
		DamageFormulas.ActionType.SHOOT,
	)
	assert_eq(
		DamageFormulas.get_action_type(24, WeaponAttack.WeaponType.BOW),
		DamageFormulas.ActionType.SHOOT,
	)
	assert_eq(DamageFormulas.get_action_type(25, sword), DamageFormulas.ActionType.CROUCH)
	assert_eq(
		DamageFormulas.get_action_type(47, WeaponAttack.WeaponType.DAGGER),
		DamageFormulas.ActionType.STAB,
	)
	assert_eq(
		DamageFormulas.get_action_type(48, WeaponAttack.WeaponType.CLAW),
		DamageFormulas.ActionType.SHOOT,
	)
	assert_eq(
		DamageFormulas.get_action_type(42, WeaponAttack.WeaponType.WAND),
		DamageFormulas.ActionType.MIXED,
	)
	assert_eq(DamageFormulas.get_action_type(999, sword), DamageFormulas.ActionType.MIXED)


func test_action_type_table_both_clients() -> void:
	var table: Dictionary = { }
	var sword: WeaponAttack.WeaponType = WeaponAttack.WeaponType.ONE_HANDED_SWORD
	for client: ClientRules.Client in [ClientRules.Client.CLASSIC_WORLD, ClientRules.Client.V83]:
		ClientRules.client = client
		var rows: Array = []
		for action: int in range(0, 64):
			rows.append(
				[
					action,
					DamageFormulas.get_action_type(action, sword),
					DamageFormulas.get_action_type(action, WeaponAttack.WeaponType.CLAW),
				],
			)
		table[client] = rows
	assert_snapshot("life/action_type_table", table)


## Process 123 is mixed; process 48 takes the weapon's default; otherwise the action's type stays.
func test_skill_action_type_processes() -> void:
	var mixed: SkillData = Helpers.make_skill(1, { "processtype": 123 }, { })
	assert_eq(
		DamageFormulas.get_skill_action_type(
			mixed,
			DamageFormulas.ActionType.STAB,
			WeaponAttack.WeaponType.SPEAR,
		),
		DamageFormulas.ActionType.MIXED,
	)
	# Threaten (1201004) lists process 48.
	var threaten: SkillData = Assets.skill(1201004)
	assert_eq(
		DamageFormulas.get_skill_action_type(
			threaten,
			DamageFormulas.ActionType.MIXED,
			WeaponAttack.WeaponType.ONE_HANDED_BLUNT,
		),
		DamageFormulas.ActionType.SWING,
	)
	assert_eq(
		DamageFormulas.get_skill_action_type(
			threaten,
			DamageFormulas.ActionType.MIXED,
			WeaponAttack.WeaponType.POLEARM,
		),
		DamageFormulas.ActionType.SWING,
	)
	assert_eq(
		DamageFormulas.get_skill_action_type(
			threaten,
			DamageFormulas.ActionType.MIXED,
			WeaponAttack.WeaponType.CROSSBOW,
		),
		DamageFormulas.ActionType.SHOOT,
	)
	assert_eq(
		DamageFormulas.get_skill_action_type(
			threaten,
			DamageFormulas.ActionType.MIXED,
			WeaponAttack.WeaponType.ONE_HANDED_SWORD,
		),
		DamageFormulas.ActionType.STAB,
	)
	assert_eq(
		DamageFormulas.get_skill_action_type(
			threaten,
			DamageFormulas.ActionType.MIXED,
			WeaponAttack.WeaponType.SPEAR,
		),
		DamageFormulas.ActionType.STAB,
	)
	var power_strike: SkillData = Assets.skill(1001001)
	assert_eq(
		DamageFormulas.get_skill_action_type(
			power_strike,
			DamageFormulas.ActionType.STAB,
			WeaponAttack.WeaponType.SPEAR,
		),
		DamageFormulas.ActionType.STAB,
	)


func _formula_row(stats: CharacterStats, weapon_type: int, action_type: int) -> Array:
	var formula: DamageFormulas.WeaponFormula = DamageFormulas.get_weapon_formula(
		stats,
		weapon_type as WeaponAttack.WeaponType,
		action_type as DamageFormulas.ActionType,
	)
	return [
		formula.primary,
		formula.secondary,
		formula.base_min,
		formula.base_max,
		formula.multiplier,
		formula.primary_divisor,
		formula.secondary_divisor,
		formula.attack_power_divisor,
	]


func _distinct_stats() -> CharacterStats:
	var stats := CharacterStats.new()
	stats.total_strength = 10
	stats.total_dexterity = 20
	stats.total_intelligence = 30
	stats.total_luck = 40
	return stats


func test_weapon_formula_table() -> void:
	var stats: CharacterStats = _distinct_stats()
	var table: Array = []
	for weapon_type: int in ALL_WEAPON_TYPES:
		for action_type: int in ALL_ACTION_TYPES:
			table.append([weapon_type, action_type, _formula_row(stats, weapon_type, action_type)])
	assert_snapshot("life/weapon_formula_table", table)


func test_claw_shot_uses_luck_and_two_point_five() -> void:
	var row: Array = _formula_row(
		_distinct_stats(),
		WeaponAttack.WeaponType.CLAW,
		DamageFormulas.ActionType.SHOOT,
	)
	assert_eq(row.slice(0, 2), [40, 30])
	assert_eq(row[4], 2.5)


func test_bow_shot_uses_dexterity_then_strength() -> void:
	var row: Array = _formula_row(
		_distinct_stats(),
		WeaponAttack.WeaponType.BOW,
		DamageFormulas.ActionType.SHOOT,
	)
	assert_eq(row.slice(0, 2), [20, 10])
	assert_eq(row[4], 2.5)


## A bow swung (or mixed) hits with multiplier 1 and the /300 /300 /150 divisors.
func test_bow_swing_is_weak() -> void:
	var row: Array = _formula_row(
		_distinct_stats(),
		WeaponAttack.WeaponType.BOW,
		DamageFormulas.ActionType.SWING,
	)
	assert_eq(row.slice(4), [1.0, 300.0, 300.0, 150.0])


func test_dagger_uses_luck_with_strength_and_dexterity() -> void:
	var row: Array = _formula_row(
		_distinct_stats(),
		WeaponAttack.WeaponType.DAGGER,
		DamageFormulas.ActionType.STAB,
	)
	assert_eq(row.slice(0, 2), [40, 30])
	assert_eq(row[4], 2.0)


func test_spear_and_polearm_multipliers() -> void:
	var stats: CharacterStats = _distinct_stats()
	assert_eq(
		_formula_row(stats, WeaponAttack.WeaponType.SPEAR, DamageFormulas.ActionType.SWING)[4],
		1.5,
	)
	assert_eq(
		_formula_row(stats, WeaponAttack.WeaponType.SPEAR, DamageFormulas.ActionType.STAB)[4],
		3.5,
	)
	assert_eq(
		_formula_row(stats, WeaponAttack.WeaponType.POLEARM, DamageFormulas.ActionType.SWING)[4],
		3.5,
	)
	assert_eq(
		_formula_row(stats, WeaponAttack.WeaponType.POLEARM, DamageFormulas.ActionType.STAB)[4],
		1.5,
	)


## Crouching: base 0.2-0.3, divisors 300 / 300 / 150 and a multiplier of 1 for any weapon.
func test_crouch_formula() -> void:
	for weapon_type: int in [
		WeaponAttack.WeaponType.TWO_HANDED_SWORD,
		WeaponAttack.WeaponType.CLAW,
		WeaponAttack.WeaponType.SPEAR,
	]:
		var row: Array = _formula_row(
			_distinct_stats(),
			weapon_type,
			DamageFormulas.ActionType.CROUCH,
		)
		assert_eq(
			row.slice(2),
			[0.2, 0.3, 1.0, 300.0, 300.0, 150.0],
			"weapon type %d" % weapon_type,
		)


## No weapon type at all (id 0): no stat terms, multiplier 0 (only the base roll).
func test_no_weapon_formula_has_zero_multiplier() -> void:
	var row: Array = _formula_row(
		_distinct_stats(),
		WeaponAttack.WeaponType.NONE,
		DamageFormulas.ActionType.SWING,
	)
	assert_eq(row, [0, 0, 0.8, 1.0, 0.0, 100.0, 100.0, 50.0])


func test_bare_hands_type_39_multiplier_one() -> void:
	var row: Array = _formula_row(
		_distinct_stats(),
		WeaponAttack.WeaponType.TYPE_39,
		DamageFormulas.ActionType.MIXED,
	)
	assert_eq(row, [10, 20, 0.8, 1.0, 1.0, 100.0, 100.0, 50.0])


func test_mob_defense_without_stats() -> void:
	assert_eq(DamageFormulas.get_mob_defense(30, null, false), 30)
	assert_eq(DamageFormulas.get_mob_defense(-5, null, true), 0)


## trunc((1 + IndiePDR / 100) × base) + IndiePDD, at least 0; magic reads the MDR / MDD lists.
func test_mob_defense_indie_lists() -> void:
	var mob_stats: TemporaryStats = TemporaryStats.for_mob()
	mob_stats.set_stat(TemporaryStats.MOB_INDIE_PDR, 50, 1, TemporaryStats.NO_END)
	mob_stats.set_stat(TemporaryStats.MOB_INDIE_PDD, -30, 2, TemporaryStats.NO_END)
	mob_stats.set_stat(TemporaryStats.MOB_INDIE_MDR, 25, 3, TemporaryStats.NO_END)
	assert_eq(DamageFormulas.get_mob_defense(100, mob_stats, false), 120)
	assert_eq(DamageFormulas.get_mob_defense(100, mob_stats, true), 125)
	assert_eq(DamageFormulas.get_mob_defense(10, mob_stats, false), 0)


func test_mob_avoid_adds_indie_eva() -> void:
	var mob: MobData = Assets.mob(10)
	assert_eq(DamageFormulas.get_mob_avoid(mob, null), 6)
	var mob_stats: TemporaryStats = TemporaryStats.for_mob()
	mob_stats.set_stat(TemporaryStats.MOB_INDIE_EVA, 10, 4001000, TemporaryStats.NO_END)
	assert_eq(DamageFormulas.get_mob_avoid(mob, mob_stats), 16)
	mob_stats.set_stat(TemporaryStats.MOB_INDIE_EVA, -100, 4001000, TemporaryStats.NO_END)
	assert_eq(DamageFormulas.get_mob_avoid(mob, mob_stats), 0)


func test_element_rate_real_data() -> void:
	var fire_arrow: SkillData = Assets.skill(2101003)
	var cold_beam: SkillData = Assets.skill(2201003)
	var holy_arrow: SkillData = Assets.skill(2301004)
	var energy_bolt: SkillData = Assets.skill(2001002)
	# Stump: F3 (weak to fire).
	assert_eq(DamageFormulas.get_element_rate(fire_arrow, Assets.mob(6)), 1.25)
	assert_eq(DamageFormulas.get_element_rate(cold_beam, Assets.mob(6)), 1.0)
	# Fire Boar: F2I3.
	assert_eq(DamageFormulas.get_element_rate(fire_arrow, Assets.mob(30)), 0.75)
	assert_eq(DamageFormulas.get_element_rate(cold_beam, Assets.mob(30)), 1.25)
	# Zombie Mushroom: H3.
	assert_eq(DamageFormulas.get_element_rate(holy_arrow, Assets.mob(21)), 1.25)
	# No element: always 1.
	assert_eq(DamageFormulas.get_element_rate(energy_bolt, Assets.mob(30)), 1.0)
	assert_eq(DamageFormulas.get_element_rate(null, Assets.mob(30)), 1.0)


func test_element_immune_and_letters_without_digit() -> void:
	var fire: SkillData = Helpers.make_skill(1, { "elemAttr": "f" }, { })
	assert_eq(DamageFormulas.get_element_rate(fire, Helpers.make_mob({ "elemAttr": "F1" })), 0.0)
	assert_eq(DamageFormulas.get_element_rate(fire, Helpers.make_mob({ "elemAttr": "F" })), 1.0)
	assert_eq(DamageFormulas.get_element_rate(fire, Helpers.make_mob({ "elemAttr": "FI2" })), 1.0)
	assert_eq(DamageFormulas.get_element_rate(fire, Helpers.make_mob({ "elemAttr": "F9" })), 1.0)


## Two elements average their 0-3 codes: 0.25 × (code1 + code2).
func test_two_elements_average_codes() -> void:
	var fire_ice: SkillData = Helpers.make_skill(1, { "elemAttr": "fi" }, { })
	assert_eq(
		DamageFormulas.get_element_rate(fire_ice, Helpers.make_mob({ "elemAttr": "F3I1" })),
		0.75,
	)
	assert_eq(
		DamageFormulas.get_element_rate(fire_ice, Helpers.make_mob({ "elemAttr": "F3I3" })),
		1.5,
	)
	assert_eq(DamageFormulas.get_element_rate(fire_ice, Helpers.make_mob({ })), 1.0)
	# Only the first two letters count.
	var three: SkillData = Helpers.make_skill(1, { "elemAttr": "fih" }, { })
	assert_eq(DamageFormulas.get_element_rate(three, Helpers.make_mob({ "elemAttr": "H1" })), 1.0)


## Elemental Crash (mob stat 85) makes immune / resist neutral for ice, fire and lightning only.
func test_elemental_crash_neutralizes_ifl_only() -> void:
	var crashed: TemporaryStats = TemporaryStats.for_mob()
	crashed.set_stat(DamageFormulas.ELEMENTAL_CRASH, 1, 1, TemporaryStats.NO_END)
	var immune_mob: MobData = Helpers.make_mob({ "elemAttr": "F1I2L1H1S2" })
	for letter: String in ["f", "i", "l"]:
		var skill: SkillData = Helpers.make_skill(1, { "elemAttr": letter }, { })
		assert_eq(DamageFormulas.get_element_rate(skill, immune_mob, crashed), 1.0, letter)
	var holy: SkillData = Helpers.make_skill(1, { "elemAttr": "h" }, { })
	assert_eq(DamageFormulas.get_element_rate(holy, immune_mob, crashed), 0.0)
	var poison: SkillData = Helpers.make_skill(1, { "elemAttr": "s" }, { })
	assert_eq(DamageFormulas.get_element_rate(poison, immune_mob, crashed), 0.75)
	# Weakness stays.
	var fire: SkillData = Helpers.make_skill(1, { "elemAttr": "f" }, { })
	var weak: MobData = Helpers.make_mob({ "elemAttr": "F3" })
	assert_eq(DamageFormulas.get_element_rate(fire, weak, crashed), 1.25)


func test_physical_immunity_sources() -> void:
	assert_false(DamageFormulas.is_physically_immune(Assets.mob(2), null))
	assert_true(DamageFormulas.is_physically_immune(Helpers.make_mob({ "PImmune": 1 }), null))
	var mob_stats: TemporaryStats = TemporaryStats.for_mob()
	mob_stats.set_stat(TemporaryStats.MOB_PIMMUNE, 1, 140, 5000)
	assert_true(DamageFormulas.is_physically_immune(Assets.mob(2), mob_stats))


## Stat window, one-handed sword: low = swing/stab smaller multiplier with mastery, high = larger
## without.
func test_shown_attack_range_sword() -> void:
	var stats := CharacterStats.new()
	stats.total_strength = 50
	stats.total_dexterity = 30
	stats.weapon_attack = 17
	stats.weapon_usable = true
	assert_eq(DamageFormulas.get_shown_attack_range(stats, 1302000), Vector2i(19, 37))


func test_shown_attack_range_bare_hands() -> void:
	var stats := CharacterStats.new()
	stats.total_strength = 50
	stats.total_dexterity = 30
	stats.weapon_attack = DamageFormulas.BARE_HANDS_ATTACK
	assert_eq(DamageFormulas.get_shown_attack_range(stats, 0), Vector2i(5, 9))
	assert_eq(
		DamageFormulas.get_shown_attack_range(stats, DamageFormulas.BARE_HANDS_WEAPON),
		Vector2i(5, 9),
	)


## A weapon the character can't use keeps its own formula but shows the bare hands' 5 attack.
func test_shown_attack_range_unusable_weapon_gets_bare_attack() -> void:
	var stats := CharacterStats.new()
	stats.total_strength = 50
	stats.total_dexterity = 30
	stats.weapon_attack = 0
	stats.weapon_usable = false
	var shown: Vector2i = DamageFormulas.get_shown_attack_range(stats, 1302000)
	# 5 × 2.2 truncates to 10 (2.2 is just below in floating point).
	assert_eq(shown, Vector2i(5, 10))


## Shooting weapons add the projectile's attack; melee weapons ignore it.
func test_shown_attack_range_projectile_attack() -> void:
	var stats := CharacterStats.new()
	stats.total_luck = 60
	stats.total_strength = 10
	stats.total_dexterity = 20
	stats.weapon_attack = 10
	stats.weapon_usable = true
	var without: Vector2i = DamageFormulas.get_shown_attack_range(stats, 1472000)
	var with_stars: Vector2i = DamageFormulas.get_shown_attack_range(stats, 1472000, 15)
	assert_gt(with_stars.y, without.y)
	stats.total_strength = 60
	var sword: Vector2i = DamageFormulas.get_shown_attack_range(stats, 1302000)
	assert_eq(DamageFormulas.get_shown_attack_range(stats, 1302000, 15), sword)


func test_shown_attack_range_table() -> void:
	var stats := CharacterStats.new()
	stats.total_strength = 80
	stats.total_dexterity = 45
	stats.total_intelligence = 20
	stats.total_luck = 35
	stats.weapon_attack = 40
	stats.attack_power = 12
	stats.weapon_mastery = 5
	stats.weapon_usable = true
	var table: Array = []
	for weapon_id: int in [
		0,
		1302000,
		1312000,
		1322000,
		1332000,
		1372000,
		1382000,
		1402000,
		1412000,
		1422000,
		1432000,
		1442000,
		1452000,
		1462000,
		1472000,
	]:
		table.append([weapon_id, DamageFormulas.get_shown_attack_range(stats, weapon_id, 7)])
	assert_snapshot("life/shown_attack_range_table", table)
