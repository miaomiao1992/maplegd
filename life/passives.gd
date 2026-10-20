## A character's passive skills (decomp/spec/skills.md 15-18): every learned "psd" skill whose "req" skills are met and
## whose weapon list takes the equipped weapon adds its level's amounts to the passive totals, and the mastery
## passive for the weapon gives the weapon mastery (the damage formula's M and the afterimage set).
class_name Passives
extends RefCounted

## Spear Mastery: its "prop" % of attacks ignore the mob's weapon defense, for spearmen with a spear (combat.md
## "Mob defense").
const SPEAR_MASTERY: int = 1300000
const SPEARMAN_JOBS: Array[int] = [130, 131, 132]


## Whether [param skill] counts for [param stats] with a weapon of [param weapon_type]: learned, passive ("psd"),
## its "req" skills at their levels and the weapon in its list (none = any).
static func is_active(stats: CharacterStats, skill: SkillData, weapon_type: int) -> bool:
	if skill == null or int(skill.properties.get("psd", 0)) != 1 or stats.get_skill_level(skill.id) <= 0:
		return false
	for required: int in skill.requirements:
		if stats.get_skill_level(required) < int(skill.requirements[required]):
			return false
	return skill.fits_weapon(weapon_type)


## The active passives' level values summed by key ([param keys]: e.g. "accX", "mhpR").
static func get_totals(stats: CharacterStats, weapon_type: int, keys: Array[String]) -> Dictionary[String, int]:
	var totals: Dictionary[String, int] = {}
	for key: String in keys:
		totals[key] = 0
	for skill_id: int in stats.skills:
		var skill: SkillData = Assets.skill(skill_id)
		if not is_active(stats, skill, weapon_type):
			continue
		var level: int = stats.get_skill_level(skill_id)
		for key: String in keys:
			totals[key] += skill.get_value(level, key)
	return totals


## The weapon mastery for [param weapon_type]: the "mastery" of the active mastery passive (the highest, should
## two apply), 0 without one; clamped to 0-100.
static func get_mastery(stats: CharacterStats, weapon_type: int) -> int:
	var mastery: int = 0
	for skill_id: int in stats.skills:
		var skill: SkillData = Assets.skill(skill_id)
		if is_active(stats, skill, weapon_type):
			mastery = maxi(mastery, skill.get_value(stats.get_skill_level(skill_id), "mastery"))
	return clampi(mastery, 0, 100)


## Spear Mastery's defense-ignore chance (%) for [param stats] with [param weapon_type], 0 when it doesn't apply.
static func get_defense_ignore(stats: CharacterStats, weapon_type: int) -> int:
	if stats.job not in SPEARMAN_JOBS:
		return 0
	var skill: SkillData = Assets.skill(SPEAR_MASTERY)
	if not is_active(stats, skill, weapon_type):
		return 0
	return skill.get_value(stats.get_skill_level(SPEAR_MASTERY), "prop")
