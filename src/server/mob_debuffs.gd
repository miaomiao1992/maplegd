## What the player's skills do to the mobs they hit (decomp/spec/skills.md 50 "Mob debuffs"; buffs.md 17-27): the
## server's half. Each entry lists the mob stats a skill sets and their values (a skill level key, "-key" negated,
## or a number); "prop" skills land only when the level's prop passes; stuns last `subTime` ms (Steal) or `time`
## (Thunder Bolt's 2000 is already in ms), the rest `time` s. DoT skills fill the mob's DoT list (bit 94; buffs.md
## 26) on their level's prop and the server deals their ticks. A mob that resists the skill's element takes none
## of it (CW's skill text: no burn, poison, ice slow or lightning stun). Slow doesn't land on a mob Slow already
## holds; Steal lands once per mob, its Attack Power even on a boss. Assumed (M): bosses take only the stat cuts
## (no stun, slow or DoT).
class_name MobDebuffs
extends RefCounted

## skill id → {"stats": [[mob stat, value]], "prop": rolls prop, "duration": "time" / "time_ms" / "subTime"}.
const DEBUFFS: Dictionary = {
	1201004: { "stats": [[TemporaryStats.MOB_INDIE_SLOW, "speed"], [TemporaryStats.MOB_INDIE_PDD, "x"]] },
	2101002: { "stats": [[TemporaryStats.MOB_INDIE_SLOW, "speed"], [TemporaryStats.MOB_INDIE_EVA, "-x"]] },
	2201002: { "stats": [[TemporaryStats.MOB_INDIE_SLOW, "speed"], [TemporaryStats.MOB_INDIE_EVA, "-x"]] },
	2201003: { "stats": [[TemporaryStats.MOB_INDIE_SLOW, "speed"]] },
	2201004: { "stats": [[TemporaryStats.MOB_STUN, 1]], "prop": true, "duration": "time_ms" },
	3101005: { "stats": [[TemporaryStats.MOB_STUN, 1]], "prop": true },
	4201002: { "stats": [[TemporaryStats.MOB_STUN, 1]], "prop": true, "duration": "subTime" },
	3100001: { "stats": [[TemporaryStats.MOB_INDIE_SLOW, "speed"]], "prop": true },
	3200001: { "stats": [[TemporaryStats.MOB_INDIE_SLOW, "speed"]], "prop": true },
}
## Skills whose hits set a DoT (Fire Arrow, Poison Breath's cloud).
const DOT_SKILLS: Array[int] = [2101003, 2101005]
## Amazon's Judgement (Hunter, Crossbowman): a passive slow on the bowman's hits.
const ON_HIT_PASSIVES: Array[int] = [3100001, 3200001]
## Steal's IndiePAD on the thief, for this long (buffs.md 27).
const STEAL: int = 4201002
const STEAL_BUFF_MS: int = 60000
## Axe Mastery (Fighter): its bleed, only with an axe.
const AXE_MASTERY: int = 1100001
const AXES: Array[int] = [WeaponAttack.WeaponType.ONE_HANDED_AXE, WeaponAttack.WeaponType.TWO_HANDED_AXE]
## The stats bosses ignore (assumed).
const BOSS_IGNORED: Array[int] = [TemporaryStats.MOB_STUN, TemporaryStats.MOB_INDIE_SLOW]
## The Slow skills: one doesn't land again on a mob either holds (CW's skill text).
const SLOW_SKILLS: Array[int] = [2101002, 2201002]


## Puts [param skill_id]'s debuff on [param mob], hit by [param session]'s character at [param now_ms]: returns
## [regular, indie, extras, dots] for the mob stat-set message (all empty when nothing landed). The chance rolls draw
## from [param random] (the global generator when null).
static func apply(
	mob: ServerMob,
	skill_id: int,
	level: int,
	session: ClientSession,
	now_ms: int,
	random: RandomNumberGenerator = null,
) -> Array:
	var regular: Dictionary = { }
	var indie: Dictionary = { }
	var extras: Dictionary = { }
	var dots: Array = []
	var skill: SkillData = Assets.skill(skill_id)
	if skill == null:
		return [regular, indie, extras, dots]
	# A resisted (or immune) element blocks the whole debuff (P4-07).
	if DamageFormulas.get_element_rate(skill, mob.data, mob.temporary) < 1.0:
		return [regular, indie, extras, dots]
	var boss: bool = mob.data.is_boss()
	var entry: Dictionary = DEBUFFS.get(skill_id, { })
	if skill_id in SLOW_SKILLS and _is_slowed_by_slow(mob):
		entry = { }
	if skill_id == STEAL and mob.stolen:
		entry = { }
	if (
		not entry.is_empty()
		and (not entry.get("prop", false) or _roll_percent(random) < skill.get_value(level, "prop"))
	):
		var duration: int = _get_duration(skill, level, str(entry.get("duration", "time")))
		for stat_value: Array in entry["stats"]:
			var stat: int = int(stat_value[0])
			if boss and stat in BOSS_IGNORED:
				continue
			var value: int = _get_value(skill, level, stat_value[1])
			mob.temporary.set_stat(stat, value, skill_id, now_ms + duration)
			if mob.temporary.is_indie(stat):
				indie[stat] = { skill_id: [value, 0, duration] }
			else:
				regular[stat] = [value, skill_id, duration]
		if skill_id == STEAL:
			mob.stolen = true
			_steal_buff(session, skill, level, now_ms)
	if skill_id in DOT_SKILLS and not boss and _roll_percent(random) < skill.get_value(level, "prop", 100):
		var dot: Dictionary = make_dot(session.character.stats, skill, level, mob, random)
		if not dot.is_empty():
			mob.set_dot(skill_id, session, dot, now_ms)
			dots.append(
				{
					"caster_id": session.character.id,
					"skill_id": skill_id,
					"damage": dot["damage"],
					"interval_ms": dot["interval_ms"],
					"ticks": dot["ticks"],
				}
			)
	return [regular, indie, extras, dots]


## Axe Mastery's bleed (skills.md 18; buffs.md 26): on a hit with a one- or two-handed axe, its level's "prop" % sets
## a DoT of "dot" % per the bleed formula, every "dotInterval" s for "dotTime" s. Bosses take none (assumed, as for
## the other DoTs). Returns the DoT entries for the mob stat-set message (empty when nothing landed).
static func apply_bleed(
	mob: ServerMob,
	session: ClientSession,
	weapon_type: int,
	now_ms: int,
	random: RandomNumberGenerator = null,
) -> Array:
	var stats: CharacterStats = session.character.stats
	var level: int = stats.get_skill_level(AXE_MASTERY)
	var skill: SkillData = Assets.skill(AXE_MASTERY) if level > 0 else null
	if skill == null or weapon_type not in AXES or mob.data.is_boss():
		return []
	if _roll_percent(random) >= skill.get_value(level, "prop"):
		return []
	var interval: int = maxi(skill.get_value(level, "dotInterval", 1), 1)
	@warning_ignore("integer_division")
	var ticks: int = skill.get_value(level, "dotTime") / interval
	var damage: int = int(
		DamageFormulas.roll_bleed(stats, skill, level, mob.data, mob.temporary, _roll_percent(random))[0]
	)
	if damage <= 0 or ticks <= 0:
		return []
	var dot: Dictionary = { "damage": damage, "interval_ms": interval * 1000, "ticks": ticks }
	mob.set_dot(AXE_MASTERY, session, dot, now_ms)
	return [
		{
			"caster_id": session.character.id,
			"skill_id": AXE_MASTERY,
			"damage": damage,
			"interval_ms": dot["interval_ms"],
			"ticks": ticks,
		},
	]


## A DoT entry for [param skill] at [param level] on [param mob] (buffs.md 26): the damage per tick by
## [method DamageFormulas.roll_dot], interval dotInterval s, ticks dotTime / dotInterval. Empty when the mob is
## immune. The damage roll draws from [param random] (the global generator when null).
static func make_dot(
	stats: CharacterStats,
	skill: SkillData,
	level: int,
	mob: ServerMob,
	random: RandomNumberGenerator = null,
) -> Dictionary:
	var interval: int = maxi(skill.get_value(level, "dotInterval", 1), 1)
	@warning_ignore("integer_division")
	var ticks: int = skill.get_value(level, "dotTime") / interval
	var damage: int = int(
		DamageFormulas.roll_dot(stats, skill, level, mob.data, mob.temporary, _roll_percent(random))[0]
	)
	if damage <= 0 or ticks <= 0:
		return { }
	return { "damage": damage, "interval_ms": interval * 1000, "ticks": ticks }


## A percent roll (0-99) from [param random], or from the global generator when null.
static func _roll_percent(random: RandomNumberGenerator) -> int:
	return (random.randi() if random != null else randi()) % 100


## Whether one of the Slow skills already slows [param mob].
static func _is_slowed_by_slow(mob: ServerMob) -> bool:
	var slows: Dictionary = mob.temporary.indie.get(TemporaryStats.MOB_INDIE_SLOW, { })
	return SLOW_SKILLS.any(
		func(slow: int) -> bool:
			return slows.has(slow),
	)


## The value [param spec] asks for: a skill level key, "-key" negated, or a number.
static func _get_value(skill: SkillData, level: int, spec: Variant) -> int:
	if spec is String:
		var key: String = spec
		return -skill.get_value(level, key.substr(1)) if key.begins_with("-") else skill.get_value(level, key)
	return int(spec)


## How long the debuff lasts (ms): "subTime" (ms), "time_ms" (time already in ms) or "time" (seconds).
static func _get_duration(skill: SkillData, level: int, kind: String) -> int:
	match kind:
		"subTime":
			return skill.get_value(level, "subTime")
		"time_ms":
			return skill.get_value(level, "time")
	return skill.get_value(level, "time") * 1000


## Steal's IndiePAD on the thief (its level's "indiePad") for [constant STEAL_BUFF_MS].
static func _steal_buff(session: ClientSession, skill: SkillData, level: int, now_ms: int) -> void:
	var value: int = skill.get_value(level, "indiePad")
	if value == 0:
		return
	var stats: CharacterStats = session.character.stats
	stats.temporary.set_stat(TemporaryStats.INDIE_PAD, value, STEAL, now_ms + STEAL_BUFF_MS)
	session.send_to_client(
		SkillPackets.temporary_stat_set({ }, { TemporaryStats.INDIE_PAD: { STEAL: [value, 0, STEAL_BUFF_MS] } })
	)
