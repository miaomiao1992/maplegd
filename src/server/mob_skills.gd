## The server's half of the mob skills a mob uses on itself and its kind (buffs.md 10, 19; combat.md "Physical
## immunity"): the attack / defense buffs 160-167 (the mob % indie lists, x %), Weapon Immunity 140 (PImmune) and the
## heal 114. Area skills reach the mobs in the level's lt / rb box, mirrored by the caster's facing. The reason is
## the skill id | level << 16; a buff also sets its regular bit with that reason, since only regular stats (and
## IndieSlow) draw a mob's art (buffs.md 19). A heal shows as a negative damage (the blue number) and the level's
## once-art through the affected message (mobs.md 12). Assumed ([V]): the area versions include the caster, and
## the heal gives x + rand(0..y) HP (Cosmic).
class_name MobSkills
extends RefCounted

## A buff's indie % stat → the regular bit set beside it for the art.
const ART_BITS: Dictionary[int, int] = {
	TemporaryStats.MOB_INDIE_PADR: TemporaryStats.MOB_PAD,
	TemporaryStats.MOB_INDIE_PDR: TemporaryStats.MOB_PDR,
	TemporaryStats.MOB_INDIE_MADR: TemporaryStats.MOB_MAD,
	TemporaryStats.MOB_INDIE_MDR: TemporaryStats.MOB_MDR,
}
## Buff skill → the mob stat it sets; the area versions are listed in [constant AREA_SKILLS].
const BUFF_STATS: Dictionary[int, int] = {
	160: TemporaryStats.MOB_INDIE_PADR,
	164: TemporaryStats.MOB_INDIE_PADR,
	161: TemporaryStats.MOB_INDIE_PDR,
	165: TemporaryStats.MOB_INDIE_PDR,
	162: TemporaryStats.MOB_INDIE_MADR,
	166: TemporaryStats.MOB_INDIE_MADR,
	163: TemporaryStats.MOB_INDIE_MDR,
	167: TemporaryStats.MOB_INDIE_MDR,
	140: TemporaryStats.MOB_PIMMUNE,
}
## The skills that reach every mob in their box rather than the caster alone.
const AREA_SKILLS: Array[int] = [114, 164, 165, 166, 167]
const HEAL: int = 114


## Whether the server carries out mob skill [param skill_id] here.
static func handles(skill_id: int) -> bool:
	return BUFF_STATS.has(skill_id) or skill_id == HEAL


## The mob reason a mob skill's stat carries: its id | level << 16.
static func get_reason(skill: MobSkillData) -> int:
	return skill.skill_id | (skill.level << 16)


## The mobs [param skill] reaches when [param caster] uses it, out of [param mobs].
static func get_targets(caster: ServerMob, skill: MobSkillData, mobs: Array) -> Array[ServerMob]:
	var targets: Array[ServerMob] = [caster]
	if not skill.skill_id in AREA_SKILLS or not skill.has_area:
		return targets
	var area: Rect2i = skill.area
	if caster.facing_right:
		area = Rect2i(-area.end.x, area.position.y, area.size.x, area.size.y)
	area.position += Vector2i(caster.x, caster.y)
	for mob: ServerMob in mobs:
		if mob != caster and mob.hp > 0 and area.has_point(Vector2i(mob.x, mob.y)):
			targets.append(mob)
	return targets


## Puts buff [param skill]'s stat on [param mob] at [param now_ms]: returns [regular, indie] for the stat-set
## message.
static func apply_buff(mob: ServerMob, skill: MobSkillData, now_ms: int) -> Array:
	var stat: int = BUFF_STATS[skill.skill_id]
	var reason: int = get_reason(skill)
	var duration: int = skill.time * 1000
	mob.temporary.set_stat(stat, skill.x, reason, now_ms + duration)
	if not mob.temporary.is_indie(stat):
		return [{ stat: [skill.x, reason, duration] }, { }]
	var bit: int = ART_BITS[stat]
	mob.temporary.set_stat(bit, skill.x, reason, now_ms + duration)
	return [{ bit: [skill.x, reason, duration] }, { stat: { reason: [skill.x, 0, duration] } }]


## Heals [param mob] by heal [param skill]'s amount (x + rand(0..y), up to its max HP); returns the rolled amount,
## which the blue number shows even when the HP was already full (Cosmic-style; P4-18).
static func heal(mob: ServerMob, skill: MobSkillData) -> int:
	var amount: int = skill.x + (randi() % (skill.y + 1) if skill.y > 0 else 0)
	mob.hp = mini(mob.hp + amount, mob.max_hp)
	return amount
