## A character's passive skills (decomp/spec/skills.md 15-18). Two paths feed the stat totals:
## - every learned "psd" skill whose "req" skills are met and whose weapon list takes the equipped weapon (an empty
##   list always does; barehanded fails any list) adds its level's [constant TOTAL_KEYS] amounts;
## - the job and the weapon type pick at most one mastery skill ([constant MASTERIES]); learned, it gives the weapon
##   mastery (the damage formula's M and the afterimage set) and its plain "x" / "y" go to the stats it names. No
##   psd, req or weapon-list check there: the table is the gate.
class_name Passives
extends RefCounted

## The psd keys the client sums (resistances come with elements).
const TOTAL_KEYS: Array[String] = [
	"padX",
	"madX",
	"pddX",
	"mddX",
	"accX",
	"evaX",
	"crtX",
	"crdX",
	"mhpR",
	"mmpR",
	"mhpX",
]
## Mastery skills by job and weapon type: [jobs, weapon types, skill id, the stat "x" adds to, the stat "y" adds to]
## ([CharacterStats] property names; "" for none).
const MASTERIES: Array[Array] = [
	[[110, 111, 112], [30, 40], 1100000, "accuracy", ""],
	[[110, 111, 112], [31, 41], 1100001, "", ""],
	[[120, 121, 122], [30, 40], 1200000, "accuracy", ""],
	[[120, 121, 122], [32, 42], 1200001, "critical_damage", ""],
	[[130, 131, 132], [43], 1300000, "", ""],
	[[130, 131, 132], [44], 1300001, "total_speed", ""],
	[[310, 311, 312], [45], 3100000, "critical_rate", "total_speed"],
	[[320, 321, 322], [46], 3200000, "critical_damage", ""],
	[[410, 411, 412], [47], 4100000, "attack_power", ""],
	[[420, 421, 422], [33], 4200000, "critical_rate", ""],
]
## Spear Mastery: its "prop" % of attacks ignore the mob's weapon defense, for spearmen with a spear (combat.md
## "Mob defense").
const SPEAR_MASTERY: int = 1300000
## Stance (no knockback, combat.md 48): Dagger Mastery's "prop" for jobs 420-422 with a dagger; Iron Will's "prop"
## while its stat is on, for jobs 130-132.
const DAGGER_MASTERY: int = 4200000
const IRON_WILL: int = 1301004
const SPEARMAN_JOBS: Array[int] = [130, 131, 132]
const BANDIT_JOBS: Array[int] = [420, 421, 422]
const DAGGER: int = 33
## Max HP's bounds after the passives (CharStat).
const MIN_MAX_HP: int = 50
const MAX_MAX_HP: int = 500000


## Whether [param skill] counts for [param stats] with a weapon of [param weapon_type]: learned, passive ("psd"),
## its "req" skills at their levels and the weapon in its list (none = any).
static func is_active(stats: CharacterStats, skill: SkillData, weapon_type: int) -> bool:
	if skill == null or int(skill.properties.get("psd", 0)) != 1 or stats.get_skill_level(skill.id) <= 0:
		return false
	for required: int in skill.requirements:
		if stats.get_skill_level(required) < int(skill.requirements[required]):
			return false
	return skill.fits_weapon(weapon_type)


## The active passives' [constant TOTAL_KEYS] amounts summed by key.
static func get_totals(stats: CharacterStats, weapon_type: int) -> Dictionary[String, int]:
	var totals: Dictionary[String, int] = { }
	for key: String in TOTAL_KEYS:
		totals[key] = 0
	for skill_id: int in stats.skills:
		var skill: SkillData = Assets.skill(skill_id)
		if not is_active(stats, skill, weapon_type):
			continue
		var level: int = stats.get_skill_level(skill_id)
		for key: String in TOTAL_KEYS:
			totals[key] += skill.get_value(level, key)
	return totals


## The [constant MASTERIES] row for [param stats]'s job and [param weapon_type], empty for none.
static func get_mastery_row(stats: CharacterStats, weapon_type: int) -> Array:
	for row: Array in MASTERIES:
		if stats.job in row[0] and weapon_type in row[1]:
			return row
	return []


## The max HP (or MP, [param rate_key] "mmpR") a base of [param base] gives with the passives' percent (and, for HP,
## their flat "mhpX"): b + b × rate / 100 in integers (b = base + flat), HP kept within 50-500000. The server uses it
## for its caps (no equipment there yet).
static func get_boosted_max(stats: CharacterStats, base: int, rate_key: String, totals: Dictionary = { }) -> int:
	if totals.is_empty():
		totals = get_totals(stats, WeaponAttack.WeaponType.NONE)
	var flat: int = int(totals.get("mhpX", 0)) if rate_key == "mhpR" else 0
	# Integer math, as CW: b + b × rate / 100.
	var with_flat: int = base + flat
	@warning_ignore("integer_division")
	var boosted: int = with_flat + with_flat * int(totals.get(rate_key, 0)) / 100
	return clampi(boosted, MIN_MAX_HP, MAX_MAX_HP) if rate_key == "mhpR" else mini(boosted, MAX_MAX_HP)


## Spear Mastery's defense-ignore chance (%) for [param stats] with [param weapon_type], -1 when the check doesn't run
## (not a spearman with a spear, or the skill not learned).
static func get_defense_ignore(stats: CharacterStats, weapon_type: int) -> int:
	if stats.job not in SPEARMAN_JOBS or weapon_type != WeaponAttack.WeaponType.SPEAR:
		return -1
	var level: int = stats.get_skill_level(SPEAR_MASTERY)
	var skill: SkillData = Assets.skill(SPEAR_MASTERY) if level > 0 else null
	return skill.get_value(level, "prop") if skill != null else -1


## The stance chance (%) of [param stats] with [param weapon_type]: Dagger Mastery for bandits with a dagger, Iron
## Will while on for spearmen; 0 without one.
static func get_stance_chance(stats: CharacterStats, weapon_type: int) -> int:
	var skill_id: int = 0
	if stats.job in BANDIT_JOBS and weapon_type == DAGGER:
		skill_id = DAGGER_MASTERY
	elif stats.job in SPEARMAN_JOBS and stats.temporary.get_n(TemporaryStats.IRON_WILL) > 0:
		skill_id = IRON_WILL
	var level: int = stats.get_skill_level(skill_id) if skill_id != 0 else 0
	var skill: SkillData = Assets.skill(skill_id) if level > 0 else null
	return mini(skill.get_value(level, "prop"), 100) if skill != null else 0
