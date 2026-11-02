## A character's stats: its level, job and ability points, and the totals Classic World's damage formulas use
## once its equipment is added (CharStat::Calc 0x1408D6160).
##
## Equipment adds its WZ "inc" stats: "incWAT" weapon attack, "incPAD" attack power (Classic World keeps the two
## apart), "incMAD" magic attack, "incPDD" / "incMDD" defense, "incACC", "incEVA", and STR, DEX, INT and LUK, which also
## feed the derived stats.
class_name CharacterStats
extends Resource

## Base critical rate and critical damage, in percent.
const BASE_CRITICAL_RATE: int = 5
const BASE_CRITICAL_DAMAGE: int = 20
## The equipment stats added up.
const BONUS_KEYS: Array[String] = [
	"incSTR",
	"incDEX",
	"incINT",
	"incLUK",
	"incWAT",
	"incPAD",
	"incMAD",
	"incPDD",
	"incMDD",
	"incACC",
	"incEVA",
	"incMHP",
	"incMMP",
	"incSpeed",
	"incJump",
	"incCRT",
	"incCRD",
]
## Speed and jump before equipment (percent; there are no AP for them).
const BASE_SPEED: int = 100
## A transformation's speed and jump limits (avatar.md "Transformed characters" 7).
const MORPH_MIN_SPEED: int = 80
const MORPH_MAX_SPEED: int = 140
const MORPH_MAX_JUMP: int = 120
const BASE_JUMP: int = 100
## Job names by job id: the client's job-name lookup (StringPool 32-73, read by 0x1402F7050).
const JOB_NAMES: Dictionary = {
	0: "Beginner",
	100: "Swordsman",
	110: "Fighter",
	120: "Page",
	130: "Spearman",
	200: "Magician",
	210: "Wizard (Fire,Poison)",
	220: "Wizard (Ice,Lightning)",
	230: "Cleric",
	300: "Archer",
	310: "Hunter",
	320: "Crossbowman",
	400: "Rogue",
	410: "Assassin",
	420: "Bandit",
}
## The totals temporary stats change ([member unbuffed] keeps them without).
const BUFFED_TOTALS: Array[String] = [
	"weapon_attack",
	"attack_power",
	"magic_attack",
	"physical_defense",
	"magic_defense",
	"accuracy",
	"avoidability",
	"total_speed",
	"total_jump",
]

## The character's own values ([method to_data]): the exported base stats, skills and SP.
## The computed stats the dev tools may override.
const OVERRIDABLE: Array[String] = [
	"total_strength",
	"total_dexterity",
	"total_intelligence",
	"total_luck",
	"total_max_hp",
	"total_max_mp",
	"weapon_attack",
	"attack_power",
	"magic_attack",
	"physical_defense",
	"magic_defense",
	"accuracy",
	"avoidability",
	"critical_rate",
	"critical_damage",
	"total_speed",
	"total_jump",
]
const DATA_KEYS: Array[String] = [
	"character_name",
	"level",
	"job",
	"strength",
	"dexterity",
	"intelligence",
	"luck",
	"max_hp",
	"max_mp",
	"skills",
	"experience",
	"meso",
	"ap",
	"fame",
	"gender",
	"sp",
	"profession_exp",
	"hp_mp_ap",
	"ap_max_hp",
	"ap_max_mp",
]

## Fame's bounds (the user, 2026-10-30; v83 servers kept it in a short).
const MIN_FAME: int = -30000
const MAX_FAME: int = 30000

## The character's name (shown on the status bar and the name tag).
@export var character_name: String = ""
@export var level: int = 1
## Job id (0 beginner, 100 warrior, 200 magician, 300 bowman, 400 thief, ...).
@export var job: int = 0
## Each stat's ability points. A new character has 4 in each and 9 more to spend, but no stat above
## 12 while creating it; the default spends them on STR, then DEX.
@export var strength: int = 12
@export var dexterity: int = 5
@export var intelligence: int = 4
@export var luck: int = 4
## Base max HP and MP, without equipment (the server's; a new character has 50 and 5).
@export var max_hp: int = 50
@export var max_mp: int = 5
## Skill levels by skill id. There is no skill window yet, so they are set here.
@export var skills: Dictionary[int, int] = { }
## EXP toward the next level, mesos, unspent ability points, and unspent skill points by job (the server
## owns these; the client's copy follows its stat changes).
@export var experience: int = 0
@export var meso: int = 0
@export var ap: int = 0
## The AP spent on max HP / MP and what they added (an AP Reset gives them back; the server's).
@export var hp_mp_ap: int = 0
@export var ap_max_hp: int = 0
@export var ap_max_mp: int = 0
## Fame, kept between [constant MIN_FAME] and [constant MAX_FAME] (the user, 2026-10-30).
@export var fame: int = 0:
	set(value):
		fame = clampi(value, MIN_FAME, MAX_FAME)

## 0 male, 1 female (equipment's gender rule; the clone's characters are male for now).
@export var gender: int = 0
## The worn equipment's own stats by item id (item instances: their "inc" values); a part missing here counts
## its template's "info".
var equip_stats: Dictionary[int, Dictionary] = { }
## What worn items drawn on no avatar add (a pet's equip): their own stats, with no requirement check.
var _flat_bonus: Dictionary = { }
@export var sp: Dictionary[int, int] = { }
## Each profession's crafting EXP toward its next level, by profession skill id ([Crafting]; the level is the skill's).
@export var profession_exp: Dictionary[int, int] = { }

## Current HP and MP; -1 until [method compute] fills them up.
var hp: int = -1
var mp: int = -1

## The totals, set by [method compute]: the stats with equipment, then what they give.
## The final values an admin's dev tools put in place of the computed ones ([constant OVERRIDABLE] name → value).
var overrides: Dictionary = { }
var total_max_hp: int = 0
var total_max_mp: int = 0
var total_strength: int = 0
var total_dexterity: int = 0
var total_intelligence: int = 0
var total_luck: int = 0
## Weapon attack ("TotalWATK", the damage multiplier) and attack power (added to the stat term).
var weapon_attack: int = 0
## Worn items whose requirements fail (they add nothing; [method compute]), and a pet equip while its pet is in.
var unusable_ids: Array[int] = []
## Whether a pet is out: its pet equip adds its stats only then; put away, the equip shows red and adds nothing until
## the pet comes back (the user, live 2026-11-02).
var pet_out: bool = false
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
## Speed and jump with equipment and temporary stats (percent).
var total_speed: int = BASE_SPEED
var total_jump: int = BASE_JUMP
## The weapon mastery: the mastery passive's "mastery" for the worn weapon, 0 without one ([Passives]).
var weapon_mastery: int = 0
## Taken off the speed after its 30-140 clamp (Dark Sight; buffs.md "Using a buff").
var speed_penalty: int = 0
## Buffs and debuffs (the server's; [method compute] adds them to the totals).
var temporary := TemporaryStats.new()
## The totals without temporary stats (the stat window compares against them), by property name.
var unbuffed: Dictionary[String, int] = { }
## False when no weapon is worn or the character doesn't meet the weapon's requirements (Classic World): basic
## attacks are refused and the weapon adds nothing.
var weapon_usable: bool = false


## The character's own values as plain data (the exported base stats, skills, SP, HP and MP): what a message or
## the database carries. The totals are worked out again from them ([method compute_worn]).
func to_data() -> Dictionary:
	var data: Dictionary = { "hp": hp, "mp": mp }
	for key: String in DATA_KEYS:
		var value: Variant = get(key)
		data[key] = value.duplicate() if value is Dictionary else value
	return data


## A character's stats from [param data] ([method to_data]'s form); missing keys keep their defaults.
static func from_data(data: Dictionary) -> CharacterStats:
	var stats := CharacterStats.new()
	stats.apply_data(data)
	return stats


## Takes the values in [param data] ([method to_data]'s form) over these; missing keys stay as they are.
func apply_data(data: Dictionary) -> void:
	for key: String in DATA_KEYS:
		if not data.has(key):
			continue
		var current: Variant = get(key)
		if current is Dictionary:
			(current as Dictionary).assign(data[key])
		else:
			set(key, data[key])
	hp = int(data.get("hp", hp))
	mp = int(data.get("mp", mp))


## Works out the totals from the equipment worn in [param tabs] (an inventory's tabs: the Equip tab's negative
## slots, each with its own stats when it has them, and the Deco tab's worn cash items: rings, cash clothes and
## the pet's equip, whose scrolled speed or jump is the character's too; the user, 2026-10-29), bare hands when no
## weapon is worn. Both the server and the client keep their totals current this way, so a normal item hidden under
## a cash cover still counts.
func compute_worn(tabs: Dictionary) -> void:
	equip_stats.clear()
	_flat_bonus.clear()
	var parts: Array[AvatarPartData] = []
	var weapon: AvatarPartData
	var shield: AvatarPartData
	var resting: Array[int] = []
	for tab: int in [ItemData.Tab.EQUIP, ItemData.Tab.DECO]:
		var slots: Dictionary = tabs.get(tab, { })
		for slot: int in slots:
			if slot >= 0:
				continue
			var item_id: int = int(slots[slot][0])
			var stats: Dictionary = slots[slot][2] if slots[slot].size() > 2 else { }
			var category: String = EquipSlots.get_category(item_id)
			var part: AvatarPartData = Assets.avatar_part(category, item_id) if not category.is_empty() else null
			if part == null:
				# Drawn on no avatar (a pet's equip): its stats count as they are, while the pet is out.
				if tab == ItemData.Tab.DECO and slot == -Pets.get_equip_position() and not pet_out:
					resting.append(item_id)
					continue
				for key: String in BONUS_KEYS:
					_flat_bonus[key] = int(_flat_bonus.get(key, 0)) + int(stats.get(key, 0))
				continue
			if slots[slot].size() > 2:
				equip_stats[item_id] = stats
			parts.append(part)
			if slot == -EquipSlots.WEAPON:
				weapon = part
			elif slot == -EquipSlots.SHIELD:
				shield = part
	if weapon == null:
		weapon = Assets.avatar_part("Weapon", DamageFormulas.BARE_HANDS_WEAPON)
		if weapon != null:
			parts.append(weapon)
	compute(parts, weapon, shield)
	unusable_ids.append_array(resting)


## Works out the totals with [param equipment] worn (avatar parts; body, head, face and hair add nothing).
## [param shield] is the worn shield, if any. Equipment the character doesn't meet the requirements of
## ([method meets_requirements], against the totals without it) adds nothing, a weapon included: it still swings
## but adds no weapon attack ([member weapon_usable]). The usable list is CW's fixpoint (items.md "Equipment" 8):
## the first failing item is dropped and the rest re-checked without its bonuses, until every item left passes; the
## dropped ones are [member unusable_ids] (the equipment window's wearDisabled overlay).
func compute(equipment: Array[AvatarPartData], weapon: AvatarPartData, shield: AvatarPartData = null) -> void:
	var usable: Array[AvatarPartData] = equipment.duplicate()
	unusable_ids.clear()
	var dropped: bool = true
	while dropped:
		dropped = false
		for part: AvatarPartData in usable:
			if not meets_requirements(part.info, _sum_bonus(usable, part), part.id):
				usable.erase(part)
				unusable_ids.append(part.id)
				dropped = true
				break
	weapon_usable = weapon != null and weapon in usable
	if shield != null and shield not in usable:
		shield = null
	var bonus: Dictionary = _sum_bonus(usable)
	for key: String in _flat_bonus:
		bonus[key] = int(bonus.get(key, 0)) + int(_flat_bonus[key])
	total_strength = strength + int(bonus.get("incSTR", 0))
	total_dexterity = dexterity + int(bonus.get("incDEX", 0))
	total_intelligence = intelligence + int(bonus.get("incINT", 0))
	total_luck = luck + int(bonus.get("incLUK", 0))
	var weapon_type: int = (
		WeaponAttack.get_weapon_type(weapon.id)
		if weapon != null and weapon_usable
		else WeaponAttack \
				.WeaponType \
				.NONE
	)
	var passives: Dictionary[String, int] = Passives.get_totals(self, weapon_type)
	# Max HP / MP: the server's base plus equipment, times the passives' percent (the server sends the base).
	total_max_hp = Passives.get_boosted_max(self, max_hp + int(bonus.get("incMHP", 0)), "mhpR", passives)
	total_max_mp = Passives.get_boosted_max(self, max_mp + int(bonus.get("incMMP", 0)), "mmpR", passives)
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
	weapon_attack = int(bonus.get("incWAT", 0))
	# With the weapon slot empty the total gets 5 more, for hits and the stat window alike (combat.md 1.6).
	if weapon == null or weapon.id == DamageFormulas.BARE_HANDS_WEAPON:
		weapon_attack += DamageFormulas.BARE_HANDS_ATTACK
	attack_power = int(bonus.get("incPAD", 0))
	critical_rate = BASE_CRITICAL_RATE + int(bonus.get("incCRT", 0))
	critical_damage = BASE_CRITICAL_DAMAGE + int(bonus.get("incCRD", 0))
	total_speed = BASE_SPEED + int(bonus.get("incSpeed", 0))
	total_jump = BASE_JUMP + int(bonus.get("incJump", 0))
	_apply_passives(weapon_type, passives)
	for key: String in BUFFED_TOTALS:
		unbuffed[key] = int(get(key))
	_apply_temporary()
	for key: String in overrides:
		set(key, int(overrides[key]))
	hp = mini(hp, total_max_hp)
	mp = mini(mp, total_max_mp)


## Adds the passive skills for a weapon of [param weapon_type] (decomp/spec/skills.md 15-16): the psd sums
## [param totals] and the job's mastery skill for the weapon (its mastery and its "x" / "y" stats).
func _apply_passives(weapon_type: int, totals: Dictionary[String, int]) -> void:
	attack_power += totals["padX"]
	magic_attack += totals["madX"]
	physical_defense += totals["pddX"]
	magic_defense += totals["mddX"]
	accuracy += totals["accX"]
	avoidability += totals["evaX"]
	critical_rate += totals["crtX"]
	critical_damage += totals["crdX"]
	weapon_mastery = 0
	var row: Array = Passives.get_mastery_row(self, weapon_type)
	var skill_level: int = get_skill_level(int(row[2])) if not row.is_empty() else 0
	var skill: SkillData = Assets.skill(int(row[2])) if skill_level > 0 else null
	if skill == null:
		return
	weapon_mastery = clampi(skill.get_value(skill_level, "mastery"), 0, 100)
	for entry: Array in [[row[3], "x"], [row[4], "y"]]:
		if entry[0] != "":
			set(entry[0], int(get(entry[0])) + skill.get_value(skill_level, entry[1]))


## Adds the temporary stats to the totals (decomp/spec/buffs.md "Formulas"): (base + regular n) × (1 + Σ indie
## percent / 100) + Σ indie flat for the combat totals; speed and jump add the regular bonus (Dash never applies in
## CW) and the indie sum; Dark Sight's speed penalty is kept apart ([member speed_penalty]): it applies after the
## clamp.
func _apply_temporary() -> void:
	var t: TemporaryStats = temporary
	attack_power = t.get_total(attack_power, TemporaryStats.PAD, TemporaryStats.INDIE_PAD, TemporaryStats.INDIE_PADR)
	magic_attack = t.get_total(magic_attack, TemporaryStats.MAD, TemporaryStats.INDIE_MAD, TemporaryStats.INDIE_MADR)
	physical_defense = t.get_total(
		physical_defense,
		TemporaryStats.PDD,
		TemporaryStats.INDIE_PDD,
		TemporaryStats.INDIE_PDDR,
	)
	magic_defense = t.get_total(magic_defense, TemporaryStats.MDD, TemporaryStats.INDIE_MDD, TemporaryStats.INDIE_MDDR)
	accuracy = t.get_total(accuracy, TemporaryStats.ACC, TemporaryStats.INDIE_ACC, TemporaryStats.INDIE_ACCR)
	avoidability = t.get_total(avoidability, TemporaryStats.EVA, TemporaryStats.INDIE_EVA, TemporaryStats.INDIE_EVAR)
	total_speed += t.get_n(TemporaryStats.SPEED) + t.get_indie_sum(TemporaryStats.INDIE_SPEED)
	# A transformation's speed (80-140) and jump (up to 120) replace the character's, equipment and buffs ignored;
	# Slow still applies (avatar.md "Transformed characters" 7).
	var morph: MorphData = Assets.morph(t.get_n(TemporaryStats.MORPH)) if t.has_stat(TemporaryStats.MORPH) else null
	if morph != null:
		total_speed = clampi(int(morph.get_info("speed", 100)), MORPH_MIN_SPEED, MORPH_MAX_SPEED)
	# Slow (buffs.md 9): the speed becomes n; a negative n is added instead.
	if t.has_stat(TemporaryStats.SLOW):
		var slow: int = t.get_n(TemporaryStats.SLOW)
		total_speed = slow if slow >= 0 else total_speed + slow
	speed_penalty = (
		int(t.extras.get(TemporaryStats.DARK_SIGHT, 0))
		if t.get_reason(TemporaryStats.DARK_SIGHT) == TemporaryStats.DARK_SIGHT_SKILL
		else 0
	)
	total_jump += t.get_n(TemporaryStats.JUMP) + t.get_indie_sum(TemporaryStats.INDIE_JUMP)
	if morph != null:
		total_jump = mini(int(morph.get_info("jump", 100)), MORPH_MAX_JUMP)


## The speed shown and used: [member total_speed] clamped to 30-140, less [member speed_penalty], at least 0.
func get_shown_speed() -> int:
	return maxi(clampi(total_speed, MovementAttributes.MIN_SPEED, MovementAttributes.MAX_SPEED) - speed_penalty, 0)


## The level of skill [param skill_id] the character has (0 without it), at most the skill's highest level
## (CSkillInfo::GetSkillLevel 0x14080DD00).
func get_skill_level(skill_id: int) -> int:
	var skill_level: int = int(skills.get(skill_id, 0))
	if skill_level <= 0:
		return 0
	var skill: SkillData = Assets.skill(skill_id)
	return mini(skill_level, skill.get_max_level()) if skill != null and skill.get_max_level() > 0 else skill_level


## Whether the job is a GM's (branch 8 or 9).
func is_gm() -> bool:
	@warning_ignore("integer_division")
	var branch: int = job % 1000 / 100
	return branch == 8 or branch == 9


## True when the character, with the stat totals [param bonus] adds (the other equipment's "inc" sums), meets the
## requirements in [param info] of item [param item_id] (CItemInfo::IsAbleToEquip 0x1403E1B80; items.md
## "Equipment" 3): GMs (branch 8 or 9) always do; otherwise the gender from the id ((id / 1000) % 10: 0 / 5 male,
## 1 / 6 female), the level and STR, DEX, INT and LUK must reach "reqLevel" and "reqSTR"… "reqLUK", fame
## "reqPOP" when it isn't 0, and "reqJob" must be 0 (anyone), -1 for beginners only, or have the bit of the job's
## branch (1 << (branch - 1)).
func meets_requirements(info: Dictionary, bonus: Dictionary = { }, item_id: int = 0) -> bool:
	if is_gm():
		return true
	return meets_stat_requirements(info, bonus, item_id) and meets_job_requirement(info)


## Whether the character's gender can wear [param item_id] ((id / 1000) % 10: 0 / 5 male, 1 / 6 female, else
## either). CW refuses a wrong-gender item silently (items.md "Equipping").
func fits_gender(item_id: int) -> bool:
	@warning_ignore("integer_division")
	var gender_digit: int = item_id / 1000 % 10
	if (gender_digit == 0 or gender_digit == 5) and gender != 0 and item_id > 0:
		return false
	return not ((gender_digit == 1 or gender_digit == 6) and gender != 1)


## The requirements but the job's (items.md "Equipment" 4 tells a job-only failure apart).
func meets_stat_requirements(info: Dictionary, bonus: Dictionary = { }, item_id: int = 0) -> bool:
	if not fits_gender(item_id):
		return false
	if level < int(info.get("reqLevel", 0)):
		return false
	for entry: Array in [
		["reqSTR", strength, "incSTR"],
		["reqDEX", dexterity, "incDEX"],
		["reqINT", intelligence, "incINT"],
		["reqLUK", luck, "incLUK"],
	]:
		if int(entry[1]) + int(bonus.get(entry[2], 0)) < int(info.get(entry[0], 0)):
			return false
	return int(info.get("reqPOP", 0)) == 0 or fame >= int(info.get("reqPOP", 0))


## The "reqJob" requirement alone.
func meets_job_requirement(info: Dictionary) -> bool:
	@warning_ignore("integer_division")
	var branch: int = job % 1000 / 100
	if branch == 8 or branch == 9:
		return true
	var required_job: int = int(info.get("reqJob", 0))
	if required_job == -1:
		return branch == 0
	return required_job == 0 or (branch > 0 and required_job & (1 << (branch - 1)) != 0)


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


## The "inc" stats of [param equipment] summed by key (each item's own from [member equip_stats], else its
## template's), leaving out [param excluded].
func _sum_bonus(equipment: Array[AvatarPartData], excluded: AvatarPartData = null) -> Dictionary:
	var bonus: Dictionary = { }
	for part: AvatarPartData in equipment:
		if part == excluded:
			continue
		var stats: Dictionary = equip_stats.get(part.id, part.info)
		for key: String in BONUS_KEYS:
			bonus[key] = int(bonus.get(key, 0)) + int(stats.get(key, 0))
	return bonus
