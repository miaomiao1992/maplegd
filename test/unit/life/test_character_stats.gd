## CharacterStats: compute / compute_worn with real equipment (bare hands, unusable items, CW's
## usable-list fixpoint, per-item stats), passives, temporary stats (combat totals, speed, Slow,
## morphs, Dark Sight), dev-tool overrides, skill levels and the to_data / from_data / apply_data
## round trip.
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/life/life_helpers.gd")
const SWORD: int = 1302000
const STAFF: int = 1382000
const CLAW: int = 1472000
const BOW: int = 1452000
const SHIELD: int = 1092000
const CAP: int = 1002000


func _new_character() -> CharacterStats:
	return CharacterStats.new()


## A new character (STR 12, DEX 5, INT 4, LUK 4) with nothing worn fights bare-handed.
func test_new_character_bare_hands_totals() -> void:
	var stats: CharacterStats = _new_character()
	stats.compute_worn({ })
	assert_true(stats.weapon_usable)
	assert_eq(stats.weapon_attack, 5)
	assert_eq(stats.accuracy, 9)
	assert_eq(stats.avoidability, 6)
	assert_eq(stats.magic_attack, 2)
	assert_eq(stats.physical_defense, 3)
	assert_eq(stats.magic_defense, 1)
	assert_eq([stats.total_max_hp, stats.total_max_mp, stats.hp, stats.mp], [50, 5, 50, 5])
	assert_eq([stats.critical_rate, stats.critical_damage], [5, 20])
	assert_eq([stats.total_speed, stats.total_jump], [100, 100])
	assert_eq(stats.weapon_mastery, 0)


func test_sword_replaces_bare_hands_attack() -> void:
	var stats: CharacterStats = _new_character()
	Helpers.wear(stats, [SWORD])
	assert_true(stats.weapon_usable)
	assert_eq(stats.weapon_attack, 17)


## A worn item's own stats (its instance) win over its template's.
func test_item_instance_stats_override_template() -> void:
	var stats: CharacterStats = _new_character()
	var tabs: Dictionary = { ItemData.Tab.EQUIP: { -EquipSlots.WEAPON: [SWORD, 1, { "incWAT": 25, "incSTR": 3 }] } }
	stats.compute_worn(tabs)
	assert_eq(stats.weapon_attack, 25)
	assert_eq(stats.total_strength, 15)
	assert_eq(stats.equip_stats[SWORD], { "incWAT": 25, "incSTR": 3 })


## Positive slots (the bag) don't count.
func test_unworn_equipment_ignored() -> void:
	var stats: CharacterStats = _new_character()
	stats.compute_worn({ ItemData.Tab.EQUIP: { 1: [SWORD, 1] } })
	assert_eq(stats.weapon_attack, 5)


## Items whose requirements fail add nothing and are listed as unusable (the shield needs level 5).
func test_unusable_shield_adds_nothing() -> void:
	var stats: CharacterStats = _new_character()
	Helpers.wear(stats, [SHIELD, CAP])
	assert_eq(stats.unusable_ids, [SHIELD, CAP] as Array[int])
	assert_eq(stats.shield_defense, 0)
	assert_eq(stats.physical_defense, 3)
	stats.level = 5
	Helpers.wear(stats, [SHIELD, CAP])
	assert_eq(stats.unusable_ids, [] as Array[int])
	assert_eq(stats.shield_defense, 40)
	assert_eq(stats.physical_defense, 49)


## A weapon the character can't use still swings, but adds nothing and isn't bare hands (no +5).
func test_unusable_weapon_adds_no_attack() -> void:
	var stats: CharacterStats = _new_character()
	Helpers.wear(stats, [CLAW])
	assert_false(stats.weapon_usable)
	assert_eq(stats.weapon_attack, 0)
	assert_eq(stats.unusable_ids, [CLAW] as Array[int])


func test_usable_claw_for_thief() -> void:
	var stats: CharacterStats = Helpers.make_stats(10, 400, 4, 25, 4, 25)
	Helpers.wear(stats, [CLAW])
	assert_true(stats.weapon_usable)
	assert_eq(stats.weapon_attack, 10)


## The staff's magic attack and critical damage join the totals: INT / 2 + incMAD.
func test_staff_magic_attack() -> void:
	var stats: CharacterStats = Helpers.make_stats(10, 200, 4, 4, 30, 4)
	Helpers.wear(stats, [STAFF])
	assert_eq(stats.magic_attack, 39)
	assert_eq(stats.critical_damage, 21)
	assert_eq(stats.magic_defense, 7)


## CW's fixpoint: the first failing item is dropped and the rest re-checked without its bonuses.
func test_usable_fixpoint_drops_dependents() -> void:
	var stats: CharacterStats = _new_character()
	var giver: AvatarPartData = Helpers.make_part(1002901, { "incSTR": 10, "reqDEX": 20 })
	var taker: AvatarPartData = Helpers.make_part(1062901, { "reqSTR": 20 })
	var parts: Array[AvatarPartData] = [giver, taker]
	stats.compute(parts, null)
	assert_eq(stats.unusable_ids, [1002901, 1062901] as Array[int])
	assert_eq(stats.total_strength, 12)


## An item's requirement may be met by another item's bonus (never its own).
func test_requirement_met_by_other_item() -> void:
	var stats: CharacterStats = _new_character()
	var giver: AvatarPartData = Helpers.make_part(1002901, { "incSTR": 10 })
	var taker: AvatarPartData = Helpers.make_part(1062901, { "reqSTR": 20 })
	stats.compute([giver, taker] as Array[AvatarPartData], null)
	assert_eq(stats.unusable_ids, [] as Array[int])
	assert_eq(stats.total_strength, 22)
	var self_reliant: AvatarPartData = Helpers.make_part(1072901, { "incSTR": 10, "reqSTR": 20 })
	stats.compute([self_reliant] as Array[AvatarPartData], null)
	assert_eq(stats.unusable_ids, [1072901] as Array[int])


## Two items meeting each other's requirements both count.
func test_mutual_requirements_both_usable() -> void:
	var stats: CharacterStats = _new_character()
	var first: AvatarPartData = Helpers.make_part(1002901, { "incSTR": 10, "reqDEX": 10 })
	var second: AvatarPartData = Helpers.make_part(1062901, { "incDEX": 10, "reqSTR": 20 })
	stats.compute([first, second] as Array[AvatarPartData], null)
	assert_eq(stats.unusable_ids, [] as Array[int])
	assert_eq([stats.total_strength, stats.total_dexterity], [22, 15])


## Max HP Increase (1000001) needs Improved HP Recovery Lv 3: b + b × mhpR / 100.
func test_max_hp_passive_needs_its_requirement() -> void:
	var stats: CharacterStats = Helpers.make_stats(10, 100, 35, 4, 4, 4)
	stats.max_hp = 300
	stats.skills[1000001] = 1
	stats.compute_worn({ })
	assert_eq(stats.total_max_hp, 300)
	stats.skills[1000000] = 3
	stats.compute_worn({ })
	assert_eq(stats.total_max_hp, 330)
	assert_eq(stats.hp, 300, "HP keeps its value under the higher max")


## Precise Strikes (psd, no weapon list): accX and crtX.
func test_precise_strikes_adds_accuracy_and_crit() -> void:
	var stats: CharacterStats = Helpers.make_stats(10, 100, 35, 4, 4, 4)
	stats.compute_worn({ })
	var accuracy: int = stats.accuracy
	stats.skills[1000002] = 1
	stats.compute_worn({ })
	assert_eq(stats.accuracy, accuracy + 5)
	assert_eq(stats.critical_rate, 6)


## Sword Mastery Lv 10 with a sword: mastery 5 and x 10 accuracy; bare hands get neither.
func test_sword_mastery_with_sword_only() -> void:
	var stats: CharacterStats = Helpers.make_stats(30, 110, 60, 20, 4, 4)
	stats.skills[1100000] = 10
	stats.compute_worn({ })
	var bare_accuracy: int = stats.accuracy
	assert_eq(stats.weapon_mastery, 0)
	Helpers.wear(stats, [SWORD])
	assert_eq(stats.weapon_mastery, 5)
	assert_eq(stats.accuracy, bare_accuracy + 10)


## Bow Mastery: x goes to the critical rate, y to the speed.
func test_bow_mastery_rate_and_speed() -> void:
	var stats: CharacterStats = Helpers.make_stats(30, 310, 4, 60, 4, 4)
	stats.skills[3100000] = 1
	Helpers.wear(stats, [BOW])
	assert_eq(stats.weapon_mastery, 1)
	assert_eq(stats.critical_rate, 6)
	assert_eq(stats.total_speed, 101)


func test_skill_level_capped_at_max() -> void:
	var stats: CharacterStats = _new_character()
	stats.skills[1001001] = 99
	stats.skills[1000002] = 0
	stats.skills[1001002] = -3
	assert_eq(stats.get_skill_level(1001001), 20)
	assert_eq(stats.get_skill_level(1000002), 0)
	assert_eq(stats.get_skill_level(1001002), 0)
	assert_eq(stats.get_skill_level(1001003), 0)


## Indie buffs add after the base; unbuffed keeps the totals without them.
func test_temporary_indie_attack_and_unbuffed() -> void:
	var stats: CharacterStats = _new_character()
	stats.temporary.set_stat(TemporaryStats.INDIE_PAD, 10, 1101004, 1000)
	stats.temporary.set_stat(TemporaryStats.INDIE_PDD, -10, 1101004, 1000)
	stats.compute_worn({ })
	assert_eq(stats.attack_power, 10)
	assert_eq(stats.physical_defense, -7)
	assert_eq(stats.unbuffed["attack_power"], 0)
	assert_eq(stats.unbuffed["physical_defense"], 3)


## (base + regular n) × (1 + Σ percent / 100) + Σ flat: 25 + 20 at 40 % is 63.
func test_temporary_percent_order() -> void:
	var stats: CharacterStats = _new_character()
	stats.temporary.set_stat(TemporaryStats.PAD, 20, -2002000, 1000)
	stats.temporary.set_stat(TemporaryStats.INDIE_PADR, 40, 1, 1000)
	var tabs: Dictionary = { ItemData.Tab.EQUIP: { -EquipSlots.WEAPON: [SWORD, 1, { "incPAD": 25 }] } }
	stats.compute_worn(tabs)
	assert_eq(stats.attack_power, 63)


func test_speed_buffs_and_shown_clamp() -> void:
	var stats: CharacterStats = _new_character()
	stats.temporary.set_stat(TemporaryStats.SPEED, 20, 1002, 1000)
	stats.temporary.set_stat(TemporaryStats.INDIE_SPEED, 30, 4101001, 1000)
	stats.temporary.set_stat(TemporaryStats.JUMP, 5, -2022000, 1000)
	stats.compute_worn({ })
	assert_eq(stats.total_speed, 150)
	assert_eq(stats.get_shown_speed(), 140)
	assert_eq(stats.total_jump, 105)
	assert_eq(stats.unbuffed["total_speed"], 100)


## Slow: the speed becomes n; a negative n is added instead.
func test_slow_sets_or_lowers_speed() -> void:
	var stats: CharacterStats = _new_character()
	stats.temporary.set_stat(TemporaryStats.SPEED, 20, 1002, 1000)
	stats.temporary.set_stat(TemporaryStats.SLOW, 50, 126, 1000)
	stats.compute_worn({ })
	assert_eq(stats.total_speed, 50)
	stats.temporary.set_stat(TemporaryStats.SLOW, -30, 126, 1000)
	stats.compute_worn({ })
	assert_eq(stats.total_speed, 90)
	stats.temporary.set_stat(TemporaryStats.SLOW, 10, 126, 1000)
	stats.compute_worn({ })
	assert_eq(stats.get_shown_speed(), 30)


## A morph's speed (80-140) and jump (up to 120) replace the character's, buffs ignored.
func test_morph_replaces_speed_and_jump() -> void:
	var stats: CharacterStats = _new_character()
	stats.temporary.set_stat(TemporaryStats.SPEED, 30, 1002, 1000)
	stats.temporary.set_stat(TemporaryStats.JUMP, 15, -2022000, 1000)
	stats.temporary.set_stat(TemporaryStats.MORPH, 5, -2210000, 1000)
	stats.compute_worn({ })
	assert_eq([stats.total_speed, stats.total_jump], [80, 100])
	stats.temporary.set_stat(TemporaryStats.MORPH, 3, -2210000, 1000)
	stats.compute_worn({ })
	assert_eq([stats.total_speed, stats.total_jump], [110, 105])


## Dark Sight's speed penalty (the stat's extra) applies after the 30-140 clamp, only for Dark Sight
## itself.
func test_dark_sight_speed_penalty() -> void:
	var stats: CharacterStats = _new_character()
	stats.temporary.set_stat(TemporaryStats.DARK_SIGHT, 1, TemporaryStats.DARK_SIGHT_SKILL, TemporaryStats.NO_END, 20)
	stats.compute_worn({ })
	assert_eq(stats.speed_penalty, 20)
	assert_eq(stats.get_shown_speed(), 80)
	stats.temporary.set_stat(TemporaryStats.DARK_SIGHT, 1, 9999, TemporaryStats.NO_END, 20)
	stats.compute_worn({ })
	assert_eq(stats.speed_penalty, 0)


func test_shown_speed_clamps() -> void:
	var stats: CharacterStats = _new_character()
	stats.total_speed = 200
	assert_eq(stats.get_shown_speed(), 140)
	stats.total_speed = 10
	assert_eq(stats.get_shown_speed(), 30)
	stats.speed_penalty = 50
	assert_eq(stats.get_shown_speed(), 0)


## The dev tools' overrides win over the computed totals; HP / MP follow the overridden max.
func test_overrides_replace_totals() -> void:
	var stats: CharacterStats = _new_character()
	stats.overrides = { "weapon_attack": 999, "total_max_hp": 10, "critical_rate": 100 }
	stats.compute_worn({ })
	assert_eq(stats.weapon_attack, 999)
	assert_eq(stats.total_max_hp, 10)
	assert_eq(stats.hp, 10)
	assert_eq(stats.critical_rate, 100)
	assert_eq(stats.unbuffed["weapon_attack"], 5)


func test_hp_kept_below_new_max() -> void:
	var stats: CharacterStats = _new_character()
	stats.hp = 20
	stats.mp = 99
	stats.compute_worn({ })
	assert_eq([stats.hp, stats.mp], [20, 5])


func test_is_gm() -> void:
	var stats: CharacterStats = _new_character()
	for job: int in [800, 900, 910, 1900]:
		stats.job = job
		assert_true(stats.is_gm(), "job %d" % job)
	for job: int in [0, 100, 232, 1000]:
		stats.job = job
		assert_false(stats.is_gm(), "job %d" % job)


func test_to_data_snapshot() -> void:
	var stats: CharacterStats = Helpers.make_stats(21, 110, 60, 25, 4, 4)
	stats.character_name = "Tester"
	stats.skills[1001001] = 5
	stats.sp[110] = 3
	stats.profession_exp[92000000] = 40
	stats.experience = 123
	stats.meso = 4567
	stats.fame = 2
	stats.compute_worn({ })
	assert_snapshot("life/character_to_data", stats.to_data())


func test_from_data_round_trip() -> void:
	var stats: CharacterStats = Helpers.make_stats(21, 110, 60, 25, 4, 4)
	stats.skills[1001001] = 5
	stats.sp[110] = 3
	stats.hp = 77
	stats.mp = 12
	stats.hp_mp_ap = 2
	var data: Dictionary = stats.to_data()
	var copy: CharacterStats = CharacterStats.from_data(data)
	assert_eq(copy.to_data(), data)
	assert_eq(copy.get_skill_level(1001001), 5)


## to_data copies its dictionaries: later changes to either side don't leak.
func test_to_data_copies_dictionaries() -> void:
	var stats := CharacterStats.new()
	stats.skills[1000] = 1
	var data: Dictionary = stats.to_data()
	(data["skills"] as Dictionary)[1001] = 2
	stats.skills[1002] = 3
	assert_false(stats.skills.has(1001))
	assert_false((data["skills"] as Dictionary).has(1002))


## apply_data keeps what the data leaves out, and replaces dictionaries' contents.
func test_apply_data_partial() -> void:
	var stats := CharacterStats.new()
	stats.skills[1000] = 1
	stats.level = 9
	stats.hp = 30
	stats.apply_data({ "job": 100, "skills": { 1001001: 4 }, "mp": 3 })
	assert_eq(stats.level, 9)
	assert_eq(stats.job, 100)
	assert_eq(stats.skills, { 1001001: 4 })
	assert_eq([stats.hp, stats.mp], [30, 3])


func test_compute_worn_snapshot_table() -> void:
	var table: Array = []
	var builds: Array = [
		[Helpers.make_stats(1, 0, 12, 5, 4, 4), [] as Array[int]],
		[Helpers.make_stats(15, 100, 45, 20, 4, 4), [SWORD, SHIELD, CAP] as Array[int]],
		[Helpers.make_stats(30, 200, 4, 4, 90, 20), [STAFF, CAP] as Array[int]],
		[Helpers.make_stats(30, 300, 10, 90, 4, 4), [BOW, CAP] as Array[int]],
		[Helpers.make_stats(30, 400, 4, 30, 4, 90), [CLAW, CAP] as Array[int]],
		[Helpers.make_stats(30, 400, 4, 30, 4, 90), [1332000, SHIELD] as Array[int]],
	]
	for build: Array in builds:
		var stats: CharacterStats = build[0]
		Helpers.wear(stats, build[1])
		var row: Dictionary = { "unusable": stats.unusable_ids, "usable": stats.weapon_usable }
		for key: String in CharacterStats.OVERRIDABLE:
			row[key] = stats.get(key)
		row["shield_defense"] = stats.shield_defense
		row["weapon_mastery"] = stats.weapon_mastery
		table.append(row)
	assert_snapshot("life/compute_worn_table", table)


## A worn pet equip's scrolled speed is the character's too while its pet is out (Deco tab; the user, 2026-10-29: Red
## Ribbon +20).
func test_pet_equip_speed_counts() -> void:
	var stats: CharacterStats = _new_character()
	stats.pet_out = true
	var tabs: Dictionary = {
		ItemData.Tab.DECO: { -(EquipSlots.CASH_OFFSET + EquipSlots.PET_EQUIP): [1802000, 1, { "incSpeed": 20 }] }
	}
	stats.compute_worn(tabs)
	assert_eq(stats.total_speed, 120)
	stats.compute_worn({ })
	assert_eq(stats.total_speed, 100, "gone once taken off")


## Fame stays between -30,000 and 30,000 (the user, 2026-10-30).
func test_fame_is_capped() -> void:
	var stats := CharacterStats.new()
	stats.fame = 30000
	stats.fame += 1
	assert_eq(stats.fame, 30000)
	stats.fame = -40000
	assert_eq(stats.fame, -30000)


## A pet equip adds its stats only while the pet is out; put away, it adds nothing and shows red (unusable; the user,
## live 2026-11-02).
func test_a_pet_equip_counts_only_with_the_pet_out() -> void:
	var stats := CharacterStats.new()
	stats.strength = 4
	var tabs: Dictionary = {
		ItemData.Tab.EQUIP: { },
		ItemData.Tab.DECO: { -Pets.get_equip_position(): [1802000, 1, { "incSTR": 3 }] },
	}
	stats.compute_worn(tabs)
	assert_eq(stats.total_strength, 4, "pet in: nothing")
	assert_has(stats.unusable_ids, 1802000, "shown red")
	stats.pet_out = true
	stats.compute_worn(tabs)
	assert_eq(stats.total_strength, 7, "pet out: its STR")
	assert_does_not_have(stats.unusable_ids, 1802000)
