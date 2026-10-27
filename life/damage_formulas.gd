## Classic World's damage and hit formulas (its CalcDamage module, 0x1402A5000..0x1402B0000; see
## decomp/notes/combat-cw.md and research_passes/combat_damage_formulas.md): a character's basic attacks on
## mobs (basic attacks and attack skills), and mob attacks and touches on the character.
##
## Random draws become u = (uint32) r × 2^-32, and a value between a and b is a + (b - a) × u (the two swapped
## first when a > b). Spell elements apply through [method get_element_rate] (no live physical skill has one).
class_name DamageFormulas
extends RefCounted

## Mob attacks on the character land, miss, or are guarded (blocked by a shield or Claw Guard).
enum Result {
	HIT,
	MISS,
	GUARD,
}

## What kind of attack an action is for the weapon table (CalcDamage::GetAttackActionType 0x1402A52C0):
## lying down, swinging, stabbing, shooting, or mixed (any other action).
enum ActionType {
	WEAPON_DEFAULT = 0,
	CROUCH = 1,
	SWING = 2,
	STAB = 3,
	SHOOT = 4,
	MIXED = 6,
}

## Element codes in a mob's "elemAttr" (a letter, then 1 immune, 2 resist, 3 weak) and their rates; a letter
## with no digit counts as neutral (assumed: 9 live mobs have one). Two elements average their 0-3 codes:
## 0.25 × (code1 + code2) with immune 0, resist 1, neutral 2, weak 3 (combat.md "Element rate").
const ELEMENT_CODES: Dictionary = { 1: 0, 2: 1, 3: 3 }
const NEUTRAL_ELEMENT_CODE: int = 2
const ELEMENT_RATES: Array[float] = [0.0, 0.75, 1.0, 1.25]
## ElementalCrash (mob stat 85) makes immune and resist neutral for these elements only.
const CRASHABLE_ELEMENTS: String = "IFL"
const ELEMENTAL_CRASH: int = 85
## Heal's pool terms (combat.md "Heal vs undead"): the base, r's range and the per-target divisor.
const HEAL_BASE: float = 2.5
const HEAL_ROLL_LOW: float = 0.1
const HEAL_ROLL_HIGH: float = 1.2
const HEAL_DIVISOR: float = 1.5
## Invincible's jobs (Cleric 230-232) and the most it takes off a touch (combat.md 47).
const INVINCIBLE_JOBS := Vector2i(230, 232)
const INVINCIBLE_CAP: float = 0.5
## The DoT formula's INT divisor and per-level-gap reduction (combat.md "DoT and bleed").
const DOT_INT_DIVISOR: float = 125.0
const DOT_GAP_RATE: float = 0.05
## Iron Arrow's damage falloff per target along the arrow (combat.md "Physical damage").
const IRON_ARROW_FALLOFF: float = 0.8
## Draws a character's attack takes per mob, used round-robin by its damage lines.
const DRAWS_PER_MOB: int = 11
## Draws a mob attack (or touch) on the character takes.
const DRAWS_PER_HIT_TAKEN: int = 8
const MAX_DAMAGE: int = 99999
const MAX_DAMAGE_TAKEN: int = 50000000
## A mob hit's raw damage is attack × (x + y·u), u in [0, 1): CW since 2026-10-21, and v83 (CW before the patch).
const MOB_DAMAGE_SPREAD := Vector2(1.2, 0.2)
const V83_MOB_DAMAGE_SPREAD := Vector2(1.1, 0.4)
## One draw as a fraction: 2^-32.
const DRAW_SCALE: float = 1.0 / 4294967296.0
## Lucky Seven: thrown with a claw, it uses LUK × 3.0 and its "z" / 1000 as the mastery rate (0x1402A5440,
## 0x1402A5C80).
const LUCKY_SEVEN: int = 4001003
const LUCKY_SEVEN_MULTIPLIER: float = 3.0
const LUCKY_SEVEN_MASTERY_DIVISOR: float = 1000.0
## Power Knockback always lands a critical hit (0x1402A6800).
const ALWAYS_CRITICAL_SKILLS: Array[int] = [3001003]
## Process types that change the action type for the weapon table: 48 uses the weapon's default, 123 counts as
## mixed (0x1402A52C0).
const WEAPON_DEFAULT_PROCESS: int = 48
const MIXED_PROCESS: int = 123
## A spell's damage: its "mad" / 100 × the character's magic × (Q / MAGIC_STAT_DIVISOR + 1) (0x1402A7450).
const MAGIC_STAT_DIVISOR: float = 125.0
## The stat window's bare-hands weapon (type 39) and its weapon attack (CUIStat__CalcDamageRange_q).
const BARE_HANDS_WEAPON: int = 1392000
const BARE_HANDS_ATTACK: int = 5


## One line of an attack's damage: 0 when it missed.
class Line:
	var damage: int = 0
	var critical: bool = false


## The terms of the physical damage formula for a weapon and action (CalcDamage::GetWeaponFormula
## 0x1402A5440): primary and secondary stat, the base roll's range, the weapon multiplier and the divisors of
## the stat terms.
class WeaponFormula:
	var primary: int = 0
	var secondary: int = 0
	var base_min: float = 0.8
	var base_max: float = 1.0
	var multiplier: float = 0.0
	var primary_divisor: float = 100.0
	var secondary_divisor: float = 100.0
	var attack_power_divisor: float = 50.0


## The damage lines (one per line of the attack) of a physical attack by [param stats], wielding
## [param weapon_id] (0 for none) in [param action] (a character attack action), on a mob of [param mob]
## (CalcDamage::PDamage 0x1402A6800). [param random] supplies the mob's 11 draws. A shot's projectile adds
## [param projectile_attack] to the weapon attack (throwing stars' "incWAT"). [param skill] at
## [param skill_level] (null for a basic attack) multiplies it by its "damage" / 100.
static func roll_attack(
	stats: CharacterStats,
	weapon_id: int,
	action: int,
	mob: MobData,
	lines: int,
	random: CRand32,
	projectile_attack: int = 0,
	skill: SkillData = null,
	skill_level: int = 0,
	mob_stats: TemporaryStats = null,
	target_index: int = 0,
) -> Array[Line]:
	var draws: Array[float] = []
	for index: int in DRAWS_PER_MOB:
		draws.append(random.next() * DRAW_SCALE)
	var weapon_type: WeaponAttack.WeaponType = WeaponAttack.get_weapon_type(weapon_id)
	var action_type: ActionType = get_action_type(action, weapon_type)
	if skill != null:
		action_type = get_skill_action_type(skill, action_type, weapon_type)
	var formula: WeaponFormula = get_weapon_formula(stats, weapon_type, action_type)
	var mastery: float = get_mastery_rate(stats.weapon_mastery)
	var skill_rate: float = 1.0
	var always_critical: bool = false
	if skill != null:
		skill_rate = skill.get_value(skill_level, "damage", 100) / 100.0
		always_critical = skill.id in ALWAYS_CRITICAL_SKILLS
		if skill.id == LUCKY_SEVEN and weapon_type == WeaponAttack.WeaponType.CLAW:
			formula.multiplier = LUCKY_SEVEN_MULTIPLIER
			formula.primary = stats.total_luck
			mastery = skill.get_value(skill_level, "z") / LUCKY_SEVEN_MASTERY_DIVISOR
	var mob_level: int = int(mob.get_info("level", 0))
	var defense: int = get_mob_defense(int(mob.get_info("PDDamage", 0)), mob_stats, false)
	# Spear Mastery: when its check runs, the first draw decides whether this mob's defense is ignored and the lines
	# start at the second draw (combat.md "Mob defense", "Random numbers").
	var first_draw: int = 0
	var ignore_chance: int = Passives.get_defense_ignore(stats, weapon_type)
	if ignore_chance >= 0:
		first_draw = 1
		if ignore_chance / 100.0 > draws[0]:
			defense = 0
	var mob_avoid: int = get_mob_avoid(mob, mob_stats)
	var immune: bool = is_physically_immune(mob, mob_stats)
	var no_auto_hit: bool = mob.is_boss()
	var always_hits: bool = skill != null and SkillData.ALWAYS_HIT_PROCESS in skill.get_process_types()
	var gap: int = maxi(0, mob_level - stats.level)
	var accuracy: float = 100.0 * stats.accuracy / (10 * gap + 255)
	var margin: float = accuracy - mob_avoid
	var auto_hit_margin: float = gap * (stats.level * 0.5 + 15.0) + 25.0
	var spread: float = 0.15 + 0.2 / (exp(margin / 12.0) + 1.0)
	var result: Array[Line] = []
	var used: Dictionary = { }
	var at: int = first_draw
	for line_index: int in lines:
		var line := Line.new()
		result.append(line)
		# A physically immune mob, before the hit roll: the line takes its first draw (immune while it % 100 ≥
		# RespectPImmune, 0 in CW, so always), skips the hit, Darkness and crit rolls and deals PImmuneDamage; it
		# never misses (combat.md "Physical immunity"; Phase 4 audit P4-17).
		if immune:
			at += 1
			line.damage = maxi(int(mob.get_info("PImmuneDamage", 1)), 1)
			continue
		var wrapped: bool = used.has(at % DRAWS_PER_MOB)
		used[at % DRAWS_PER_MOB] = true
		var roll: float = _between(draws[at % DRAWS_PER_MOB], 1.0 - spread, 1.0 + spread)
		var darkness_draw: int = at + 1
		at += 2
		var hits: bool = (not no_auto_hit and margin >= auto_hit_margin) or accuracy * roll >= mob_avoid
		hits = hits and _passes_darkness(stats, draws[darkness_draw % DRAWS_PER_MOB])
		# Marker 128 always hits, bosses too (combat.md 17); its draws are still taken.
		hits = hits or always_hits
		if not hits:
			continue
		var stat_roll: float = _between(draws[at % DRAWS_PER_MOB], formula.primary * mastery, formula.primary)
		var base_roll: float = _between(draws[(darkness_draw + 2) % DRAWS_PER_MOB], formula.base_min, formula.base_max)
		at = darkness_draw + 3
		var stat_term: float = (
			(stat_roll / formula.primary_divisor if formula.primary_divisor != 0.0 else 0.0) * formula.multiplier
		)
		var secondary_term: float = (
			formula.secondary / formula.secondary_divisor if formula.secondary_divisor != 0.0 else 0.0
		)
		var power_term: float = (
			stats.attack_power / formula.attack_power_divisor if formula.attack_power_divisor != 0.0 else 0.0
		)
		var damage: float = (
			skill_rate * (base_roll + stat_term + secondary_term + power_term)
			* (stats.weapon_attack + projectile_attack)
		)
		damage = damage * 100.0 / (defense + 100.0)
		damage = damage / get_level_scale(mob_level, stats.level)
		if wrapped:
			at += int(draws[(at + line_index) % DRAWS_PER_MOB] * 9.0)
		if stats.critical_rate > 0:
			line.critical = int(draws[at % DRAWS_PER_MOB] * 100.0) < stats.critical_rate
			at += 1
		line.critical = line.critical or always_critical
		if line.critical:
			damage = damage * ((stats.critical_damage + 100.0) / 100.0)
		# Iron Arrow's falloff: × 0.8^i for the i-th target along the arrow, after the crit (combat.md).
		if skill != null and skill.id == SkillData.IRON_ARROW:
			damage = damage * pow(IRON_ARROW_FALLOFF, target_index)
		line.damage = clampi(int(damage), 1, MAX_DAMAGE)
	return result


## Whether physical lines on [param mob] are immune (combat.md "Physical immunity"): its template's "PImmune" or the
## Weapon Immunity stat (mob skill 140). Nothing classic gives the attacker RespectPImmune or IgnoreAllImmune.
static func is_physically_immune(mob: MobData, mob_stats: TemporaryStats) -> bool:
	return (
		int(mob.get_info("PImmune", 0)) != 0 or (mob_stats != null and mob_stats.has_stat(TemporaryStats.MOB_PIMMUNE))
	)


## The damage lines of spell [param skill] at [param skill_level] cast by [param stats] on a mob of
## [param mob] (CalcDamage::MDamage 0x1402A7450). [param random] supplies the mob's 11 draws, used like
## [method roll_attack]'s without the base roll. A spell with "fixdamage" (Three Snails) always hits for it.
static func roll_magic(
	stats: CharacterStats,
	mob: MobData,
	lines: int,
	random: CRand32,
	skill: SkillData,
	skill_level: int,
	mob_stats: TemporaryStats = null,
) -> Array[Line]:
	var draws: Array[float] = []
	for index: int in DRAWS_PER_MOB:
		draws.append(random.next() * DRAW_SCALE)
	var result: Array[Line] = []
	var fixed: int = skill.get_value(skill_level, "fixdamage")
	var element_rate: float = get_element_rate(skill, mob, mob_stats)
	var spell_rate: float = skill.get_value(skill_level, "mad") / 100.0
	var mastery: float = get_mastery_rate(skill.get_value(skill_level, "mastery"))
	var mob_level: int = int(mob.get_info("level", 0))
	var defense: int = get_mob_defense(int(mob.get_info("MDDamage", 0)), mob_stats, true)
	var mob_avoid: int = get_mob_avoid(mob, mob_stats)
	var no_auto_hit: bool = mob.is_boss()
	var always_hits: bool = skill != null and SkillData.ALWAYS_HIT_PROCESS in skill.get_process_types()
	var gap: int = maxi(0, mob_level - stats.level)
	var accuracy: float = 100.0 * stats.accuracy / (10 * gap + 255)
	var margin: float = accuracy - mob_avoid
	var auto_hit_margin: float = gap * (stats.level * 0.5 + 15.0) + 25.0
	var spread: float = 0.15 + 0.2 / (exp(margin / 12.0) + 1.0)
	var used: Dictionary = { }
	var at: int = 0
	for line_index: int in lines:
		var line := Line.new()
		result.append(line)
		if fixed > 0:
			line.damage = clampi(fixed, 1, MAX_DAMAGE)
			continue
		var wrapped: bool = used.has(at % DRAWS_PER_MOB)
		used[at % DRAWS_PER_MOB] = true
		var roll: float = _between(draws[at % DRAWS_PER_MOB], 1.0 - spread, 1.0 + spread)
		var darkness_draw: float = draws[(at + 1) % DRAWS_PER_MOB]
		at += 2
		var hits: bool = (not no_auto_hit and margin >= auto_hit_margin) or accuracy * roll >= mob_avoid
		hits = hits and _passes_darkness(stats, darkness_draw)
		hits = hits or always_hits
		if not hits:
			continue
		var stat_roll: float = _between(
			draws[at % DRAWS_PER_MOB],
			stats.total_intelligence * mastery,
			stats.total_intelligence,
		)
		at += 1
		var damage: float = spell_rate * stats.magic_attack * (stat_roll / MAGIC_STAT_DIVISOR + 1.0)
		damage = damage * 100.0 / (defense + 100.0)
		damage = damage * element_rate
		damage = damage / get_level_scale(mob_level, stats.level)
		if wrapped:
			at += int(draws[(line_index + at) % DRAWS_PER_MOB] * 9.0)
		if stats.critical_rate > 0:
			line.critical = int(draws[at % DRAWS_PER_MOB] * 100.0) < stats.critical_rate
			at += 1
		if line.critical:
			damage = damage * ((stats.critical_damage + 100.0) / 100.0)
		line.damage = clampi(int(damage), 1, MAX_DAMAGE)
	return result


## How a mob attack or touch on the character turns out (CalcDamage::MobAttackHitResult 0x1402AF400 for
## physical ones; magic attacks always hit), and the damage it deals when it hits (MobPDamage 0x1402AD6B0 /
## MobMDamage 0x1402AD8D0). [param attack] is null for a touch. Returns [code][Result, damage][/code].
## [param random] supplies the 8 draws.
static func roll_hit_taken(
	stats: CharacterStats,
	mob: MobData,
	attack: MobAttackData,
	random: CRand32,
	mob_stats: TemporaryStats = null,
) -> Array:
	var draws: Array[float] = []
	for index: int in DRAWS_PER_HIT_TAKEN:
		draws.append(random.next() * DRAW_SCALE)
	var magic: bool = attack != null and attack.magic
	if not magic:
		var result: Result = _roll_avoid(stats, mob, draws)
		if result != Result.HIT:
			return [result, 0]
	var attack_value: int
	if attack == null:
		attack_value = int(mob.get_info("PADamage", 0))
	else:
		attack_value = attack.magic_damage if magic else attack.physical_damage
	# The mob's attack-up / -down lists (buffs.md 17): × (1 + IndiePADR / 100) + IndiePAD (physical only).
	if mob_stats != null and not magic:
		attack_value = (
			int(attack_value * (1.0 + mob_stats.get_indie_sum(TemporaryStats.MOB_INDIE_PADR) / 100.0))
			+ mob_stats.get_indie_sum(TemporaryStats.MOB_INDIE_PAD)
		)
	var defense: int = stats.magic_defense if magic else stats.physical_defense
	# Raw = attack × (1.2 + 0.2u) in CW since the 2026-10-21 patch (decomp/spec/combat.md "Damage"); v83 and CW
	# before it: × (1.1 + 0.4u). Same mean, narrower range.
	var spread: Vector2 = MOB_DAMAGE_SPREAD if ClientRules.classic_world else V83_MOB_DAMAGE_SPREAD
	var raw: float = (spread.x + spread.y * draws[0]) * maxi(attack_value, 0)
	var taken: float = raw * (1.0 - defense / (defense + 300.0 + raw * 2.0)) - (defense / 25.0 + stats.level / 10.0)
	if attack == null:
		taken *= 1.0 - get_invincible_rate(stats)
	return [Result.HIT, int(clampf(taken, 1.0, MAX_DAMAGE_TAKEN))]


## The share of a touch Invincible takes off (combat.md 47; buffs.md "Formulas"): its level's x / 100 for Clerics
## (jobs 230-232) only; 0 without it, or when x / 100 falls outside 0..0.5 (skipped, not clamped).
static func get_invincible_rate(stats: CharacterStats) -> float:
	if (
		not stats.temporary.has_stat(TemporaryStats.INVINCIBLE)
		or stats.job < INVINCIBLE_JOBS.x or stats.job > INVINCIBLE_JOBS.y
	):
		return 0.0
	var skill: SkillData = Assets.skill(stats.temporary.get_reason(TemporaryStats.INVINCIBLE))
	if skill == null:
		return 0.0
	var rate: float = skill.get_value(stats.temporary.get_n(TemporaryStats.INVINCIBLE), "x") / 100.0
	return rate if rate >= 0.0 and rate <= INVINCIBLE_CAP else 0.0


## A DoT-formula hit of [param skill] at [param level] on [param mob] (combat.md "DoT and bleed"; also Invincible's
## reflect, combat.md 47): dot / 100 × MAD × (INT / 125 + 1) × the element rate, ÷ (1 + 0.05 · level gap) when the
## mob is higher, × (100 + CRD) / 100 when [param crit_draw] (0-99) is below the critical rate; 1-99,999. Returns
## [damage, critical]; damage 0 when the element rate is 0. Element Amp isn't added (no 2nd-job source).
static func roll_dot(
	stats: CharacterStats,
	skill: SkillData,
	level: int,
	mob: MobData,
	mob_stats: TemporaryStats,
	crit_draw: int,
) -> Array:
	var rate: float = get_element_rate(skill, mob, mob_stats)
	if rate <= 0.0:
		return [0, false]
	var damage: float = skill.get_value(level, "dot") / 100.0 * stats.magic_attack * (
		stats.total_intelligence / DOT_INT_DIVISOR + 1.0
	) * rate
	var gap: int = int(mob.get_info("level", 0)) - stats.level
	if gap > 0:
		damage /= 1.0 + DOT_GAP_RATE * gap
	var critical: bool = stats.critical_rate > 0 and crit_draw < stats.critical_rate
	if critical:
		damage *= (stats.critical_damage + 100.0) / 100.0
	return [clampi(int(damage), 1, MAX_DAMAGE), critical]


## One bleed tick of [param skill] at [param level] on [param mob] (combat.md "DoT and bleed"): dot/100 × (1 + (2 ·
## STR + DEX) / 100 + AP / 50) × WATK × element rate, ÷ (1 + 0.05 · gap) for a higher mob, critical on
## [param crit_draw] < the crit rate; no mastery, roll or defense. Returns [damage, critical].
static func roll_bleed(
	stats: CharacterStats,
	skill: SkillData,
	level: int,
	mob: MobData,
	mob_stats: TemporaryStats,
	crit_draw: int,
) -> Array:
	var rate: float = get_element_rate(skill, mob, mob_stats)
	if rate <= 0.0:
		return [0, false]
	var damage: float = (
		skill.get_value(level, "dot") / 100.0
		* (1.0 + (2.0 * stats.total_strength + stats.total_dexterity) / 100.0 + stats.attack_power / 50.0)
		* stats.weapon_attack * rate
	)
	var gap: int = int(mob.get_info("level", 0)) - stats.level
	if gap > 0:
		damage /= 1.0 + DOT_GAP_RATE * gap
	var critical: bool = stats.critical_rate > 0 and crit_draw < stats.critical_rate
	if critical:
		damage *= (stats.critical_damage + 100.0) / 100.0
	return [clampi(int(damage), 1, MAX_DAMAGE), critical]


## What Bless absorbs of [param damage] (combat.md 46.1): trunc(damage × y / 100) of its level, when the stat's
## reason is Bless itself; 0 otherwise.
static func get_bless_absorbed(stats: CharacterStats, damage: int) -> int:
	if stats.temporary.get_reason(TemporaryStats.BLESS) != SkillData.BLESS:
		return 0
	var skill: SkillData = Assets.skill(SkillData.BLESS)
	@warning_ignore("integer_division")
	return damage * skill.get_value(stats.temporary.get_n(TemporaryStats.BLESS), "y") / 100 if skill != null else 0


## Heal's pool (combat.md "Heal vs undead"): trunc(((INT · r + LUK) / 1000 + 2.5) × MAD × x / 100 × ((t − 1) · 0.5 +
## 1)), with [param t] = the party members healed (1-6) + the undead mobs hit (0-15) and [param r] in 0.1 .. 1.2.
static func get_heal_pool(stats: CharacterStats, skill: SkillData, skill_level: int, t: int, r: float) -> int:
	return int(
		((stats.total_intelligence * r + stats.total_luck) / 1000.0 + HEAL_BASE)
		* stats.magic_attack * skill.get_value(skill_level, "x")
		/ 100.0
		* ((t - 1) * 0.5 + 1.0)
	)


## Heal's damage on an undead [param mob] (combat.md "Heal vs undead"): Raw = pool / t / 1.5, then the magic defense,
## the level scale and the crit as in [method roll_magic]; one line, no hit roll (assumed).
static func roll_heal(
	stats: CharacterStats,
	mob: MobData,
	random: CRand32,
	skill: SkillData,
	skill_level: int,
	t: int,
	mob_stats: TemporaryStats = null,
) -> Array[Line]:
	var r: float = _between(random.next() * DRAW_SCALE, HEAL_ROLL_LOW, HEAL_ROLL_HIGH)
	var damage: float = get_heal_pool(stats, skill, skill_level, t, r) / float(maxi(t, 1)) / HEAL_DIVISOR
	var defense: int = get_mob_defense(int(mob.get_info("MDDamage", 0)), mob_stats, true)
	damage = damage * 100.0 / (defense + 100.0)
	damage = damage * get_element_rate(skill, mob, mob_stats)
	damage = damage / get_level_scale(int(mob.get_info("level", 0)), stats.level)
	var line := Line.new()
	if stats.critical_rate > 0:
		line.critical = int(random.next() * DRAW_SCALE * 100.0) < stats.critical_rate
	if line.critical:
		damage = damage * ((stats.critical_damage + 100.0) / 100.0)
	line.damage = clampi(int(damage), 1, MAX_DAMAGE)
	return [line]


## The rate [param skill]'s element (its "elemAttr", one or two letters) deals to [param mob] (combat.md "Element
## rate"): 1 without an element; else by the mob's code for it, averaged over two elements.
static func get_element_rate(skill: SkillData, mob: MobData, mob_stats: TemporaryStats = null) -> float:
	var elements: String = str(skill.properties.get("elemAttr", "")).to_upper() if skill != null else ""
	if elements.is_empty():
		return 1.0
	var mob_elements: String = str(mob.get_info("elemAttr", ""))
	var crashed: bool = mob_stats != null and mob_stats.has_stat(ELEMENTAL_CRASH)
	var codes: Array[int] = []
	for element: String in elements.left(2):
		var code: int = NEUTRAL_ELEMENT_CODE
		var at: int = mob_elements.find(element)
		if at >= 0 and at + 1 < mob_elements.length() and mob_elements[at + 1].is_valid_int():
			code = int(ELEMENT_CODES.get(int(mob_elements[at + 1]), NEUTRAL_ELEMENT_CODE))
		if crashed and code < NEUTRAL_ELEMENT_CODE and CRASHABLE_ELEMENTS.contains(element):
			code = NEUTRAL_ELEMENT_CODE
		codes.append(code)
	if codes.size() == 1:
		return ELEMENT_RATES[codes[0]]
	return 0.25 * (codes[0] + codes[1])


## The hit roll's Darkness check (combat.md "Hit roll (player → mob)"): with Darkness n on the character, the line
## hits only when its draw [param u] > d = clamp(n / 100, 0, 1); without it there is no check.
static func _passes_darkness(stats: CharacterStats, u: float) -> bool:
	if stats.temporary == null or not stats.temporary.has_stat(TemporaryStats.DARKNESS):
		return true
	var d: float = clampf(stats.temporary.get_n(TemporaryStats.DARKNESS) / 100.0, 0.0, 1.0)
	return d <= 0.0 or u > d


## A mob's weapon ([param magic] false) or magic defense from its template's [param base] (buffs.md 17):
## trunc((1 + IndiePDR / 100) × base) + IndiePDD (magic: the MDR / MDD lists), at least 0.
static func get_mob_defense(base: int, mob_stats: TemporaryStats, magic: bool) -> int:
	if mob_stats == null:
		return maxi(0, base)
	var rate: int = mob_stats.get_indie_sum(TemporaryStats.MOB_INDIE_MDR if magic else TemporaryStats.MOB_INDIE_PDR)
	var flat: int = mob_stats.get_indie_sum(TemporaryStats.MOB_INDIE_MDD if magic else TemporaryStats.MOB_INDIE_PDD)
	return maxi(0, int((1.0 + rate / 100.0) * base) + flat)


## A mob's avoid: its template's plus its IndieEVA list (buffs.md 17), at least 0.
static func get_mob_avoid(mob: MobData, mob_stats: TemporaryStats) -> int:
	var bonus: int = mob_stats.get_indie_sum(TemporaryStats.MOB_INDIE_EVA) if mob_stats != null else 0
	return maxi(0, int(mob.get_info("eva", 0)) + bonus)


## The avoid roll and the guards against a physical mob attack (0x1402AF400).
static func _roll_avoid(stats: CharacterStats, mob: MobData, draws: Array[float]) -> Result:
	var mob_level: int = int(mob.get_info("level", 0))
	var gap: int = maxi(0, stats.level - mob_level)
	var accuracy: float = 100.0 * int(mob.get_info("acc", 0)) / (5.0 * (gap + 51))
	var avoid: float = stats.avoidability / (1.0 + stats.avoidability / 80.0) / (1.0 + gap / 40.0)
	var spread: float = 0.15 + 0.2 / (1.0 + exp((accuracy - avoid) / 12.0))
	var roll: float = _between(draws[1], 1.0 - spread, 1.0 + spread)
	var hits: bool = roll * accuracy >= avoid
	if not hits:
		var floor_chance: float = clampf(exp((accuracy - avoid) / 18.0) * 0.03, 0.02, 0.03)
		hits = (avoid > accuracy * (1.0 + spread) and floor_chance > draws[2]) or draws[3] < 0.08
	if not hits:
		return Result.MISS
	if stats.shield_defense > 0 and maxf(0.05, stats.shield_defense / (stats.shield_defense + 500.0)) > draws[4]:
		return Result.GUARD
	return Result.HIT


## The kind of action [param action] (a character attack action) is for the damage formula, wielding a
## [param weapon_type] (0x1402A52C0; basic attacks only). Classic World numbers its actions differently, so
## they are told apart by name: "proneStab" lies down, "swing…" swings (shoots with a claw), "stab…" stabs,
## "shoot…" shoots.
static func get_action_type(action: int, weapon_type: WeaponAttack.WeaponType) -> ActionType:
	var action_name: String = WeaponAttack.get_action_name(action)
	if action_name == "proneStab":
		return ActionType.CROUCH
	if action_name.begins_with("swing"):
		return ActionType.SHOOT if weapon_type == WeaponAttack.WeaponType.CLAW else ActionType.SWING
	# savage counts as a stab, avenger as a shot (combat.md 6).
	if action_name.begins_with("stab") or action_name == "savage":
		return ActionType.STAB
	if action_name.begins_with("shoot") or action_name == "avenger":
		return ActionType.SHOOT
	return ActionType.MIXED


## The action type of a physical [param skill]'s attack, given its action's [param action_type]: process
## type 48 uses [param weapon_type]'s default (stab, swing or shoot), 123 counts as mixed (0x1402A52C0).
static func get_skill_action_type(
	skill: SkillData,
	action_type: ActionType,
	weapon_type: WeaponAttack.WeaponType,
) -> ActionType:
	var processes: Array[int] = skill.get_process_types()
	if MIXED_PROCESS in processes:
		return ActionType.MIXED
	if WEAPON_DEFAULT_PROCESS not in processes:
		return action_type
	match weapon_type:
		WeaponAttack.WeaponType.ONE_HANDED_AXE, WeaponAttack.WeaponType.ONE_HANDED_BLUNT, WeaponAttack \
				.WeaponType \
				.TWO_HANDED_AXE, WeaponAttack.WeaponType.TWO_HANDED_BLUNT, WeaponAttack.WeaponType.POLEARM:
			return ActionType.SWING
		WeaponAttack.WeaponType.BOW, WeaponAttack.WeaponType.CROSSBOW, WeaponAttack.WeaponType.CLAW:
			return ActionType.SHOOT
	return ActionType.STAB


## The physical damage terms of [param weapon_type] in [param action_type] for [param stats] (0x1402A5440).
static func get_weapon_formula(
	stats: CharacterStats,
	weapon_type: WeaponAttack.WeaponType,
	action_type: ActionType,
) -> WeaponFormula:
	var formula := WeaponFormula.new()
	if action_type == ActionType.CROUCH:
		formula.base_min = 0.2
		formula.base_max = 0.3
		formula.primary_divisor = 300.0
		formula.secondary_divisor = 300.0
		formula.attack_power_divisor = 150.0
	match weapon_type:
		WeaponAttack.WeaponType.ONE_HANDED_SWORD, WeaponAttack.WeaponType.WAND, WeaponAttack.WeaponType.STAFF:
			_set_stats(formula, stats.total_strength, stats.total_dexterity)
			formula.multiplier = 1.8
		WeaponAttack.WeaponType.ONE_HANDED_AXE, WeaponAttack.WeaponType.ONE_HANDED_BLUNT:
			_set_stats(formula, stats.total_strength, stats.total_dexterity)
			formula.multiplier = _by_action(action_type, 2.4, 1.2, 0.0, 1.7999999999999998)
		WeaponAttack.WeaponType.DAGGER:
			_set_stats(formula, stats.total_luck, stats.total_strength + stats.total_dexterity)
			formula.multiplier = _by_action(action_type, 1.0, 2.0, 0.0, 1.5)
		WeaponAttack.WeaponType.TYPE_39:
			_set_stats(formula, stats.total_strength, stats.total_dexterity)
			formula.multiplier = 1.0
		WeaponAttack.WeaponType.TWO_HANDED_SWORD:
			_set_stats(formula, stats.total_strength, stats.total_dexterity)
			formula.multiplier = 2.5
		WeaponAttack.WeaponType.TWO_HANDED_AXE, WeaponAttack.WeaponType.TWO_HANDED_BLUNT:
			_set_stats(formula, stats.total_strength, stats.total_dexterity)
			formula.multiplier = _by_action(action_type, 3.0, 2.0, 0.0, 2.5)
		WeaponAttack.WeaponType.SPEAR:
			_set_stats(formula, stats.total_strength, stats.total_dexterity)
			formula.multiplier = _by_action(action_type, 1.5, 3.5, 0.0, 2.5)
		WeaponAttack.WeaponType.POLEARM:
			_set_stats(formula, stats.total_strength, stats.total_dexterity)
			formula.multiplier = _by_action(action_type, 3.5, 1.5, 0.0, 2.5)
		WeaponAttack.WeaponType.BOW, WeaponAttack.WeaponType.CROSSBOW, WeaponAttack.WeaponType.CLAW:
			if weapon_type == WeaponAttack.WeaponType.CLAW:
				_set_stats(formula, stats.total_luck, stats.total_strength + stats.total_dexterity)
			else:
				_set_stats(formula, stats.total_dexterity, stats.total_strength)
			match action_type:
				ActionType.SWING, ActionType.MIXED:
					formula.multiplier = 1.0
					formula.base_min = 0.8
					formula.base_max = 1.0
					formula.primary_divisor = 300.0
					formula.secondary_divisor = 300.0
					formula.attack_power_divisor = 150.0
				ActionType.STAB:
					formula.multiplier = 1.0
					formula.primary_divisor = 300.0
					formula.secondary_divisor = 300.0
				ActionType.SHOOT:
					formula.multiplier = 2.5
	# A crouched attack always has a multiplier of 1.
	if action_type == ActionType.CROUCH:
		formula.multiplier = 1.0
	return formula


## The attack range the stat window shows for [param stats] wielding [param weapon_id] (decomp/spec/characters.md
## "Stat window attack range", CUIStat__CalcDamageRange_q): the damage formula's terms without the mob, the low end
## with the smaller of the swing / stab multipliers and the mastery, the high end with the larger and no mastery.
## Bows, crossbows and claws use the shot, with [param projectile_attack] added to the weapon attack. Bare hands
## count as pseudo-weapon 1392000 (type 39); their [constant BARE_HANDS_ATTACK] weapon attack is already in the
## stats' total (combat uses it too, combat.md 1.6). A weapon the character can't use keeps its own formula and gets
## that attack in the window (its own adds nothing; the RE's pick, M).
static func get_shown_attack_range(stats: CharacterStats, weapon_id: int, projectile_attack: int = 0) -> Vector2i:
	var bare_hands: bool = weapon_id == 0 or weapon_id == BARE_HANDS_WEAPON
	var weapon_type: WeaponAttack.WeaponType = WeaponAttack.get_weapon_type(
		BARE_HANDS_WEAPON if bare_hands else weapon_id
	)
	var shooting: bool = weapon_type in [
		WeaponAttack.WeaponType.BOW,
		WeaponAttack.WeaponType.CROSSBOW,
		WeaponAttack.WeaponType.CLAW,
	]
	var formulas: Array[WeaponFormula] = []
	if shooting:
		formulas.append(get_weapon_formula(stats, weapon_type, ActionType.SHOOT))
	else:
		formulas.append(get_weapon_formula(stats, weapon_type, ActionType.SWING))
		formulas.append(get_weapon_formula(stats, weapon_type, ActionType.STAB))
	formulas.sort_custom(
		func(a: WeaponFormula, b: WeaponFormula) -> bool:
			return a.multiplier < b.multiplier,
	)
	var attack: int = stats.weapon_attack + (projectile_attack if shooting else 0) + (
		BARE_HANDS_ATTACK if not bare_hands and not stats.weapon_usable else 0
	)
	var low: WeaponFormula = formulas[0]
	var high: WeaponFormula = formulas[-1]
	return Vector2i(
		int(attack * _get_formula_total(stats, low, low.base_min, get_mastery_rate(stats.weapon_mastery))),
		int(attack * _get_formula_total(stats, high, high.base_max, 1.0)),
	)


## A formula's sum before the weapon attack: [param base] plus the stat terms, the primary stat at [param share].
static func _get_formula_total(stats: CharacterStats, formula: WeaponFormula, base: float, share: float) -> float:
	var total: float = base
	if formula.primary_divisor != 0.0:
		total += formula.primary * share / formula.primary_divisor * formula.multiplier
	if formula.secondary_divisor != 0.0:
		total += formula.secondary / formula.secondary_divisor
	if formula.attack_power_divisor != 0.0:
		total += stats.attack_power / formula.attack_power_divisor
	return total


## The share of the primary stat the lowest stat roll reaches, from weapon mastery [param mastery] (base
## mastery plus mastery skills; CalcDamage::GetMasteryRate 0x1402A5C80).
static func get_mastery_rate(mastery: int) -> float:
	return (mastery / 10.0 + 0.1) * 0.7


## What damage on a mob of [param mob_level] is divided by when the character is [param level].
static func get_level_scale(mob_level: int, level: int) -> float:
	var gap: int = mob_level - level
	if mob_level <= 0 or gap <= 0:
		return 1.0
	if gap < 10:
		return 1.0 + pow(gap, 2.0) * 0.005
	return 1.0 + gap * 0.05


static func _set_stats(formula: WeaponFormula, primary: int, secondary: int) -> void:
	formula.primary = primary
	formula.secondary = secondary


## The multiplier for [param action_type]: [param swing], [param stab], [param shoot] or [param mixed] (0 for
## any other kind).
static func _by_action(action_type: ActionType, swing: float, stab: float, shoot: float, mixed: float) -> float:
	match action_type:
		ActionType.SWING:
			return swing
		ActionType.STAB:
			return stab
		ActionType.SHOOT:
			return shoot
		ActionType.MIXED:
			return mixed
	return 0.0


## A value between [param from] and [param to] at [param fraction] (get_rand 0x1402CDF20).
static func _between(fraction: float, from: float, to: float) -> float:
	if from > to:
		var swap: float = from
		from = to
		to = swap
	return from + (to - from) * fraction
