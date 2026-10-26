## A character's or a mob's temporary stats (buffs and debuffs; decomp/spec/buffs.md), kept the same way by the
## server, which sets and resets them, and by the client, which only reads them. Two kinds, by stat number:
## - indie stats (below [member first_regular]: 83 for characters, 11 for mobs): per stat, a list of reason → [value,
## end ms], summed; a new
##   entry with the same reason (a recast) replaces the old one (rule 3);
## - regular stats: one [n, r, end ms] per stat, the last set wins (rule 4).
## An end of [constant NO_END] never expires (the toggles). Which skill sets which stat is [constant SKILL_STATS]
## (decomp/spec/skills.md 50).
class_name TemporaryStats
extends RefCounted

## The stats' numbers (bits of CW's 992-bit flag; buffs.md "Data").
const INDIE_PAD: int = 1
const INDIE_MAD: int = 2
const INDIE_PDD: int = 3
const INDIE_MDD: int = 4
const INDIE_ACC: int = 5
const INDIE_EVA: int = 6
const INDIE_PADR: int = 10
const INDIE_MADR: int = 11
const INDIE_PDDR: int = 12
const INDIE_MDDR: int = 13
const INDIE_ACCR: int = 14
const INDIE_EVAR: int = 15
const INDIE_JUMP: int = 22
const INDIE_SPEED: int = 23
const FIRST_REGULAR: int = 83
const PAD: int = 84
const MAD: int = 85
const PDD: int = 86
const MDD: int = 87
const ACC: int = 88
const EVA: int = 89
const CRT: int = 90
const CRD: int = 91
const SPEED: int = 92
const JUMP: int = 93
const BOOSTER: int = 96
const MAGIC_GUARD: int = 97
const IRON_WILL: int = 98
const DARK_SIGHT: int = 99
const FINAL_ATTACK: int = 101
const INVINCIBLE: int = 103
const SOUL_ARROW: int = 104
const BLESS: int = 115
## Player diseases from mob skills 120-126 (buffs.md 9): reason = mob skill id | level << 16.
const STUN: int = 116
const POISON: int = 117
const SEAL: int = 118
const DARKNESS: int = 119
const WEAKNESS: int = 127
const CURSE: int = 128
const SLOW: int = 129
## Morph items: n = the transformation (Morph/<n>.img).
const MORPH: int = 130
## EXP coupons: n = the EXP rate in percent (150 = ×1.5).
const EXP_BUFF_RATE: int = 160
## The profession kits (BuffCraft 486-491; items.md, buffs.md): n = the crafting EXP bonus in percent.
const BUFF_CRAFT_WEAPON: int = 486
const BUFF_CRAFT_WOOD: int = 487
const BUFF_CRAFT_SMITH: int = 488
const BUFF_CRAFT_LEATHER: int = 489
const BUFF_CRAFT_TAILOR: int = 490
const BUFF_CRAFT_ARC: int = 491
## Each kit's stat (2002005 Weaponcrafting … 2002010 Arcforging Kit). The kits have no spec node: the bonus and the
## 15 minutes are the server's (their descriptions; items.md).
const KIT_STATS: Dictionary[int, int] = {
	2002005: BUFF_CRAFT_WEAPON,
	2002006: BUFF_CRAFT_WOOD,
	2002007: BUFF_CRAFT_SMITH,
	2002008: BUFF_CRAFT_LEATHER,
	2002009: BUFF_CRAFT_TAILOR,
	2002010: BUFF_CRAFT_ARC,
}
## The kit stat per profession (Smithing … Arcforge).
const PROFESSION_KIT_STATS: Array[int] = [
	BUFF_CRAFT_SMITH,
	BUFF_CRAFT_WEAPON,
	BUFF_CRAFT_TAILOR,
	BUFF_CRAFT_WOOD,
	BUFF_CRAFT_LEATHER,
	BUFF_CRAFT_ARC,
]
const KIT_BONUS: int = 10
const KIT_TIME_MS: int = 15 * 60 * 1000
## Mob skill id → the disease it gives.
const DISEASES: Dictionary[int, int] = {
	120: SEAL,
	121: DARKNESS,
	122: WEAKNESS,
	123: STUN,
	124: CURSE,
	125: POISON,
	126: SLOW,
}
## Recovery's stat (buffs.md "Not settled": Regen 131 is a guess; no client reader).
const REGEN: int = 131
const NO_END: int = -1

## What a skill sets: stat → where n comes from: a level value's name, [constant FROM_LEVEL] (the skill level) or
## [constant FROM_ONE] (1). Party buffs, boosters and the 2nd-job rows are here too, so they only need their use
## path.
const FROM_LEVEL: String = "#level"
const FROM_ONE: String = "#one"
const SKILL_STATS: Dictionary[int, Dictionary] = {
	1001: { REGEN: "x" },
	1002: { SPEED: "speed" },
	1001000: { INDIE_PDDR: "indiePddR" },
	1101002: { BOOSTER: "x" },
	1101003: { BOOSTER: "x" },
	1201002: { BOOSTER: "x" },
	1201003: { BOOSTER: "x" },
	1301002: { BOOSTER: "x" },
	1301003: { BOOSTER: "x" },
	3101001: { BOOSTER: "x" },
	3201001: { BOOSTER: "x" },
	4101000: { BOOSTER: "x" },
	4201000: { BOOSTER: "x" },
	1101004: { INDIE_PAD: "indiePad", INDIE_PDD: "indiePdd" },
	1301004: { IRON_WILL: FROM_LEVEL, INDIE_PDD: "indiePdd" },
	2001000: { MAGIC_GUARD: "x" },
	2001001: { INDIE_PDD: "indiePdd", INDIE_MDD: "indieMdd" },
	2101000: { INDIE_MAD: "indieMad" },
	2201000: { INDIE_MAD: "indieMad" },
	2301002: { INVINCIBLE: FROM_LEVEL },
	2301003: { BLESS: FROM_LEVEL },
	3001000: { INDIE_ACC: "indieAcc", INDIE_EVA: "indieEva" },
	3101003: { SOUL_ARROW: FROM_ONE },
	3201003: { SOUL_ARROW: FROM_ONE },
	4001001: { DARK_SIGHT: FROM_ONE },
	4101001: { INDIE_SPEED: "indieSpeed", INDIE_JUMP: "indieJump" },
	4201001: { INDIE_SPEED: "indieSpeed", INDIE_JUMP: "indieJump" },
}
## What a buff item's `spec` keys set (items.md "Using items" 5): key → regular stat, with the item's −id as the
## reason.
## get_expired's margin for the server's own expiry: ">" by 1 ms is "≥" (a stat lasts exactly its time).
const SERVER_EXPIRY_MARGIN_MS: int = 1
const ITEM_STATS: Dictionary[String, int] = {
	"pad": PAD,
	"mad": MAD,
	"pdd": PDD,
	"mdd": MDD,
	"acc": ACC,
	"eva": EVA,
	"crt": CRT,
	"crd": CRD,
	"speed": SPEED,
	"jump": JUMP,
	"expBuff": EXP_BUFF_RATE,
	"morph": MORPH,
	# Flat indie stats, which stack with other buffs (the GM's Blessing of Wind: indieSpeed, indieJump).
	"indiePad": INDIE_PAD,
	"indieMad": INDIE_MAD,
	"indiePdd": INDIE_PDD,
	"indieMdd": INDIE_MDD,
	"indieAcc": INDIE_ACC,
	"indieEva": INDIE_EVA,
	"indieJump": INDIE_JUMP,
	"indieSpeed": INDIE_SPEED,
}
## Mob stats (the mob's 160-bit flag; buffs.md "Mob buffs and debuffs"): the indie lists, then the regular ones.
const MOB_INDIE_PAD: int = 0
const MOB_INDIE_PADR: int = 1
const MOB_INDIE_MADR: int = 2
const MOB_INDIE_PDD: int = 3
const MOB_INDIE_PDR: int = 4
const MOB_INDIE_MDD: int = 5
const MOB_INDIE_MDR: int = 6
const MOB_INDIE_EVA: int = 7
const MOB_INDIE_SLOW: int = 8
const MOB_FIRST_REGULAR: int = 11
## The regular mob attack / defense bits a mob buff also sets, so its art shows (buffs.md 19): PAD, PDR, MAD, MDR.
const MOB_PAD: int = 12
const MOB_PDR: int = 13
const MOB_MAD: int = 14
const MOB_MDR: int = 15
## Mob Speed (n < 0 slows), Stun and Freeze (buffs.md, mob bits 18, 20, 21).
const MOB_SPEED: int = 18
const MOB_STUN: int = 20
const MOB_FREEZE: int = 21
## Weapon Immunity (mob skill 140; combat.md "Physical immunity"): every physical line deals PImmuneDamage.
const MOB_PIMMUNE: int = 27
const MOB_DISORDER: int = 83
## What a skill's hit sets on the mobs it hits (skills.md 50, mob debuffs): stat → its source as in
## [constant SKILL_STATS], a leading "-" negating a level value.
const MOB_SKILL_STATS: Dictionary[int, Dictionary] = {
	4001000: { MOB_DISORDER: FROM_ONE, MOB_INDIE_PAD: "-x", MOB_INDIE_PDD: "-y" },
}
## The toggles: no time, never asked to expire (skills.md 13; buffs.md 12).
const TOGGLES: Array[int] = [2001000, 4001001]
const DARK_SIGHT_SKILL: int = 4001001

## Stats below this number are indie lists.
var first_regular: int = FIRST_REGULAR
## Indie stats: stat → {reason → [value, end ms]}.
var indie: Dictionary[int, Dictionary] = { }
## Regular stats: stat → [n, r, end ms].
var regular: Dictionary[int, Array] = { }
## Extra values some regular stats carry (Dark Sight: its speed penalty).
var extras: Dictionary[int, int] = { }


## Temporary stats of a mob (their own numbering).
static func for_mob() -> TemporaryStats:
	var stats := TemporaryStats.new()
	stats.first_regular = MOB_FIRST_REGULAR
	return stats


func is_indie(stat: int) -> bool:
	return stat < first_regular


## Whether [param skill_id] sets temporary stats on its user.
static func is_buff_skill(skill_id: int) -> bool:
	return SKILL_STATS.has(skill_id)


## The stats a buff item sets: stat → n (empty for an item without a "time" or stat keys).
static func get_item_values(item: ItemData) -> Dictionary[int, int]:
	var values: Dictionary[int, int] = { }
	if KIT_STATS.has(item.id):
		values[KIT_STATS[item.id]] = KIT_BONUS
		return values
	if int(item.spec.get("time", 0)) <= 0:
		return values
	for key: String in ITEM_STATS:
		if int(item.spec.get(key, 0)) != 0:
			values[ITEM_STATS[key]] = int(item.spec[key])
	return values


## How long a buff item's stats last (ms): its "time", or a profession kit's 15 minutes.
static func get_item_duration(item: ItemData) -> int:
	return KIT_TIME_MS if KIT_STATS.has(item.id) else int(item.spec.get("time", 0))


## The stats [param skill] sets at [param level] (from [param table], the user's by default): stat → n.
static func get_skill_values(
	skill: SkillData,
	level: int,
	table: Dictionary[int, Dictionary] = SKILL_STATS,
) -> Dictionary[int, int]:
	var values: Dictionary[int, int] = { }
	for stat: int in table.get(skill.id, { }):
		var source: String = table[skill.id][stat]
		match source:
			FROM_LEVEL:
				values[stat] = level
			FROM_ONE:
				values[stat] = 1
			_:
				var negative: bool = source.begins_with("-")
				var value: int = skill.get_value(level, source.trim_prefix("-"))
				values[stat] = -value if negative else value
	return values


## Sets [param stat] to [param value] for [param reason] (a skill id) until [param end_ms].
## [param extra] is the regular stat's extra value (kept only when not 0).
func set_stat(stat: int, value: int, reason: int, end_ms: int, extra: int = 0) -> void:
	if is_indie(stat):
		indie.get_or_add(stat, { })[reason] = [value, end_ms]
		return
	regular[stat] = [value, reason, end_ms]
	if extra != 0:
		extras[stat] = extra
	else:
		extras.erase(stat)


## Removes [param stat]'s entry for [param reason] (a regular stat only when it holds that reason). True when one
## was removed.
func reset_stat(stat: int, reason: int) -> bool:
	if is_indie(stat):
		var entries: Dictionary = indie.get(stat, { })
		if not entries.erase(reason):
			return false
		if entries.is_empty():
			indie.erase(stat)
		return true
	if not regular.has(stat) or int(regular[stat][1]) != reason:
		return false
	regular.erase(stat)
	extras.erase(stat)
	return true


func clear() -> void:
	indie.clear()
	regular.clear()
	extras.clear()


## The regular stat's n (0 when unset).
func get_n(stat: int) -> int:
	return int(regular[stat][0]) if regular.has(stat) else 0


## The regular stat's reason (0 when unset).
func get_reason(stat: int) -> int:
	return int(regular[stat][1]) if regular.has(stat) else 0


func has_stat(stat: int) -> bool:
	return regular.has(stat) or indie.has(stat)


## The indie stat's values summed over its reasons.
func get_indie_sum(stat: int) -> int:
	var total: int = 0
	for entry: Array in indie.get(stat, { }).values():
		total += int(entry[0])
	return total


## Every [stat, reason] whose time is up at [param now_ms] (within [param margin_ms] of its end).
## The server passes [constant SERVER_EXPIRY_MARGIN_MS]: a stat ends at its end time exactly (now − end ≥ 0), where
## the client flags only past it (now − end > −100; buffs.md 12).
func get_expired(now_ms: int, margin_ms: int = 0) -> Array[Array]:
	var expired: Array[Array] = []
	for stat: int in indie:
		for reason: int in indie[stat]:
			var end: int = int(indie[stat][reason][1])
			if end != NO_END and now_ms - end > -margin_ms:
				expired.append([stat, reason])
	for stat: int in regular:
		var end: int = int(regular[stat][2])
		if end != NO_END and now_ms - end > -margin_ms:
			expired.append([stat, int(regular[stat][1])])
	return expired


## Each reason (skill id) with the latest end among its stats ([constant NO_END] when one never ends), in the
## order they were set.
func get_reasons() -> Dictionary[int, int]:
	var reasons: Dictionary[int, int] = { }
	for stat: int in regular:
		_note_end(reasons, int(regular[stat][1]), int(regular[stat][2]))
	for stat: int in indie:
		for reason: int in indie[stat]:
			_note_end(reasons, reason, int(indie[stat][reason][1]))
	return reasons


static func _note_end(reasons: Dictionary[int, int], reason: int, end: int) -> void:
	var known: int = reasons.get(reason, end)
	reasons[reason] = NO_END if end == NO_END or known == NO_END else maxi(known, end)


## Every stat [param reason] holds.
func get_stats_of(reason: int) -> Array[int]:
	var stats: Array[int] = []
	for stat: int in regular:
		if int(regular[stat][1]) == reason:
			stats.append(stat)
	for stat: int in indie:
		if indie[stat].has(reason):
			stats.append(stat)
	return stats


## The combat total of a stat (buffs.md rule 1): b = base + regular n, then (int)(b × Σ percent / 100.0 + b) + Σ flat,
## in CW's order (45 at 40 % is 63, not 62).
func get_total(base: int, regular_stat: int, indie_flat: int, indie_percent: int = -1) -> int:
	var percent: int = get_indie_sum(indie_percent) if indie_percent >= 0 else 0
	var with_n: int = base + get_n(regular_stat)
	return int(with_n * percent / 100.0 + with_n) + get_indie_sum(indie_flat)
