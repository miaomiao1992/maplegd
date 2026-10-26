## Passives (skills.md 15-18): which psd skills count, their summed keys, the mastery table, the
## boosted max HP / MP, Spear Mastery's defense-ignore chance and the stance chance.
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/life/life_helpers.gd")


## A psd skill counts when learned, its "req" skills met and the weapon in its list (none = any).
func test_is_active_rules() -> void:
	var stats: CharacterStats = Helpers.make_stats(30, 110, 4, 4, 4, 4)
	var sword_mastery: SkillData = Assets.skill(1100000)
	assert_false(Passives.is_active(stats, sword_mastery, WeaponAttack.WeaponType.ONE_HANDED_SWORD))
	stats.skills[1100000] = 1
	assert_true(Passives.is_active(stats, sword_mastery, WeaponAttack.WeaponType.ONE_HANDED_SWORD))
	assert_true(Passives.is_active(stats, sword_mastery, WeaponAttack.WeaponType.TWO_HANDED_SWORD))
	assert_false(Passives.is_active(stats, sword_mastery, WeaponAttack.WeaponType.ONE_HANDED_AXE))
	# Barehanded fails any weapon list.
	assert_false(Passives.is_active(stats, sword_mastery, WeaponAttack.WeaponType.NONE))
	var max_hp: SkillData = Assets.skill(1000001)
	stats.skills[1000001] = 5
	assert_false(Passives.is_active(stats, max_hp, WeaponAttack.WeaponType.NONE))
	stats.skills[1000000] = 3
	assert_true(Passives.is_active(stats, max_hp, WeaponAttack.WeaponType.NONE))
	# Not a passive (Power Strike), or null.
	stats.skills[1001001] = 1
	assert_false(Passives.is_active(stats, Assets.skill(1001001), WeaponAttack.WeaponType.NONE))
	assert_false(Passives.is_active(stats, null, WeaponAttack.WeaponType.NONE))


func test_totals_sum_active_passives() -> void:
	var stats: CharacterStats = Helpers.make_stats(30, 400, 4, 4, 4, 4)
	stats.skills[4000000] = 10
	stats.skills[4100001] = 5
	var totals: Dictionary[String, int] = Passives.get_totals(stats, WeaponAttack.WeaponType.CLAW)
	assert_eq(totals.keys(), Passives.TOTAL_KEYS)
	assert_snapshot("life/passive_totals_thief", totals)
	# Critical Throw (4100001) needs Claw Mastery Lv 3.
	assert_eq(totals["crtX"], 0)
	stats.skills[4100000] = 3
	assert_gt(Passives.get_totals(stats, WeaponAttack.WeaponType.CLAW)["crtX"], 0)


func test_mastery_rows() -> void:
	var stats: CharacterStats = Helpers.make_stats(30, 111, 4, 4, 4, 4)
	assert_eq(Passives.get_mastery_row(stats, WeaponAttack.WeaponType.TWO_HANDED_SWORD)[2], 1100000)
	assert_eq(Passives.get_mastery_row(stats, WeaponAttack.WeaponType.TWO_HANDED_AXE)[2], 1100001)
	assert_eq(Passives.get_mastery_row(stats, WeaponAttack.WeaponType.SPEAR), [])
	stats.job = 100
	assert_eq(Passives.get_mastery_row(stats, WeaponAttack.WeaponType.ONE_HANDED_SWORD), [])
	stats.job = 420
	assert_eq(Passives.get_mastery_row(stats, WeaponAttack.WeaponType.DAGGER)[2], 4200000)
	stats.job = 410
	assert_eq(Passives.get_mastery_row(stats, WeaponAttack.WeaponType.CLAW)[3], "attack_power")


## b + b × rate / 100 in integers (b = base + mhpX for HP); HP within 50-500000, MP only capped.
func test_boosted_max_bounds() -> void:
	var stats := CharacterStats.new()
	var totals: Dictionary = { "mhpR": 10, "mmpR": 15, "mhpX": 5 }
	assert_eq(Passives.get_boosted_max(stats, 100, "mhpR", totals), 115)
	assert_eq(Passives.get_boosted_max(stats, 99, "mmpR", totals), 113)
	assert_eq(Passives.get_boosted_max(stats, 10, "mhpR", { "mhpR": 0 }), 50)
	assert_eq(Passives.get_boosted_max(stats, 3, "mmpR", { "mmpR": 0 }), 3)
	assert_eq(Passives.get_boosted_max(stats, 600000, "mhpR", { "mhpR": 0 }), 500000)
	assert_eq(Passives.get_boosted_max(stats, 600000, "mmpR", { "mmpR": 0 }), 500000)


## With no totals given it sums the character's passives itself (unarmed); Max MP Increase (2000001)
## needs Improved MP Recovery Lv 3.
func test_boosted_max_computes_totals() -> void:
	var stats: CharacterStats = Helpers.make_stats(30, 200, 4, 4, 4, 4)
	stats.skills[2000001] = 1
	assert_eq(Passives.get_boosted_max(stats, 200, "mmpR"), 200)
	stats.skills[2000000] = 3
	assert_eq(Passives.get_boosted_max(stats, 200, "mmpR"), 220)


func test_defense_ignore_only_for_spearmen_with_spear() -> void:
	var stats: CharacterStats = Helpers.make_stats(30, 130, 4, 4, 4, 4)
	assert_eq(Passives.get_defense_ignore(stats, WeaponAttack.WeaponType.SPEAR), -1)
	stats.skills[Passives.SPEAR_MASTERY] = 10
	assert_eq(Passives.get_defense_ignore(stats, WeaponAttack.WeaponType.SPEAR), 10)
	assert_eq(Passives.get_defense_ignore(stats, WeaponAttack.WeaponType.POLEARM), -1)
	stats.job = 120
	assert_eq(Passives.get_defense_ignore(stats, WeaponAttack.WeaponType.SPEAR), -1)


func test_stance_chance() -> void:
	var stats: CharacterStats = Helpers.make_stats(30, 420, 4, 4, 4, 4)
	assert_eq(Passives.get_stance_chance(stats, Passives.DAGGER), 0)
	stats.skills[Passives.DAGGER_MASTERY] = 20
	assert_eq(Passives.get_stance_chance(stats, Passives.DAGGER), 20)
	assert_eq(Passives.get_stance_chance(stats, WeaponAttack.WeaponType.CLAW), 0)
	stats.job = 130
	stats.skills[Passives.IRON_WILL] = 1
	assert_eq(Passives.get_stance_chance(stats, WeaponAttack.WeaponType.SPEAR), 0, "Iron Will off")
	stats.temporary.set_stat(TemporaryStats.IRON_WILL, 1, Passives.IRON_WILL, 1000)
	assert_eq(Passives.get_stance_chance(stats, WeaponAttack.WeaponType.SPEAR), 5)
