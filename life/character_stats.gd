## A character's stats: its level, job and ability points, and the totals Classic World's damage formulas use
## once its equipment is added (CharStat::Calc 0x1408D6160).
##
## Equipment adds its WZ "inc" stats: "incWAT" weapon attack, "incPAD" attack power (Classic World keeps the two
## apart), "incMAD" magic attack, "incPDD" / "incMDD" defense, "incACC", "incEVA", and STR, DEX, INT and LUK, which also
## feed the derived stats.
class_name CharacterStats
extends Resource

## Weapon attack without a weapon (0x1408D6160 adds it when the weapon slot is empty).
const BAREHANDED_WATK: int = 5
## The highest a stat can be raised while creating a character.
const NEW_CHARACTER_MAX_STAT: int = 12
## Base critical rate and critical damage, in percent.
const BASE_CRITICAL_RATE: int = 5
const BASE_CRITICAL_DAMAGE: int = 20

@export var level: int = 1
## Job id (0 beginner, 100 warrior, 200 magician, 300 bowman, 400 thief, ...).
@export var job: int = 0
## Each stat's ability points. A new character has 4 in each and 9 more to spend, but no stat above
## [constant NEW_CHARACTER_MAX_STAT] while creating it; the default spends them on STR, then DEX.
@export var strength: int = 12
@export var dexterity: int = 5
@export var intelligence: int = 4
@export var luck: int = 4
## Base max HP and MP, without equipment (the server's; a new character has 50 and 5).
@export var max_hp: int = 50
@export var max_mp: int = 5
## Skill levels by skill id. There is no skill window yet, so they are set here.
@export var skills: Dictionary[int, int] = {}

## Current HP and MP; -1 until [method compute] fills them up.
var hp: int = -1
var mp: int = -1

## The totals, set by [method compute]: the stats with equipment, then what they give.
var total_max_hp: int = 0
var total_max_mp: int = 0
var total_strength: int = 0
var total_dexterity: int = 0
var total_intelligence: int = 0
var total_luck: int = 0
## Weapon attack ("TotalWATK", the damage multiplier) and attack power (added to the stat term).
var weapon_attack: int = 0
var attack_power: int = 0
var magic_attack: int = 0
## Defense: all equipment's, and the shield's own (for guarding).
var physical_defense: int = 0
var shield_defense: int = 0
var magic_defense: int = 0
var accuracy: int = 0
var avoidability: int = 0
var critical_rate: int = BASE_CRITICAL_RATE
var critical_damage: int = BASE_CRITICAL_DAMAGE


## Works out the totals with [param equipment] worn (avatar parts; body, head, face and hair add nothing).
## [param shield] is the worn shield, if any.
func compute(equipment: Array[AvatarPartData], weapon: AvatarPartData, shield: AvatarPartData = null) -> void:
	var bonus: Dictionary = {}
	for part: AvatarPartData in equipment:
		for key: String in ["incSTR", "incDEX", "incINT", "incLUK", "incWAT", "incPAD", "incMAD", "incPDD",
				"incMDD", "incACC", "incEVA", "incMHP", "incMMP"]:
			bonus[key] = int(bonus.get(key, 0)) + int(part.info.get(key, 0))
	total_strength = strength + int(bonus.get("incSTR", 0))
	total_dexterity = dexterity + int(bonus.get("incDEX", 0))
	total_intelligence = intelligence + int(bonus.get("incINT", 0))
	total_luck = luck + int(bonus.get("incLUK", 0))
	total_max_hp = max_hp + int(bonus.get("incMHP", 0))
	total_max_mp = max_mp + int(bonus.get("incMMP", 0))
	hp = total_max_hp if hp < 0 else mini(hp, total_max_hp)
	mp = total_max_mp if mp < 0 else mini(mp, total_max_mp)
	@warning_ignore("integer_division")
	magic_attack = total_intelligence / 2 + int(bonus.get("incMAD", 0))
	@warning_ignore("integer_division")
	physical_defense = total_strength / 4 + int(bonus.get("incPDD", 0))
	shield_defense = int(shield.info.get("incPDD", 0)) if shield != null else 0
	@warning_ignore("integer_division")
	magic_defense = total_intelligence / 4 + int(bonus.get("incMDD", 0))
	accuracy = get_base_accuracy() + int(bonus.get("incACC", 0))
	@warning_ignore("integer_division")
	avoidability = total_dexterity / 6 + total_luck / 3 + 5 + int(bonus.get("incEVA", 0))
	weapon_attack = int(bonus.get("incWAT", 0)) + (BAREHANDED_WATK if weapon == null else 0)
	attack_power = int(bonus.get("incPAD", 0))
	critical_rate = BASE_CRITICAL_RATE
	critical_damage = BASE_CRITICAL_DAMAGE


## The level of skill [param skill_id] the character has (0 without it).
func get_skill_level(skill_id: int) -> int:
	return int(skills.get(skill_id, 0))


## Accuracy from the stats by job branch (beginner, warrior, magician, bowman, thief).
func get_base_accuracy() -> int:
	var common: float = total_dexterity * 1.2 + 2 * level + total_luck * 0.6
	@warning_ignore("integer_division")
	match job % 1000 / 100:
		1:
			return int(common / 2.5 + 10.0)
		2:
			return int((total_intelligence * 1.2 + 2 * level + total_luck * 0.6) / 5.1 + 20.0)
		3:
			return int(common / 4.8 + 20.0)
		4:
			return int(common * 0.25 + 15.0)
	return int(common / 2.5 + 5.0)
