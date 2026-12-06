## The server's passive effects (decomp/spec/skills.md 18, characters.md "Regeneration" 7; none has a client
## reader): Critical Recovery heals on a critical line the client reports, Nimble Recovery on an avoided hit. Each
## rolls its "prop" %, heals "x" % of max HP and "y" % of max MP, and can't heal again for its cooltime (30 s, a
## silent timer). The client only sees the stat change and the heal number. Also the HP absorbs, MP Eater and Claw
## Mastery's star retrieve, from CW's skill text.
class_name ServerPassives
extends RefCounted

const CRITICAL_RECOVERY: int = 4100002
const NIMBLE_RECOVERY: int = 4200001
## Drain (Assassin): its "prop" % absorbs "x" % of the damage dealt as HP, at most a quarter of the thief's max HP
## and the mob's max HP (CW's skill text).
const DRAIN: int = 4101002
## Final Attack: Spear / Polearm (Spearman) absorb "x" % of their damage the same way, at most 15 % of max HP
## (skills.md 36: the v1.1.0 description lowered the cap from 25 % with no data key changing, so it is the
## server's). Their "prop" is the proc that arms the skill (skills.md 40), not the absorb's own chance, so the
## absorb always lands.
const FINAL_ATTACK_SPEAR: int = 1301000
const FINAL_ATTACK_POLEARM: int = 1301001
## The skills that absorb HP from the damage they deal: id → [the most of max HP one absorb may take, as a
## percent, whether the skill's "prop" rolls the absorb].
const HP_ABSORBERS: Dictionary[int, Array] = {
	DRAIN: [25, true],
	FINAL_ATTACK_SPEAR: [15, false],
	FINAL_ATTACK_POLEARM: [15, false],
}
## MP Eater (all three 2nd-job mages): on a magic attack, "prop" % per mob hit to take "x" % of the mob's max MP
## (no more than it has; none at 0), then a "cooltime" (5 s) lockout (CW's skill text).
const MP_EATERS: Array[int] = [2100000, 2200000, 2300000]
## Claw Mastery (Assassin): its "prop" % gives back the throwing stars a claw shot used (CW's skill text).
const CLAW_MASTERY: int = 4100000
const THROWING_STAR_PREFIX: int = 207


## A critical line landed (attack line flag).
static func on_critical(server: GameServer, session: ClientSession) -> void:
	_recover(server, session, CRITICAL_RECOVERY)


## A hit was avoided (UserHit result 2).
static func on_avoid(server: GameServer, session: ClientSession) -> void:
	_recover(server, session, NIMBLE_RECOVERY)


## Whether [param skill_id] absorbs HP from the damage it deals.
static func absorbs_hp(skill_id: int) -> bool:
	return HP_ABSORBERS.has(skill_id)


## [param skill_id] at [param level] landed [param dealt] damage on a mob of [param mob_max_hp]: it absorbs
## "x" % of that as HP, at most its share of max HP and never more than the mob's max HP, shown with the heal
## number. Assumed (M): one absorb per mob hit, on the damage that mob took.
static func on_absorb(
	server: GameServer,
	session: ClientSession,
	skill_id: int,
	level: int,
	dealt: int,
	mob_max_hp: int,
) -> void:
	var skill: SkillData = Assets.skill(skill_id) if absorbs_hp(skill_id) else null
	var character: ServerCharacter = session.character
	if skill == null or level <= 0 or dealt <= 0 or character.stats.hp <= 0:
		return
	var absorber: Array = HP_ABSORBERS[skill_id]
	if bool(absorber[1]) and server.random.randi_range(0, 99) >= skill.get_value(level, "prop"):
		return
	var max_hp: int = character.get_max_hp()
	@warning_ignore("integer_division")
	var absorbed: int = mini(dealt * skill.get_value(level, "x") / 100, max_hp * int(absorber[0]) / 100)
	absorbed = mini(mini(absorbed, mob_max_hp), max_hp - character.stats.hp)
	if absorbed <= 0:
		return
	character.stats.hp += absorbed
	session.send_to_client(UserEffectPackets.user_effect_heal(absorbed))
	session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(["hp"])))


## A magic attack hit [param mob]: the mage's MP Eater rolls to take the mob's MP, shown with the skill's effect on
## the mage (for the others too). Returns whether it did. Assumed (M): the effect is the skill's "effect" art.
static func on_magic_hit(server: GameServer, session: ClientSession, mob: ServerMob) -> bool:
	var character: ServerCharacter = session.character
	var stats: CharacterStats = character.stats
	for skill_id: int in MP_EATERS:
		var level: int = stats.get_skill_level(skill_id)
		var skill: SkillData = Assets.skill(skill_id) if level > 0 else null
		if skill == null:
			continue
		if mob.mp <= 0 or stats.hp <= 0 or server.now_ms < int(character.recovery_until_ms.get(skill_id, 0)):
			return false
		if server.random.randi_range(0, 99) >= skill.get_value(level, "prop"):
			return false
		@warning_ignore("integer_division")
		var taken: int = mini(int(mob.data.get_info("maxMP", 0)) * skill.get_value(level, "x") / 100, mob.mp)
		if taken <= 0:
			return false
		mob.mp -= taken
		character.recovery_until_ms[skill_id] = server.now_ms + skill.get_value(level, "cooltimeMS")
		stats.mp = mini(stats.mp + taken, character.get_max_mp())
		session.send_to_client(UserEffectPackets.user_effect_skill_use(skill_id, level))
		session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(["mp"])))
		return true
	return false


## Whether Claw Mastery gives back the stars of a shot with [param weapon_type] using [param item_id] (a throwing
## star, 207xxxx). Assumed (M): one roll per shot, the whole count back.
static func retrieves_stars(server: GameServer, stats: CharacterStats, weapon_type: int, item_id: int) -> bool:
	@warning_ignore("integer_division")
	if weapon_type != WeaponAttack.WeaponType.CLAW or item_id / 10000 != THROWING_STAR_PREFIX:
		return false
	var level: int = stats.get_skill_level(CLAW_MASTERY)
	var skill: SkillData = Assets.skill(CLAW_MASTERY) if level > 0 else null
	return skill != null and server.random.randi_range(0, 99) < skill.get_value(level, "prop")


static func _recover(server: GameServer, session: ClientSession, skill_id: int) -> void:
	var character: ServerCharacter = session.character
	var stats: CharacterStats = character.stats
	var level: int = stats.get_skill_level(skill_id)
	var skill: SkillData = Assets.skill(skill_id) if level > 0 else null
	if skill == null or stats.hp <= 0 or server.now_ms < int(character.recovery_until_ms.get(skill_id, 0)):
		return
	if server.random.randi_range(0, 99) >= skill.get_value(level, "prop"):
		return
	character.recovery_until_ms[skill_id] = server.now_ms + skill.get_value(level, "cooltimeMS")
	var max_hp: int = character.get_max_hp()
	var max_mp: int = character.get_max_mp()
	@warning_ignore("integer_division")
	var healed: int = mini(max_hp * skill.get_value(level, "x") / 100, max_hp - stats.hp)
	stats.hp += maxi(healed, 0)
	@warning_ignore("integer_division")
	stats.mp = mini(stats.mp + max_mp * skill.get_value(level, "y") / 100, max_mp)
	if healed > 0:
		session.send_to_client(UserEffectPackets.user_effect_heal(healed))
	session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(["hp", "mp"])))
