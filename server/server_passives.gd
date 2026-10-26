## The server's passive effects (decomp/spec/skills.md 18, characters.md "Regeneration" 7): Critical Recovery heals
## on a critical line the client reports, Nimble Recovery on an avoided hit. Each rolls its "prop" %, heals "x" %
## of max HP and "y" % of max MP, and can't heal again for its cooltime (30 s, a silent timer). The client only sees
## the stat change and the heal number.
class_name ServerPassives
extends RefCounted

const CRITICAL_RECOVERY: int = 4100002
const NIMBLE_RECOVERY: int = 4200001


## A critical line landed (attack line flag).
static func on_critical(server: GameServer, session: ClientSession) -> void:
	_recover(server, session, CRITICAL_RECOVERY)


## A hit was avoided (UserHit result 2).
static func on_avoid(server: GameServer, session: ClientSession) -> void:
	_recover(server, session, NIMBLE_RECOVERY)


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
