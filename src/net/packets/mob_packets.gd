## Mobs' messages (mob-lifecycle-cw.md): entering, leaving, control, movement, damage, HP, mob stats and the
## debug spawn, and the appear, dead and control types.
## The ops stay in [Packet], the op registry.
class_name MobPackets
extends RefCounted

## [constant Packet.MOB_ENTER_FIELD] appear types: placed or respawned normally, or summoned by a mob
## skill (its effect number, ≥ 0, is sent instead).
const APPEAR_NORMAL: int = -1
const APPEAR_REGEN: int = -2
const APPEAR_REVIVED: int = -3
## [constant Packet.MOB_LEAVE_FIELD] dead types: removed quietly, or killed (the death animation plays).
const DEAD_REMOVED: int = 0
const DEAD_KILLED: int = 1
## [constant Packet.MOB_CHANGE_CONTROLLER] levels: released, controlled, controlled and chasing the
## controller.
const CONTROL_RELEASE: int = 0
const CONTROL: int = 1
const CONTROL_CHASE: int = 2
## [constant Packet.MOB_DAMAGED] types for a friendly mob (mobs.md 16g): 2 only updates its gauge (no number, no hit
## action); anything else shows.
const DAMAGE_SHOWN: int = 1
const DAMAGE_SILENT: int = 2


## A mob enters the field: object [param mob_id] of template [param template_id] at ([param x], [param y]) on
## [param foothold_id], facing right when [param facing_right], with its home point, [param appear_type] and its
## [param option] (a revived mob's parent id; a summon's delay).
static func mob_enter_field(
	mob_id: int,
	template_id: int,
	x: int,
	y: int,
	foothold_id: int,
	facing_right: bool,
	home_x: int,
	home_y: int,
	home_foothold_id: int,
	appear_type: int,
	hp: int,
	option: int = 0,
) -> Dictionary:
	return {
		"op": Packet.MOB_ENTER_FIELD,
		"id": mob_id,
		"template_id": template_id,
		"x": x,
		"y": y,
		"foothold_id": foothold_id,
		"facing_right": facing_right,
		"home_x": home_x,
		"home_y": home_y,
		"home_foothold_id": home_foothold_id,
		"appear_type": appear_type,
		"hp": hp,
		"option": option,
	}


static func mob_leave_field(mob_id: int, dead_type: int) -> Dictionary:
	return { "op": Packet.MOB_LEAVE_FIELD, "id": mob_id, "dead_type": dead_type }


static func mob_change_controller(mob_id: int, level: int) -> Dictionary:
	return { "op": Packet.MOB_CHANGE_CONTROLLER, "id": mob_id, "level": level }


## The answer to a move: whether the mob may attack next, its MP, and a skill it should use (0 for none).
static func mob_ctrl_ack(mob_id: int, attack_allowed: bool, mp: int, skill_id: int, skill_level: int) -> Dictionary:
	return {
		"op": Packet.MOB_CTRL_ACK,
		"id": mob_id,
		"attack_allowed": attack_allowed,
		"mp": mp,
		"skill_id": skill_id,
		"skill_level": skill_level,
	}


static func debug_spawn_mob(template_id: int, x: int, y: int, foothold_id: int) -> Dictionary:
	return { "op": Packet.DEBUG_SPAWN_MOB, "template_id": template_id, "x": x, "y": y, "foothold_id": foothold_id }


## The server's damage on a mob (mobs.md 12): a negative [param damage] is a heal, shown as a blue number.
static func mob_damaged(mob_id: int, damage: int) -> Dictionary:
	return { "op": Packet.MOB_DAMAGED, "id": mob_id, "damage": damage }


## The server's damage on a friendly mob (mobs.md 16g): the damage message with its [param type]
## ([constant DAMAGE_SHOWN], [constant DAMAGE_SILENT]) and the mob's HP and max HP (> 0) for its red gauge.
static func friendly_mob_damaged(mob_id: int, type: int, damage: int, hp: int, max_hp: int) -> Dictionary:
	return { "op": Packet.MOB_DAMAGED, "id": mob_id, "type": type, "damage": damage, "hp": hp, "max_hp": max_hp }


## The friendly-mob-damaged request (mobs.md 16f): mob [param attacker_id] touches friendly mob [param victim_id],
## reported by the victim's controller [param character_id].
static func mob_hit_by_mob(attacker_id: int, character_id: int, victim_id: int) -> Dictionary:
	return {
		"op": Packet.MOB_HIT_BY_MOB,
		"attacker_id": attacker_id,
		"character_id": character_id,
		"victim_id": victim_id,
	}


## A mob skill's art played once on a mob (mobs.md 12): [param reason] = the skill id | level << 16.
static func mob_affected(mob_id: int, reason: int) -> Dictionary:
	return { "op": Packet.MOB_AFFECTED, "id": mob_id, "reason": reason }


static func mob_hp_indicator(mob_id: int, percent: int) -> Dictionary:
	return { "op": Packet.MOB_HP_INDICATOR, "id": mob_id, "percent": percent }


## A controlled mob's move: the action it carries (-1 for none), the skill entry it used (0 for none), whether
## it wants to attack next, and where it is.
static func mob_move(
	mob_id: int,
	action: int,
	skill_id: int,
	wants_attack: bool,
	x: int,
	y: int,
	foothold_id: int,
	path: Array = [],
) -> Dictionary:
	return {
		"op": Packet.MOB_MOVE,
		"id": mob_id,
		"action": action,
		"skill_id": skill_id,
		"wants_attack": wants_attack,
		"x": x,
		"y": y,
		"foothold_id": foothold_id,
		"path": path,
	}


## A controlled mob's move relayed to another client: the action it carries and the path's elements
## ([method MovePath.Element.to_array]).
static func mob_moved(mob_id: int, action: int, path: Array) -> Dictionary:
	return { "op": Packet.MOB_MOVED, "id": mob_id, "action": action, "path": path }


## Mob [param mob_id]'s stats set: as [method SkillPackets.temporary_stat_set] (durations in ms).
## [param dots]: the DoT entries set ({"caster_id", "skill_id", "damage", "interval_ms", "ticks"}; buffs.md 26).
static func mob_stat_set(
	mob_id: int,
	regular: Dictionary,
	indie: Dictionary,
	extras: Dictionary = { },
	dots: Array = [],
) -> Dictionary:
	return {
		"op": Packet.MOB_STAT_SET,
		"id": mob_id,
		"regular": regular,
		"indie": indie,
		"extras": extras,
		"dots": dots,
	}


## Mob [param mob_id]'s stats reset: stat → the reasons removed.
## [param dots]: the DoTs that ended early, as [caster id, skill id] pairs.
static func mob_stat_reset(mob_id: int, stats: Dictionary, dots: Array = []) -> Dictionary:
	return { "op": Packet.MOB_STAT_RESET, "id": mob_id, "stats": stats, "dots": dots }
