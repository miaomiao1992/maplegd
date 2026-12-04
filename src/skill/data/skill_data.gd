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
## Box attacks / debuffs that send the melee packet (Threaten, Steal, Savage Blow) and the magic one (Magic Claw,
## Slow, Cold Beam, Thunder Bolt; skills.md process types, 21-22).
const BOX_MELEE_PROCESS: int = 1
const BOX_MAGIC_PROCESS: int = 2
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
## Iron Arrow: one piercing arrow with a damage falloff per target (skills.md 37).
const IRON_ARROW: int = 3201004
## A Final Attack (marker 110; skills.md 40-43): cast only on the server's request, while CTS 101 names it.
const FINAL_ATTACK_PROCESS: int = 110
## Party buffs (Rage, Meditation, Bless, Haste): they reach the party members in their box (skills.md 19).
const PARTY_BUFF_PROCESS: int = 17
## The main hit's damage is cleared: the sub-skill carries it (Arrow Bomb, Poison Breath; skills.md, marker 48).
const CLEARED_DAMAGE_PROCESS: int = 48
## Always hits: no hit roll, bosses too (Threaten, Slow, the damageless debuffs; combat.md 17).
const ALWAYS_HIT_PROCESS: int = 128
const PROJECTILE_TIMING_PROCESS: int = 134
## Skills whose balls start 30 px in front of the character: Double Shot and Lucky Seven only (by id; FA: Bow, Drain
## and Iron Arrow share their process type 134 but not the offset; skills.md "Projectile timing").
const FORWARD_BALL_SKILLS: Array[int] = [3001002, 4001003]
## Skills usable in the air have one of these process types (SkillId::CanUseInAir 0x140846FC0).
const AIR_PROCESSES: Array[int] = [22, 52]
## Three Snails has no process type; Classic World's DoActiveSkill sends it to the magic attack (0x1429D3140).
const THREE_SNAILS: int = 1000
## Heal: no reuse delay (get_skill_reuse_delay 0x140990B90).
const HEAL: int = 2301001
## Bless (CW's id; v83's 2301004): its absorb and heal bonus read the stat only with this reason (buffs.md 6).
const BLESS: int = 2301003
## Teleport (F/P, I/L, Cleric; skills.md 44-49): a legacy movement skill, no attack.
const TELEPORT_SKILLS: Array[int] = [2101001, 2201001, 2301000]
## Skills whose reuse delay without a cooltime is [constant LONG_REUSE_DELAY_MS] (Dark Sight 4001001; the other
## two are unreleased).
const LONG_REUSE_SKILLS: Array[int] = [1111005, 1211005, 4001001]
## Rush's reuse delay (skills.md 25).
const RUSH_REUSE_MS: int = 1700
## Reuse delays without a cooltime (ms): the long one, buffs and toggles (process types 6, 17 and 113), type 27,
## and every other skill. A cooltime gives cooltimeMS − [constant COOLTIME_REUSE_MARGIN_MS], at least
## [constant MIN_COOLTIME_REUSE_MS].
const LONG_REUSE_DELAY_MS: int = 1000
const BUFF_REUSE_DELAY_MS: int = 600
const BUFF_REUSE_PROCESSES: Array[int] = [6, 17, 113]
const SHORT_REUSE_DELAY_MS: int = 120
const SHORT_REUSE_PROCESS: int = 27
const DEFAULT_REUSE_DELAY_MS: int = 300
const COOLTIME_REUSE_MARGIN_MS: int = 300
const MIN_COOLTIME_REUSE_MS: int = 120
## The most mobs a skill hits (the level loader's clamp).
const MAX_MOB_COUNT: int = 15
## Weapon list keys ("weapon", "weapon2" … "weapon19").
const MAX_WEAPON_KEYS: int = 19

@export var id: int = 0
## Top-level values (e.g. "processtype", "additional_process", "weapon", "masterLevel"), keyed by WZ name.
@export var properties: Dictionary = { }
## The "info" values (e.g. "type", "areaAttack", "magicDamage").
@export var info: Dictionary = { }
## Classic World's "common" values: a level value that is 0 takes these instead.
@export var common: Dictionary = { }
## Body action names the skill picks from (empty: the weapon's own actions).
@export var actions: Array[String] = []
## Each level's values (level 1 first), keyed by WZ name.
@export var levels: Array[Dictionary] = []
## Played on the character when the skill is used.
@export var effect: SpriteAnimationData
## The "effect0" node: a second effect of the cast, drawn at its own "z" (map-rendering.md 192: Steal's is z -1,
## so it draws behind the body). When it plays beside "effect" isn't settled.
@export var effect0: SpriteAnimationData
## The "effect1" node: what a Final Attack proc (its CTS 101 set) plays (skills.md 41).
@export var effect1: SpriteAnimationData
## The "affected" node: played once on each party member a party buff or Heal reaches (buffs.md, user effect 4).
@export var affected: SpriteAnimationData
## Played on each mob hit (layers drawn together).
@export var hits: Array[SpriteAnimationData] = []
## Drawn on each mob the skill's stat is on while it lasts ("mob"), placed by [member mob_effect_pos]: 1 the mob's
## position, 2 its head, 3 its body center (decomp/spec/buffs.md "Mob stat effects").
@export var mob_effect: SpriteAnimationData
@export var mob_effect_pos: int = 0
## Played once before [member mob_effect] loops ("mob/pre"; Amazon's Judgement), or null.
@export var mob_effect_pre: SpriteAnimationData
## The projectile, and per-level ones (Three Snails), by level.
@export var ball: SpriteAnimationData
@export var level_balls: Dictionary = { }
@export var level_hits: Dictionary = { }
## Its name and description (String/Skill.img).
@export var skill_name: String = ""
@export var description: String = ""
## Its other String/Skill.img texts, e.g. the per-level lines "h1".."hN" (a level's "hs" names its line).
@export var texts: Dictionary = { }
## The skills it needs and their levels ("req": skill id → level).
@export var requirements: Dictionary = { }
## Its icon looks: normal, hovered and disabled.
@export var icon: SpriteData
@export var icon_mouse_over: SpriteData
@export var icon_disabled: SpriteData


## The skill's highest level: its number of levels.
func get_max_level() -> int:
	return levels.size()


## The level value [param key] (an int) at [param level]. A level out of range reads level 1, and a 0 takes the
## "common" value. "cooltimeMS" defaults to 1000 × "cooltime".
func get_value(level: int, key: String, default: int = 0) -> int:
	if levels.is_empty():
		return default
	if level < 1 or level > levels.size():
		level = 1
	var value: int = int(levels[level - 1].get(key, 0))
	if value == 0 and common.has(key):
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


## The triggered sub-skill (skills.md 26: "extraSkillInfo" → its hidden skill id and delay), or [0, 0].
func get_sub_skill() -> Array[int]:
	var extra: Variant = properties.get("extraSkillInfo", { })
	if not extra is Dictionary or (extra as Dictionary).is_empty():
		return [0, 0]
	var entry: Dictionary = (extra as Dictionary).values()[0]
	return [int(str(entry.get("skill", "0"))), int(entry.get("delay", 0))]


## The main process type (WZ "processtype" alone; 0 without one). The box kinds 1 and 2 are read from it only:
## "additional_process" lists can hold a 1 that isn't a box (the Final Attacks).
func get_process_type() -> int:
	return int(properties.get("processtype", 0))


## Whether the skill reaches party members in its box: a party buff, or Heal (skills.md 19).
func is_party_skill() -> bool:
	return id == HEAL or PARTY_BUFF_PROCESS in get_process_types()


## The process types (WZ "processtype" plus "additional_process").
func get_process_types() -> Array[int]:
	var result: Array[int] = []
	if properties.has("processtype"):
		result.append(int(properties["processtype"]))
	var additional: Variant = properties.get("additional_process", { })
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
	if MELEE_PROCESS in processes or get_process_type() == BOX_MELEE_PROCESS or is_rush():
		return AttackKind.MELEE
	return AttackKind.NONE


## Whether this is a Final Attack skill (marker 110).
func is_final_attack() -> bool:
	return FINAL_ATTACK_PROCESS in get_process_types()


## Whether this is a Rush (process −1, its own step list; skills.md 25).
func is_rush() -> bool:
	return id in WeaponAttack.RUSH_SKILLS


## True when the skill can be used in the air (step 10000009). Three Snails takes the old magic path, which
## refuses it off a foothold (0x14292F930; only Heal is exempt there).
func can_use_in_air() -> bool:
	if id == THREE_SNAILS:
		return false
	var processes: Array[int] = get_process_types()
	for process: int in AIR_PROCESSES:
		if process in processes:
			return true
	return false


## How long the skill can't be used again, at [param level] (Classic World get_skill_reuse_delay 0x140990B90):
## 0 for Heal; cooltimeMS − 300 but at least 120 for a skill with a cooltime (read only for a level above 0);
## else 1000 for [constant LONG_REUSE_SKILLS], 600 for buffs and toggles, 120 for process type 27 and 300 for
## the rest.
func get_reuse_delay(level: int) -> int:
	if id == HEAL:
		return 0
	var cooltime: int = get_value(level, "cooltimeMS") if level > 0 else 0
	if cooltime > 0:
		return maxi(cooltime - COOLTIME_REUSE_MARGIN_MS, MIN_COOLTIME_REUSE_MS)
	if id in LONG_REUSE_SKILLS:
		return LONG_REUSE_DELAY_MS
	if is_rush():
		return RUSH_REUSE_MS
	var processes: Array[int] = get_process_types()
	for process: int in BUFF_REUSE_PROCESSES:
		if process in processes:
			return BUFF_REUSE_DELAY_MS
	if SHORT_REUSE_PROCESS in processes:
		return SHORT_REUSE_DELAY_MS
	return DEFAULT_REUSE_DELAY_MS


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
