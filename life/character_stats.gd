## A character's stats: its level, job and ability points, and the totals Classic World's damage formulas use
## once its equipment is added (CharStat::Calc 0x1408D6160).
##
## Equipment adds its WZ "inc" stats: "incWAT" weapon attack, "incPAD" attack power (Classic World keeps the two
## apart), "incMAD" magic, "incPDD" / "incMDD" defence, "incACC", "incEVA", and STR, DEX, INT and LUK, which also
## feed the derived stats.
class_name CharacterStats
extends Resource

## Weapon attack without a weapon (0x1408D6160 adds it when the weapon slot is empty).
const BAREHANDED_WATK: int = 5
## Base critical rate and critical damage, in percent.
const BASE_CRITICAL_RATE: int = 5
const BASE_CRITICAL_DAMAGE: int = 20

@export var level: int = 1
## Job id (0 beginner, 100 warrior, 200 magician, 300 bowman, 400 thief, ...).
@export var job: int = 0
## Ability points spent on each stat (a new character's 4 each plus the 9 free points of level 1).
@export var strength: int = 13
@export var dexterity: int = 4
@export var intelligence: int = 4
@export var luck: int = 4

## The totals, set by [method compute]: the stats with equipment, then what they give.
var total_strength: int = 0
var total_dexterity: int = 0
var total_intelligence: int = 0
var total_luck: int = 0
## Weapon attack ("TotalWATK", the damage multiplier) and attack power (added to the stat term).
var weapon_attack: int = 0
var attack_power: int = 0
var magic: int = 0
## Defence: all equipment's, and the shield's own (for guarding).
var physical_defence: int = 0
var shield_defence: int = 0
var magic_defence: int = 0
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
				"incMDD", "incACC", "incEVA"]:
			bonus[key] = int(bonus.get(key, 0)) + int(part.info.get(key, 0))
	total_strength = strength + int(bonus.get("incSTR", 0))
	total_dexterity = dexterity + int(bonus.get("incDEX", 0))
	total_intelligence = intelligence + int(bonus.get("incINT", 0))
	total_luck = luck + int(bonus.get("incLUK", 0))
	@warning_ignore("integer_division")
	magic = total_intelligence / 2 + int(bonus.get("incMAD", 0))
	@warning_ignore("integer_division")
	physical_defence = total_strength / 4 + int(bonus.get("incPDD", 0))
	shield_defence = int(shield.info.get("incPDD", 0)) if shield != null else 0
	@warning_ignore("integer_division")
	magic_defence = total_intelligence / 4 + int(bonus.get("incMDD", 0))
	accuracy = get_base_accuracy() + int(bonus.get("incACC", 0))
	@warning_ignore("integer_division")
	avoidability = total_dexterity / 6 + total_luck / 3 + 5 + int(bonus.get("incEVA", 0))
	weapon_attack = int(bonus.get("incWAT", 0)) + (BAREHANDED_WATK if weapon == null else 0)
	attack_power = int(bonus.get("incPAD", 0))
	critical_rate = BASE_CRITICAL_RATE
	critical_damage = BASE_CRITICAL_DAMAGE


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
