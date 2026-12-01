## TemporaryStats (buffs.md): indie lists vs regular stats, recasts, resets, expiry, reasons, combat
## totals, and what skills, mob debuffs and buff items set.
extends "res://test/fixtures/cw_test.gd"


func test_indie_and_regular_split() -> void:
	var stats := TemporaryStats.new()
	assert_true(stats.is_indie(TemporaryStats.INDIE_SPEED))
	assert_false(stats.is_indie(TemporaryStats.FIRST_REGULAR))
	var mob: TemporaryStats = TemporaryStats.for_mob()
	assert_true(mob.is_indie(TemporaryStats.MOB_INDIE_SLOW))
	assert_false(mob.is_indie(TemporaryStats.MOB_FIRST_REGULAR))
	assert_false(mob.is_indie(TemporaryStats.MOB_PIMMUNE))


## Indie lists sum their reasons; a recast with the same reason replaces its entry (rule 3).
func test_indie_entries_sum_and_recast_replaces() -> void:
	var stats := TemporaryStats.new()
	stats.set_stat(TemporaryStats.INDIE_PAD, 10, 1101004, 1000)
	stats.set_stat(TemporaryStats.INDIE_PAD, 5, -2022000, 2000)
	assert_eq(stats.get_indie_sum(TemporaryStats.INDIE_PAD), 15)
	stats.set_stat(TemporaryStats.INDIE_PAD, 12, 1101004, 3000)
	assert_eq(stats.get_indie_sum(TemporaryStats.INDIE_PAD), 17)
	assert_eq(stats.get_n(TemporaryStats.INDIE_PAD), 0, "indie stats have no n")


## Regular stats keep one [n, reason, end]: the last set wins (rule 4).
func test_regular_last_set_wins() -> void:
	var stats := TemporaryStats.new()
	stats.set_stat(TemporaryStats.SPEED, 10, 1002, 1000)
	stats.set_stat(TemporaryStats.SPEED, 20, -2022000, 500)
	assert_eq(stats.get_n(TemporaryStats.SPEED), 20)
	assert_eq(stats.get_reason(TemporaryStats.SPEED), -2022000)
	assert_eq(stats.get_n(TemporaryStats.JUMP), 0)
	assert_eq(stats.get_reason(TemporaryStats.JUMP), 0)


func test_extras_kept_only_when_not_zero() -> void:
	var stats := TemporaryStats.new()
	stats.set_stat(
		TemporaryStats.DARK_SIGHT,
		1,
		TemporaryStats.DARK_SIGHT_SKILL,
		TemporaryStats.NO_END,
		20,
	)
	assert_eq(stats.extras, { TemporaryStats.DARK_SIGHT: 20 })
	stats.set_stat(
		TemporaryStats.DARK_SIGHT,
		1,
		TemporaryStats.DARK_SIGHT_SKILL,
		TemporaryStats.NO_END,
	)
	assert_eq(stats.extras.size(), 0)


## A regular stat resets only for the reason it holds; an indie list loses that reason's entry.
func test_reset_stat_by_reason() -> void:
	var stats := TemporaryStats.new()
	stats.set_stat(TemporaryStats.SPEED, 10, 1002, 1000)
	assert_false(stats.reset_stat(TemporaryStats.SPEED, 4101001))
	assert_true(stats.has_stat(TemporaryStats.SPEED))
	assert_true(stats.reset_stat(TemporaryStats.SPEED, 1002))
	assert_false(stats.has_stat(TemporaryStats.SPEED))
	stats.set_stat(TemporaryStats.INDIE_PDD, 5, 1, 1000)
	stats.set_stat(TemporaryStats.INDIE_PDD, 7, 2, 1000)
	assert_true(stats.reset_stat(TemporaryStats.INDIE_PDD, 1))
	assert_eq(stats.get_indie_sum(TemporaryStats.INDIE_PDD), 7)
	assert_false(stats.reset_stat(TemporaryStats.INDIE_PDD, 1))
	assert_true(stats.reset_stat(TemporaryStats.INDIE_PDD, 2))
	assert_false(stats.has_stat(TemporaryStats.INDIE_PDD))


## Expired: now − end > −margin; toggles (NO_END) never expire. The client
## checks with no margin, so a stat ends the update after its end time
## (buffs.md 12); the server passes SERVER_EXPIRY_MARGIN_MS, so it ends at its
## end time (20116d6).
func test_get_expired_with_margin() -> void:
	var stats := TemporaryStats.new()
	stats.set_stat(TemporaryStats.INDIE_PAD, 10, 1101004, 1000)
	stats.set_stat(TemporaryStats.SPEED, 10, 1002, 2000)
	stats.set_stat(TemporaryStats.MAGIC_GUARD, 30, 2001000, TemporaryStats.NO_END)
	assert_eq(stats.get_expired(1000), [] as Array[Array])
	assert_eq(stats.get_expired(1001), [[TemporaryStats.INDIE_PAD, 1101004]] as Array[Array])
	assert_eq(stats.get_expired(1000, 1), [[TemporaryStats.INDIE_PAD, 1101004]] as Array[Array])
	assert_eq(
		stats.get_expired(1000, TemporaryStats.SERVER_EXPIRY_MARGIN_MS),
		[[TemporaryStats.INDIE_PAD, 1101004]] as Array[Array],
		"the server ends a stat at its end time",
	)
	assert_eq(stats.get_expired(999999).size(), 2)


## Each reason with its latest end; NO_END wins over any end.
func test_get_reasons() -> void:
	var stats := TemporaryStats.new()
	stats.set_stat(TemporaryStats.INDIE_PAD, 10, 1101004, 1000)
	stats.set_stat(TemporaryStats.INDIE_PDD, -10, 1101004, 1500)
	stats.set_stat(TemporaryStats.IRON_WILL, 1, 1301004, 800)
	stats.set_stat(TemporaryStats.INDIE_PDD, 20, 1301004, TemporaryStats.NO_END)
	var reasons: Dictionary[int, int] = stats.get_reasons()
	assert_eq(reasons[1101004], 1500)
	assert_eq(reasons[1301004], TemporaryStats.NO_END)
	assert_eq(
		stats.get_stats_of(1301004),
		[TemporaryStats.IRON_WILL, TemporaryStats.INDIE_PDD] as Array[int],
	)
	assert_eq(stats.get_stats_of(5), [] as Array[int])
	stats.clear()
	assert_eq(stats.get_reasons().size(), 0)


## (int)(b × Σ percent / 100.0 + b) + Σ flat with b = base + n: 45 at 40 % is 63, not 62.
func test_get_total_order() -> void:
	var stats := TemporaryStats.new()
	var pad: int = TemporaryStats.PAD
	var flat: int = TemporaryStats.INDIE_PAD
	var percent: int = TemporaryStats.INDIE_PADR
	assert_eq(stats.get_total(45, pad, flat, percent), 45)
	stats.set_stat(TemporaryStats.INDIE_PADR, 40, 1, 1000)
	assert_eq(stats.get_total(45, pad, flat, percent), 63)
	stats.set_stat(TemporaryStats.PAD, 5, 2, 1000)
	stats.set_stat(TemporaryStats.INDIE_PAD, 3, 3, 1000)
	assert_eq(stats.get_total(45, pad, flat, percent), 73)
	# Without a percent list.
	assert_eq(stats.get_total(45, pad, flat), 53)


func test_skill_values_from_levels() -> void:
	# Rage Lv 1: indiePad 10, indiePdd -10.
	var rage: Dictionary[int, int] = TemporaryStats.get_skill_values(Assets.skill(1101004), 1)
	assert_eq(rage, { TemporaryStats.INDIE_PAD: 10, TemporaryStats.INDIE_PDD: -10 })
	assert_eq(
		TemporaryStats.get_skill_values(Assets.skill(2301002), 7),
		{ TemporaryStats.INVINCIBLE: 7 },
	)
	assert_eq(
		TemporaryStats.get_skill_values(Assets.skill(3101003), 9),
		{ TemporaryStats.SOUL_ARROW: 1 },
	)
	assert_eq(TemporaryStats.get_skill_values(Assets.skill(1001001), 1).size(), 0)


## Mob debuffs: a leading "-" negates the level value (Disorder: −x attack, −y defense).
func test_mob_skill_values_negate() -> void:
	var disorder: Dictionary[int, int] = TemporaryStats.get_skill_values(
		Assets.skill(4001000),
		1,
		TemporaryStats.MOB_SKILL_STATS,
	)
	assert_eq(
		disorder,
		{
			TemporaryStats.MOB_DISORDER: 1,
			TemporaryStats.MOB_INDIE_PAD: -5,
			TemporaryStats.MOB_INDIE_PDD: -1,
		},
	)


func test_skill_values_table() -> void:
	var table: Dictionary = { }
	for skill_id: int in TemporaryStats.SKILL_STATS:
		var skill: SkillData = Assets.skill(skill_id)
		if skill == null:
			continue
		var rows: Array = []
		for level: int in [1, 10, skill.get_max_level()]:
			rows.append(TemporaryStats.get_skill_values(skill, level))
		table[skill_id] = rows
	assert_snapshot("life/skill_buff_values", table)


func test_is_buff_skill() -> void:
	assert_true(TemporaryStats.is_buff_skill(2301003))
	assert_true(TemporaryStats.is_buff_skill(1002))
	assert_false(TemporaryStats.is_buff_skill(1001001))


func test_item_values() -> void:
	assert_eq(TemporaryStats.get_item_values(Assets.item(2002000)), { TemporaryStats.PAD: 10 })
	assert_eq(TemporaryStats.get_item_values(Assets.item(2210000)), { TemporaryStats.MORPH: 5 })
	assert_eq(
		TemporaryStats.get_item_values(Assets.item(2002005)),
		{ TemporaryStats.BUFF_CRAFT_WEAPON: 10 },
	)
	assert_eq(TemporaryStats.get_item_values(Assets.item(2000000)).size(), 0)


func test_item_duration() -> void:
	assert_eq(TemporaryStats.get_item_duration(Assets.item(2002000)), 600000)
	assert_eq(TemporaryStats.get_item_duration(Assets.item(2002010)), 15 * 60 * 1000)
	assert_eq(TemporaryStats.get_item_duration(Assets.item(2000000)), 0)
