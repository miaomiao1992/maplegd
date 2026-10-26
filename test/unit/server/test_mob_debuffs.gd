## MobDebuffs (server/mob_debuffs.gd; skills.md 50, buffs.md 17-27): the mob stats a skill sets and
## their values, element resistance blocking the debuff, Slow not landing twice, bosses ignoring
## stuns and slows, and (with the optional generator, d0e0758) the prop rolls and DoTs.
extends "res://test/fixtures/cw_test.gd"

const SNAIL: int = 2
const LIGATOR: int = 29
const MUSHMOM: int = 700000
const THREATEN: int = 1201004
const SLOW_FP: int = 2101002
const SLOW_IL: int = 2201002
const COLD_BEAM: int = 2201003
const NOW_MS: int = 5000


func make_mob(template_id: int) -> ServerMob:
	return ServerMob.new(1, Assets.mob(template_id))


func test_table_shape() -> void:
	assert_eq(MobDebuffs.DEBUFFS.size(), 9)
	assert_eq(MobDebuffs.DOT_SKILLS, [2101003, 2101005])
	assert_eq(MobDebuffs.SLOW_SKILLS, [2101002, 2201002])
	assert_eq(MobDebuffs.STEAL, 4201002)
	assert_eq(MobDebuffs.STEAL_BUFF_MS, 60000)
	assert_snapshot("server/mob_debuffs_table", MobDebuffs.DEBUFFS)


func test_threaten_cuts_speed_and_defense() -> void:
	var skill: SkillData = Assets.skill(THREATEN)
	var mob: ServerMob = make_mob(SNAIL)
	var result: Array = MobDebuffs.apply(mob, THREATEN, 1, ClientSession.new(), NOW_MS)
	var duration: int = skill.get_value(1, "time") * 1000
	assert_eq(result[0], { }, "no regular stats")
	assert_eq(
		result[1],
		{
			TemporaryStats.MOB_INDIE_SLOW: { THREATEN: [skill.get_value(1, "speed"), 0, duration] },
			TemporaryStats.MOB_INDIE_PDD: { THREATEN: [skill.get_value(1, "x"), 0, duration] },
		},
	)
	assert_eq(result[2], { })
	assert_eq(result[3], [])
	assert_true(mob.temporary.has_stat(TemporaryStats.MOB_INDIE_SLOW))
	assert_eq(
		mob.temporary.indie[TemporaryStats.MOB_INDIE_PDD][THREATEN][1],
		NOW_MS + duration,
		"ends then",
	)


## "-x": Slow lowers the mob's avoidability by the level's x.
func test_slow_negates_its_evasion_value() -> void:
	var skill: SkillData = Assets.skill(SLOW_FP)
	var result: Array = MobDebuffs.apply(make_mob(SNAIL), SLOW_FP, 3, ClientSession.new(), NOW_MS)
	var indie: Dictionary = result[1]
	assert_eq(indie[TemporaryStats.MOB_INDIE_EVA][SLOW_FP][0], -skill.get_value(3, "x"))
	assert_eq(indie[TemporaryStats.MOB_INDIE_SLOW][SLOW_FP][0], skill.get_value(3, "speed"))


## CW's skill text: one Slow doesn't land on a mob either Slow holds.
func test_slow_does_not_land_twice() -> void:
	var mob: ServerMob = make_mob(SNAIL)
	MobDebuffs.apply(mob, SLOW_FP, 1, ClientSession.new(), NOW_MS)
	var again: Array = MobDebuffs.apply(mob, SLOW_IL, 1, ClientSession.new(), NOW_MS)
	assert_eq(again, [{ }, { }, { }, []])
	var other: Array = MobDebuffs.apply(mob, COLD_BEAM, 1, ClientSession.new(), NOW_MS)
	assert_true(
		(other[1] as Dictionary).has(TemporaryStats.MOB_INDIE_SLOW),
		"Cold Beam still slows",
	)


## P4-07: a mob resisting the skill's element takes none of the debuff.
func test_resisted_element_blocks_the_debuff() -> void:
	var on_ligator: Array = MobDebuffs.apply(
		make_mob(LIGATOR),
		COLD_BEAM,
		1,
		ClientSession.new(),
		NOW_MS,
	)
	assert_eq(on_ligator, [{ }, { }, { }, []])
	var on_snail: Array = MobDebuffs.apply(
		make_mob(SNAIL),
		COLD_BEAM,
		1,
		ClientSession.new(),
		NOW_MS,
	)
	assert_eq((on_snail[1] as Dictionary).keys(), [TemporaryStats.MOB_INDIE_SLOW])


## Assumed (M): bosses take only the stat cuts.
func test_bosses_ignore_slows() -> void:
	var boss: ServerMob = make_mob(MUSHMOM)
	assert_eq(
		MobDebuffs.apply(boss, COLD_BEAM, 1, ClientSession.new(), NOW_MS),
		[{ }, { }, { }, []],
	)
	var threatened: Array = MobDebuffs.apply(boss, THREATEN, 1, ClientSession.new(), NOW_MS)
	assert_eq((threatened[1] as Dictionary).keys(), [TemporaryStats.MOB_INDIE_PDD])


func test_skills_without_a_debuff_do_nothing() -> void:
	assert_eq(
		MobDebuffs.apply(make_mob(SNAIL), 1000000, 1, ClientSession.new(), NOW_MS),
		[{ }, { }, { }, []],
	)


## The prop rolls draw from the generator passed in: the same seed lands the
## same way, and over seeds both outcomes happen (Arrow Bomb's stun).
func test_prop_rolls_follow_the_given_generator() -> void:
	var arrow_bomb: int = 3101005
	var landed: Array[bool] = []
	for seed_value: int in 24:
		var mob: ServerMob = make_mob(SNAIL)
		var random := RandomNumberGenerator.new()
		random.seed = seed_value
		MobDebuffs.apply(mob, arrow_bomb, 1, ClientSession.new(), NOW_MS, random)
		landed.append(mob.temporary.has_stat(TemporaryStats.MOB_STUN))
	assert_has(landed, true)
	assert_has(landed, false)
	assert_snapshot("server/mob_debuffs_arrow_bomb_seeds", landed)


## Fire Arrow's DoT: with a seeded generator the roll and the damage are
## repeatable.
func test_dot_is_repeatable_with_a_seeded_generator() -> void:
	var harness = ServerHarness.new()
	var stats: CharacterStats = ServerHarness.make_stats("Mage", 30, 210)
	stats.intelligence = 150
	stats.luck = 20
	var mage: ClientSession = harness.join("Mage", ServerHarness.HENESYS, stats)
	var results: Array = []
	for run: int in 2:
		var random := RandomNumberGenerator.new()
		random.seed = 9
		var picked: Array = []
		for hit: int in 6:
			var result: Array = MobDebuffs.apply(make_mob(SNAIL), 2101003, 10, mage, NOW_MS, random)
			for dot: Dictionary in result[3]:
				# Character ids come from a shared counter, so they depend on test order.
				assert_eq(dot["caster_id"], mage.character.id)
				dot.erase("caster_id")
			picked.append(result[3])
		results.append(picked)
	assert_eq(results[1], results[0])
	assert_snapshot("server/mob_debuffs_fire_arrow_seed_9", results[0])
