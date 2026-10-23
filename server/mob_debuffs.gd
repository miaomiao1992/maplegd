## What the player's skills do to the mobs they hit (decomp/spec/skills.md 50 "Mob debuffs"; buffs.md 17-27): the
## server's half. Each entry lists the mob stats a skill sets and their values (a skill level key, "-key" negated,
## or a number); "prop" skills land only when the level's prop passes; stuns last `subTime` ms (Steal) or `time`
## (Thunder Bolt's 2000 is already in ms), the rest `time` s. DoT skills fill the mob's DoT list (bit 94; buffs.md
## 26) and the server deals their ticks. Assumed (M): bosses take only the stat cuts (no stun, slow or DoT).
class_name MobDebuffs
extends RefCounted

## skill id → {"stats": [[mob stat, value]], "prop": rolls prop, "duration": "time" / "time_ms" / "subTime"}.
const DEBUFFS: Dictionary = {
	1201004: {"stats": [[TemporaryStats.MOB_INDIE_SLOW, "speed"], [TemporaryStats.MOB_INDIE_PDD, "x"]]},
	2101002: {"stats": [[TemporaryStats.MOB_INDIE_SLOW, "speed"], [TemporaryStats.MOB_INDIE_EVA, "-x"]]},
	2201002: {"stats": [[TemporaryStats.MOB_INDIE_SLOW, "speed"], [TemporaryStats.MOB_INDIE_EVA, "-x"]]},
	2201003: {"stats": [[TemporaryStats.MOB_INDIE_SLOW, "speed"]]},
	2201004: {"stats": [[TemporaryStats.MOB_STUN, 1]], "prop": true, "duration": "time_ms"},
	3101005: {"stats": [[TemporaryStats.MOB_STUN, 1]], "prop": true},
	4201002: {"stats": [[TemporaryStats.MOB_STUN, 1]], "prop": true, "duration": "subTime"},
	3100001: {"stats": [[TemporaryStats.MOB_INDIE_SLOW, "speed"]], "prop": true},
	3200001: {"stats": [[TemporaryStats.MOB_INDIE_SLOW, "speed"]], "prop": true},
}
## Skills whose hits set a DoT (Fire Arrow, Poison Breath's cloud).
const DOT_SKILLS: Array[int] = [2101003, 2101005]
## Amazon's Judgement (Hunter, Crossbowman): a passive slow on the bowman's hits.
const ON_HIT_PASSIVES: Array[int] = [3100001, 3200001]
## Steal's IndiePAD on the thief, for this long (buffs.md 27).
const STEAL: int = 4201002
const STEAL_BUFF_MS: int = 60000
## The DoT formula's INT divisor and per-level-gap reduction (combat.md "DoT and bleed").
const DOT_INT_DIVISOR: float = 125.0
const DOT_GAP_RATE: float = 0.05
## The stats bosses ignore (assumed).
const BOSS_IGNORED: Array[int] = [TemporaryStats.MOB_STUN, TemporaryStats.MOB_INDIE_SLOW]


## Puts [param skill_id]'s debuff on [param mob], hit by [param session]'s character at [param now_ms]: returns
## [regular, indie, extras, dots] for the mob stat-set message (all empty when nothing landed).
static func apply(mob: ServerMob, skill_id: int, level: int, session: ClientSession, now_ms: int) -> Array:
	var regular: Dictionary = {}
	var indie: Dictionary = {}
	var extras: Dictionary = {}
	var dots: Array = []
	var skill: SkillData = Assets.skill(skill_id)
	if skill == null:
		return [regular, indie, extras, dots]
	var boss: bool = int(mob.data.get_info("boss", 0)) != 0
	var entry: Dictionary = DEBUFFS.get(skill_id, {})
	if not entry.is_empty() and (not entry.get("prop", false) or randi() % 100 < skill.get_value(level, "prop")):
		var duration: int = _get_duration(skill, level, str(entry.get("duration", "time")))
		for stat_value: Array in entry["stats"]:
			var stat: int = int(stat_value[0])
			if boss and stat in BOSS_IGNORED:
				continue
			var value: int = _get_value(skill, level, stat_value[1])
			mob.temporary.set_stat(stat, value, skill_id, now_ms + duration)
			if mob.temporary.is_indie(stat):
				indie[stat] = {skill_id: [value, 0, duration]}
			else:
				regular[stat] = [value, skill_id, duration]
		if skill_id == STEAL and not regular.is_empty():
			_steal_buff(session, skill, level, now_ms)
	if skill_id in DOT_SKILLS and not boss:
		var dot: Dictionary = make_dot(session.character.stats, skill, level, mob)
		if not dot.is_empty():
			mob.set_dot(skill_id, session, dot, now_ms)
			dots.append({"skill_id": skill_id, "damage": dot["damage"], "interval_ms": dot["interval_ms"],
					"ticks": dot["ticks"]})
	return [regular, indie, extras, dots]


## A DoT entry for [param skill] at [param level] on [param mob] (combat.md "DoT and bleed"; buffs.md 26): the damage
## per tick dot / 100 × MAD × (INT / 125 + 1) × the element rate, ÷ (1 + 0.05 · level gap) when the mob is
## higher, a crit roll, 1-99,999; interval dotInterval s, ticks dotTime / dotInterval. Empty when the mob is immune.
static func make_dot(stats: CharacterStats, skill: SkillData, level: int, mob: ServerMob) -> Dictionary:
	var rate: float = DamageFormulas.get_element_rate(skill, mob.data, mob.temporary)
	var interval: int = maxi(skill.get_value(level, "dotInterval", 1), 1)
	@warning_ignore("integer_division")
	var ticks: int = skill.get_value(level, "dotTime") / interval
	if rate <= 0.0 or ticks <= 0:
		return {}
	var damage: float = skill.get_value(level, "dot") / 100.0 * stats.magic_attack \
			* (stats.total_intelligence / DOT_INT_DIVISOR + 1.0) * rate
	var gap: int = int(mob.data.get_info("level", 0)) - stats.level
	if gap > 0:
		damage /= 1.0 + DOT_GAP_RATE * gap
	if stats.critical_rate > 0 and randi() % 100 < stats.critical_rate:
		damage *= (stats.critical_damage + 100.0) / 100.0
	return {"damage": clampi(int(damage), 1, DamageFormulas.MAX_DAMAGE), "interval_ms": interval * 1000,
			"ticks": ticks}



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
	session.send_to_client(Packet.temporary_stat_set({}, {TemporaryStats.INDIE_PAD: {STEAL: [value, 0,
			STEAL_BUFF_MS]}}))
