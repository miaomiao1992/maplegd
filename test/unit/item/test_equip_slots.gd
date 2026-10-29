## EquipSlots: families, slots, avatar categories, two-handed weapons,
## positions, displaced items (shield / two-hander, overall / bottom), the
## worn-stat bonus and make_stats (plain, seeded drop variance, best).
extends "res://test/fixtures/cw_test.gd"

const SWORD: int = 1302000
const TWO_HANDED_SWORD: int = 1402000
const BOW: int = 1452000
const CLAW: int = 1472000
const ROBE: int = 1050000
const BOXERS: int = 1060000
const T_SHIRT: int = 1040002
const SHIELD: int = 1092000
const SKULLCAP: int = 1002000


func test_slot_and_category_table() -> void:
	var table: Array = []
	for item_id: int in [
		SKULLCAP,
		1012000,
		1022000,
		1032000,
		T_SHIRT,
		ROBE,
		BOXERS,
		1072000,
		1082000,
		SHIELD,
		1102000,
		1112000,
		1122000,
		1802000,
		SWORD,
		1312000,
		1372000,
		1382000,
		TWO_HANDED_SWORD,
		1432000,
		1442000,
		BOW,
		1462000,
		CLAW,
		1702000,
		1712000,
		2000000,
	]:
		table.append(
			[
				item_id,
				EquipSlots.get_family(item_id),
				EquipSlots.get_slot(item_id),
				EquipSlots.get_category(item_id),
				EquipSlots.is_weapon(item_id),
				EquipSlots.is_two_handed(item_id),
				EquipSlots.get_position(item_id),
				EquipSlots.get_position(item_id, true),
			]
		)
	assert_snapshot("item/equip_slot_table", table)


func test_key_slots() -> void:
	assert_eq(EquipSlots.get_slot(SWORD), EquipSlots.WEAPON)
	assert_eq(EquipSlots.get_slot(ROBE), EquipSlots.TOP, "an overall takes the top slot")
	assert_eq(EquipSlots.get_slot(BOXERS), EquipSlots.BOTTOM)
	assert_eq(EquipSlots.get_slot(1122000), EquipSlots.PENDANT)
	assert_eq(EquipSlots.get_slot(2000000), 0, "not an equip")
	assert_eq(EquipSlots.get_category(2000000), "")
	assert_eq(EquipSlots.get_category(ROBE), "Longcoat")
	assert_eq(EquipSlots.get_position(SWORD), -11)
	assert_eq(EquipSlots.get_position(SKULLCAP, true), -101)


func test_two_handed_weapons_are_types_40_to_59() -> void:
	assert_false(EquipSlots.is_two_handed(SWORD))
	assert_true(EquipSlots.is_two_handed(TWO_HANDED_SWORD))
	assert_true(EquipSlots.is_two_handed(BOW))
	assert_true(EquipSlots.is_two_handed(CLAW))
	assert_false(EquipSlots.is_two_handed(1602000), "family 160 is type 60")
	assert_false(EquipSlots.is_two_handed(1040000), "not a weapon")


func test_overall_and_bottom() -> void:
	assert_true(EquipSlots.is_overall(ROBE))
	assert_false(EquipSlots.is_overall(T_SHIRT))
	assert_true(EquipSlots.is_bottom(BOXERS))


func test_two_hander_pushes_out_the_shield() -> void:
	var slots: Dictionary = { -EquipSlots.SHIELD: [SHIELD, 1], -EquipSlots.WEAPON: [SWORD, 1] }
	assert_eq(EquipSlots.get_displaced(slots, TWO_HANDED_SWORD), [-EquipSlots.SHIELD] as Array[int])
	assert_eq(EquipSlots.get_displaced(slots, 1312000), [] as Array[int], "one-handed keeps it")


func test_shield_pushes_out_a_two_hander() -> void:
	var slots: Dictionary = { -EquipSlots.WEAPON: [BOW, 1] }
	assert_eq(EquipSlots.get_displaced(slots, SHIELD), [-EquipSlots.WEAPON] as Array[int])
	slots = { -EquipSlots.WEAPON: [SWORD, 1] }
	assert_eq(EquipSlots.get_displaced(slots, SHIELD), [] as Array[int])


func test_overall_and_bottom_push_each_other_out() -> void:
	var slots: Dictionary = { -EquipSlots.BOTTOM: [BOXERS, 1], -EquipSlots.TOP: [T_SHIRT, 1] }
	assert_eq(EquipSlots.get_displaced(slots, ROBE), [-EquipSlots.BOTTOM] as Array[int])
	slots = { -EquipSlots.TOP: [ROBE, 1] }
	assert_eq(EquipSlots.get_displaced(slots, BOXERS), [-EquipSlots.TOP] as Array[int])
	slots = { -EquipSlots.TOP: [T_SHIRT, 1] }
	assert_eq(EquipSlots.get_displaced(slots, BOXERS), [] as Array[int])


func test_bonus_sums_worn_stats_both_tabs() -> void:
	var tabs: Dictionary = {
		ItemData.Tab.EQUIP: {
			-11: [SWORD, 1, { "incPAD": 17, "incSTR": 2 }],
			-5: [T_SHIRT, 1, { "incPDD": 6 }],
			-1: [SKULLCAP, 1],
			3: [SHIELD, 1, { "incPDD": 40 }],
		},
		ItemData.Tab.DECO: { -101: [1007002, 1, { "incSTR": 1 }] },
	}
	var bonus: Dictionary = EquipSlots.get_bonus(tabs, [])
	assert_eq(bonus["incPAD"], 17)
	assert_eq(bonus["incSTR"], 3)
	assert_eq(bonus["incPDD"], 6, "inventory (non-negative positions) skipped")
	assert_eq(bonus.size(), EquipSlots.STAT_KEYS.size(), "every key present")
	var without_weapon: Dictionary = EquipSlots.get_bonus(tabs, [-11])
	assert_eq(without_weapon["incPAD"], 0)


func test_make_stats_copies_nonzero_stats_and_slots() -> void:
	var stats: Dictionary = EquipSlots.make_stats(Assets.item(ROBE).info)
	assert_eq(stats, { "incMHP": 30, "incPDD": 29, "incMDD": 38, "tuc": 10, "upgrades": 0 })


func test_make_stats_best_tops_each_stat() -> void:
	var stats: Dictionary = EquipSlots.make_stats(Assets.item(ROBE).info, null, true)
	# floor(stat / 10) + 1, at most 5.
	assert_eq(stats["incPDD"], 29 + 3)
	assert_eq(stats["incMDD"], 38 + 4)
	assert_eq(stats["incMHP"], 30 + 4)
	var wide: Dictionary = EquipSlots.make_stats({ "incPAD": 92, "incPDD": 200, "incSTR": 3 }, null, true)
	assert_eq(wide["incPAD"], 92 + 5, "attack capped at 5")
	assert_eq(wide["incPDD"], 200 + 5, "defense capped at 5 too")
	assert_eq(wide["incSTR"], 3 + 1)


func test_make_stats_seeded_variance_stays_in_reach() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 99
	var rolls: Array = []
	for index: int in 20:
		var stats: Dictionary = EquipSlots.make_stats(Assets.item(TWO_HANDED_SWORD).info, random)
		assert_between(int(stats["incWAT"]), 26, 34)
		rolls.append(stats)
	assert_snapshot("item/make_stats_variance", rolls)


func test_make_stats_never_goes_below_one() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	for index: int in 30:
		var stats: Dictionary = EquipSlots.make_stats({ "incSTR": 1 }, random)
		assert_true(int(stats.get("incSTR", 0)) >= 1, "a +1 stat never rolls away")


## MeowDB's estimator (the user, 2026-10-29): ±(floor(stat / 10) + 1) up to ±5, never below 1, the crit rate fixed:
## Work Gloves keep +1 crit and roll 5-7 W.DEF; 10 HP rolls 8-12; 190 W.DEF at most ±5.
func test_rolled_stats_keep_at_least_one() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var info: Dictionary = { "incCRT": 1, "incPDD": 6 }
	var crits: Dictionary[int, bool] = { }
	var defenses: Dictionary[int, bool] = { }
	for roll: int in 300:
		var stats: Dictionary = EquipSlots.make_stats(info, random)
		crits[int(stats.get("incCRT", 0))] = true
		defenses[int(stats.get("incPDD", 0))] = true
	assert_eq(crits.keys(), [1], "the crit never varies")
	var seen: Array = defenses.keys()
	seen.sort()
	assert_eq(seen, [5, 6, 7])


func test_variance_reach_follows_the_stat() -> void:
	assert_eq(EquipSlots.make_stats({ "incMHP": 10 }, null, true)["incMHP"], 12, "10: ±2")
	assert_eq(EquipSlots.make_stats({ "incPDD": 9 }, null, true)["incPDD"], 10, "9: ±1")
	assert_eq(EquipSlots.make_stats({ "incPDD": 190 }, null, true)["incPDD"], 195, "capped at ±5")
	assert_eq(EquipSlots.make_stats({ "incCRT": 1 }, null, true)["incCRT"], 1, "crit fixed")
