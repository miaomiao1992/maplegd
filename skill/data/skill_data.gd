@tool
## A character skill ("Skill/<job>.img/skill/<id>"): its data per level, the weapons and actions it uses, and
## its animations (Classic World SkillInfo::LoadSkillEntry 0x140810970 / SkillLevelData 0x1407D43E0).
class_name SkillData
extends Resource

## How a skill attacks, by its process types (WZ "processtype" and "additional_process").
enum AttackKind {
	NONE,
	MELEE,
	SHOOT,
	MAGIC,
}

## Process types that make a skill an attack of each kind: 108 swings or stabs, 115 shoots, 2 and 116 are
## spells (the process set Classic World's Element Amplification also tests).
const MELEE_PROCESS: int = 108
const SHOOT_PROCESS: int = 115
const MAGIC_PROCESSES: Array[int] = [2, 116]
## A magic ball (116) is stopped by the terrain (step 30000063).
const MAGIC_BALL_PROCESS: int = 116
## A boxless melee skill with this process type stretches its swing's front edge to its "range" once a mob is
## inside the swing (CUserLocal::SkillStep_SetAfterimageRect 0x1429FE520).
const REACH_PROCESS: int = 118
## Shooting skill process types (decomp/notes/research_passes/skills_projectiles.md): 117 spreads the bullets
## over the targets, 119 searches 20 px bands along a line, 134 times the hits by the projectiles alone (and
## starts the balls 30 px further forward).
const SPREAD_PROCESS: int = 117
const BAND_LINE_PROCESS: int = 119
const PROJECTILE_TIMING_PROCESS: int = 134
const FORWARD_BALL_PROCESS: int = 134
## Skills usable in the air have one of these process types (SkillId::CanUseInAir 0x140846FC0).
const AIR_PROCESSES: Array[int] = [22, 52]
## Three Snails has no process type; Classic World's DoActiveSkill sends it to the magic attack (0x1429D3140).
const THREE_SNAILS: int = 1000
## The most mobs a skill hits (the level loader's clamp).
const MAX_MOB_COUNT: int = 15
## Weapon list keys ("weapon", "weapon2" … "weapon19").
const MAX_WEAPON_KEYS: int = 19

@export var id: int = 0
## Top-level values (e.g. "processtype", "additional_process", "weapon", "masterLevel"), keyed by WZ name.
@export var properties: Dictionary = {}
## The "info" values (e.g. "type", "areaAttack", "magicDamage").
@export var info: Dictionary = {}
## Classic World's "common" values: a level value that is 0 takes these instead.
@export var common: Dictionary = {}
## Body action names the skill picks from (empty: the weapon's own actions).
@export var actions: Array[String] = []
## Each level's values (level 1 first), keyed by WZ name.
@export var levels: Array[Dictionary] = []
## Played on the character when the skill is used.
@export var effect: SpriteAnimationData
## Played on each mob hit (layers drawn together).
@export var hits: Array[SpriteAnimationData] = []
## The projectile, and per-level ones (Three Snails), by level.
@export var ball: SpriteAnimationData
@export var level_balls: Dictionary = {}
@export var level_hits: Dictionary = {}


## The skill's highest level: its number of levels.
func get_max_level() -> int:
	return levels.size()


## The level value [param key] (an int) at [param level]. A level out of range reads level 1 (Classic World;
## v83 reads past the array), and a 0 takes the "common" value (Classic World only). "cooltimeMS" defaults to
## 1000 × "cooltime".
func get_value(level: int, key: String, default: int = 0) -> int:
	if levels.is_empty():
		return default
	if level < 1 or level > levels.size():
		level = 1
	var value: int = int(levels[level - 1].get(key, 0))
	if value == 0 and ClientRules.classic_world and common.has(key):
		value = int(common[key])
	if value == 0 and key == "cooltimeMS":
		value = 1000 * get_value(level, "cooltime")
	return value if value != 0 or levels[level - 1].has(key) or common.has(key) else default


## How many mobs the skill hits at [param level] (1 to [constant MAX_MOB_COUNT]).
func get_mob_count(level: int) -> int:
	return clampi(get_value(level, "mobCount", 1), 1, MAX_MOB_COUNT)


## How many damage lines each mob takes at [param level] (at least 1).
func get_attack_count(level: int) -> int:
	return maxi(1, get_value(level, "attackCount", 1))


## The process types (WZ "processtype" plus "additional_process").
func get_process_types() -> Array[int]:
	var result: Array[int] = []
	if properties.has("processtype"):
		result.append(int(properties["processtype"]))
	var additional: Variant = properties.get("additional_process", {})
	if additional is Dictionary:
		for value: Variant in (additional as Dictionary).values():
			result.append(int(value))
	return result


## How the skill attacks ([enum AttackKind]); [constant AttackKind.NONE] for buffs and passives.
func get_attack_kind() -> AttackKind:
	if id == THREE_SNAILS:
		return AttackKind.MAGIC
	var processes: Array[int] = get_process_types()
	for process: int in MAGIC_PROCESSES:
		if process in processes:
			return AttackKind.MAGIC
	if SHOOT_PROCESS in processes:
		return AttackKind.SHOOT
	if MELEE_PROCESS in processes:
		return AttackKind.MELEE
	return AttackKind.NONE


## True when the skill can be used in the air (step 10000009; Three Snails takes the old path, which has
## no such rule).
func can_use_in_air() -> bool:
	if id == THREE_SNAILS:
		return true
	var processes: Array[int] = get_process_types()
	for process: int in AIR_PROCESSES:
		if process in processes:
			return true
	return false


## True when [param weapon_type] (an item id / 10000 % 100) can use the skill: its weapon list is empty or
## holds it (SkillEntry::IsCorrectWeapon 0x1407FC540).
func fits_weapon(weapon_type: int) -> bool:
	var weapons: Array[int] = []
	for index: int in range(1, MAX_WEAPON_KEYS + 1):
		var key: String = "weapon" if index == 1 else "weapon%d" % index
		if properties.has(key):
			weapons.append(int(properties[key]))
	return weapons.is_empty() or weapon_type in weapons


## The projectile at [param level]: the level's own, else the skill's (null for none).
func get_ball(level: int) -> SpriteAnimationData:
	return level_balls.get(level, ball)


## The hit animations at [param level]: the level's own, else the skill's.
func get_hits(level: int) -> Array:
	return level_hits.get(level, hits)
