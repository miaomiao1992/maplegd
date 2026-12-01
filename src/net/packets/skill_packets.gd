## Skills' and buffs' messages (skills.md, buffs.md "Packets"): SP, skill use and cancel, temporary stats and
## cooldowns.
## The ops stay in [Packet], the op registry.
class_name SkillPackets
extends RefCounted


static func skill_up(skill_id: int, count: int) -> Dictionary:
	return { "op": Packet.SKILL_UP, "skill_id": skill_id, "count": count }


static func skill_changed(skills: Dictionary, exclusive: bool = false) -> Dictionary:
	return { "op": Packet.SKILL_CHANGED, "skills": skills, "exclusive": exclusive }


## [param party_mask]: a party skill's members in reach (skills.md 19: 0x80 without a party, else slots 0-5 as bits
## 5..0, the caster always set); 0 for other skills.
static func skill_use(skill_id: int, skill_level: int, x: int, y: int, party_mask: int = 0) -> Dictionary:
	return {
		"op": Packet.SKILL_USE,
		"skill_id": skill_id,
		"skill_level": skill_level,
		"x": x,
		"y": y,
		"party_mask": party_mask,
	}


static func skill_cancel(skill_id: int) -> Dictionary:
	return { "op": Packet.SKILL_CANCEL, "skill_id": skill_id }


static func buff_expired() -> Dictionary:
	return { "op": Packet.BUFF_EXPIRED }


## Temporary stats set: [param regular] stat → [n, reason, duration ms (−1 for none)], [param indie] stat →
## {reason → [value, elapsed ms, duration ms]}, [param extras] regular stat → extra value (Dark Sight's speed
## penalty).
static func temporary_stat_set(regular: Dictionary, indie: Dictionary, extras: Dictionary = { }) -> Dictionary:
	return { "op": Packet.TEMPORARY_STAT_SET, "regular": regular, "indie": indie, "extras": extras }


## Temporary stats reset: stat → the reasons removed.
static func temporary_stat_reset(stats: Dictionary) -> Dictionary:
	return { "op": Packet.TEMPORARY_STAT_RESET, "stats": stats }


static func skill_cooldown(skill_id: int, duration_ms: int) -> Dictionary:
	return { "op": Packet.SKILL_COOLDOWN, "skill_id": skill_id, "duration_ms": duration_ms }
