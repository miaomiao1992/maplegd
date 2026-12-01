## SkillData on the live CW skills (1st / 2nd job and professions; CW ids,
## e.g. Bless 2301003, Invincible 2301002): a table of every skill's levels,
## counts, process types, attack kind, Final Attack, Rush, in-air use, reuse
## delays, weapons and sub-skills, plus explicit rules for key skills.
extends "res://test/fixtures/cw_test.gd"

const THREE_SNAILS: int = 1000
const RUSH: int = 1101005
const HEAL: int = 2301001
const INVINCIBLE: int = 2301002
const BLESS: int = 2301003
const TELEPORT: int = 2101001
const DARK_SIGHT: int = 4001001
const LUCKY_SEVEN: int = 4001003
const DOUBLE_SHOT: int = 3001002
const IRON_ARROW: int = 3201004
## Weapon types (item id / 10000 % 100).
const WEAPON_TYPES: Array[int] = [30, 31, 32, 33, 37, 38, 40, 41, 42, 43, 44, 45, 46, 47]


## Every converted character skill id, sorted.
static func _skill_ids() -> Array[int]:
	var ids: Array[int] = []
	for file: String in DirAccess.get_files_at("res://assets_cw/skill"):
		if file.ends_with(".tres") and file.get_basename().is_valid_int():
			ids.append(int(file.get_basename()))
	ids.sort()
	return ids


func _skill(skill_id: int) -> SkillData:
	var skill: SkillData = Assets.skill(skill_id)
	assert_not_null(skill, "skill %d converted" % skill_id)
	return skill


func test_skill_table() -> void:
	var table: Array = []
	for skill_id: int in _skill_ids():
		var skill: SkillData = Assets.skill(skill_id)
		var top: int = skill.get_max_level()
		var weapons: Array[int] = []
		for weapon_type: int in WEAPON_TYPES:
			if skill.fits_weapon(weapon_type):
				weapons.append(weapon_type)
		table.append(
			[
				skill_id,
				skill.skill_name,
				top,
				skill.get_mob_count(1),
				skill.get_mob_count(top),
				skill.get_attack_count(top),
				skill.get_process_type(),
				skill.get_process_types(),
				skill.get_attack_kind(),
				skill.is_final_attack(),
				skill.is_rush(),
				skill.is_party_skill(),
				skill.can_use_in_air(),
				skill.get_reuse_delay(0),
				skill.get_reuse_delay(top),
				weapons,
				skill.get_sub_skill(),
			]
		)
	assert_gt(table.size(), 90)
	assert_snapshot("skill/skill_table", table)


func test_level_values_table() -> void:
	var keys: Array[String] = ["damage", "mpCon", "time", "x", "y", "range", "cooltime", "prop"]
	var values: Dictionary = { }
	for skill_id: int in _skill_ids():
		var skill: SkillData = Assets.skill(skill_id)
		var rows: Array = []
		for level: int in [1, skill.get_max_level()]:
			var row: Array[int] = []
			for key: String in keys:
				row.append(skill.get_value(level, key, -1))
			rows.append(row)
		values[skill_id] = rows
	assert_snapshot("skill/level_values", values)


func test_cw_cleric_ids() -> void:
	assert_eq(_skill(BLESS).skill_name, "Bless")
	assert_eq(_skill(INVINCIBLE).skill_name, "Invincible")
	assert_eq(_skill(HEAL).skill_name, "Heal")
	assert_eq(_skill(TELEPORT).skill_name, "Teleport")


func test_heal_and_party_buffs() -> void:
	var heal: SkillData = _skill(HEAL)
	assert_eq(heal.get_reuse_delay(heal.get_max_level()), 0, "Heal has no reuse delay")
	assert_true(heal.is_party_skill())
	var bless: SkillData = _skill(BLESS)
	assert_true(bless.is_party_skill())
	assert_eq(bless.get_attack_kind(), SkillData.AttackKind.NONE)
	assert_eq(bless.get_reuse_delay(1), SkillData.BUFF_REUSE_DELAY_MS)
	assert_false(_skill(INVINCIBLE).is_party_skill())


func test_three_snails_is_a_ground_magic_attack() -> void:
	var snails: SkillData = _skill(THREE_SNAILS)
	assert_eq(snails.get_attack_kind(), SkillData.AttackKind.MAGIC)
	assert_false(snails.can_use_in_air())
	assert_eq(snails.get_process_types(), [] as Array[int])


func test_rush() -> void:
	var rush: SkillData = _skill(RUSH)
	assert_true(rush.is_rush())
	assert_eq(rush.get_attack_kind(), SkillData.AttackKind.MELEE)
	assert_eq(rush.get_reuse_delay(1), SkillData.RUSH_REUSE_MS)


func test_dark_sight_long_reuse() -> void:
	var dark_sight: SkillData = _skill(DARK_SIGHT)
	assert_eq(dark_sight.get_reuse_delay(1), SkillData.LONG_REUSE_DELAY_MS)


func test_attack_kinds() -> void:
	assert_eq(_skill(LUCKY_SEVEN).get_attack_kind(), SkillData.AttackKind.SHOOT)
	assert_eq(_skill(DOUBLE_SHOT).get_attack_kind(), SkillData.AttackKind.SHOOT)
	assert_eq(_skill(IRON_ARROW).get_attack_kind(), SkillData.AttackKind.SHOOT)
	assert_eq(_skill(2001003).get_attack_kind(), SkillData.AttackKind.MAGIC, "Magic Claw")
	assert_eq(_skill(1001002).get_attack_kind(), SkillData.AttackKind.MELEE, "Slash Blast")
	assert_eq(_skill(4201003).get_attack_kind(), SkillData.AttackKind.MELEE, "Savage Blow: box")
	assert_eq(_skill(2101000).get_attack_kind(), SkillData.AttackKind.NONE, "Meditation")


func test_lucky_seven_counts_and_weapon() -> void:
	var lucky: SkillData = _skill(LUCKY_SEVEN)
	# One damage line per star; its two stars are separate bullets.
	assert_eq(lucky.get_attack_count(1), 1)
	assert_eq(lucky.get_mob_count(1), 1)
	assert_true(lucky.can_use_in_air())
	assert_true(lucky.fits_weapon(47), "claws")
	assert_false(lucky.fits_weapon(30))


func test_final_attacks() -> void:
	var finals: Array[int] = []
	for skill_id: int in _skill_ids():
		if Assets.skill(skill_id).is_final_attack():
			finals.append(skill_id)
	assert_gt(finals.size(), 0)
	assert_snapshot("skill/final_attacks", finals)


func test_get_value_rules() -> void:
	var skill := SkillData.new()
	assert_eq(skill.get_value(1, "damage", 7), 7, "no levels: the default")
	skill.levels = [{ "damage": 100, "cooltime": 5 }, { "damage": 0, "mpCon": 3 }]
	skill.common = { "damage": 40 }
	assert_eq(skill.get_max_level(), 2)
	assert_eq(skill.get_value(1, "damage"), 100)
	assert_eq(skill.get_value(2, "damage"), 40, "0 takes the common value")
	assert_eq(skill.get_value(9, "damage"), 100, "out of range reads level 1")
	assert_eq(skill.get_value(1, "cooltimeMS"), 5000, "from cooltime")
	assert_eq(skill.get_value(2, "x", -1), -1)
	assert_eq(skill.get_value(1, "mpCon", -1), -1, "missing on that level")


func test_counts_are_clamped() -> void:
	var skill := SkillData.new()
	skill.levels = [{ "mobCount": 40, "attackCount": 0 }, { }]
	assert_eq(skill.get_mob_count(1), SkillData.MAX_MOB_COUNT)
	assert_eq(skill.get_mob_count(2), 1)
	assert_eq(skill.get_attack_count(1), 1)


func test_reuse_delay_from_cooltime() -> void:
	var skill := SkillData.new()
	skill.id = 9999999
	skill.levels = [{ "cooltimeMS": 2000 }, { "cooltimeMS": 350 }, { }]
	assert_eq(skill.get_reuse_delay(1), 1700)
	assert_eq(skill.get_reuse_delay(2), SkillData.MIN_COOLTIME_REUSE_MS)
	assert_eq(skill.get_reuse_delay(3), SkillData.DEFAULT_REUSE_DELAY_MS)
	assert_eq(
		skill.get_reuse_delay(0),
		SkillData.DEFAULT_REUSE_DELAY_MS,
		"level 0 skips the cooltime",
	)
	skill.properties = { "processtype": 27 }
	assert_eq(skill.get_reuse_delay(3), SkillData.SHORT_REUSE_DELAY_MS)


func test_process_types_and_air_use() -> void:
	var skill := SkillData.new()
	skill.properties = { "processtype": 1, "additional_process": { "0": 110, "1": 22 } }
	assert_eq(skill.get_process_type(), 1)
	assert_eq(skill.get_process_types(), [1, 110, 22] as Array[int])
	assert_true(skill.is_final_attack())
	assert_true(skill.can_use_in_air())
	assert_eq(skill.get_attack_kind(), SkillData.AttackKind.MELEE, "box melee")
	skill.properties = { "additional_process": { "0": 1 } }
	assert_eq(skill.get_attack_kind(), SkillData.AttackKind.NONE, "a listed 1 is no box")


func test_weapon_lists_and_sub_skills() -> void:
	var skill := SkillData.new()
	assert_true(skill.fits_weapon(30), "no list: any weapon")
	skill.properties = { "weapon": 30, "weapon3": 31 }
	assert_true(skill.fits_weapon(31))
	assert_false(skill.fits_weapon(32))
	assert_eq(skill.get_sub_skill(), [0, 0] as Array[int])
	skill.properties = { "extraSkillInfo": { "0": { "skill": "3101005", "delay": 300 } } }
	assert_eq(skill.get_sub_skill(), [3101005, 300] as Array[int])
