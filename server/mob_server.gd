## Stands in for the game server's side of a mob controlled by the local client, following the Cosmic server
## (MoveLifeHandler, Monster): it answers every move with whether the mob may attack next (its controller has
## aggro), its MP and possibly a skill to use, charges attacks and skills their MP, keeps skill cooldowns and
## carries out what skills do (summons, after the skill's animation).
class_name MobServer
extends RefCounted

## Most mobs on a map before summon skills stop working (Cosmic MobSkill.summonMonsters).
const MAX_MAP_MOBS: int = 80

## A summon to carry out at [member time_ms].
class Summon:
	var time_ms: int = 0
	var skill: MobSkillData


var data: MobData
var mp: int = 0
## The controlling character has aggro (attacked it, or it attacks on sight).
var aggro: bool = false
## Mobs this one summoned that are still in the field.
var summoned: Array[Node] = []
## Summons waiting for the skill animation to end.
var pending_summons: Array[Summon] = []
## The mob's HP, and in percent of its max HP (HP-gated skills use it; tests may lower it).
var hp: int = 0
var hp_percent: int = 100

## Ready time of each skill on cooldown, by "<id>_<level>".
var _cooldowns: Dictionary = {}


func _init(mob_data: MobData) -> void:
	data = mob_data
	mp = int(data.get_info("maxMP", 0))
	hp = maxi(int(data.get_info("maxHP", 1)), 1)


## Takes [param damage] from the controlling character (Cosmic Monster.damage); returns true when it kills the
## mob.
func damage(amount: int) -> bool:
	var max_hp: int = maxi(int(data.get_info("maxHP", 1)), 1)
	hp = maxi(hp - maxi(amount, 0), 0)
	@warning_ignore("integer_division")
	hp_percent = hp * 100 / max_hp
	return hp == 0


## Handles a move the mob's controller sent (MoveLifeHandler) at [param now_ms]: [param action] is the action
## it carries (-1 for plain movement), [param used_skill] the skill entry when it is a skill action, and
## [param wants_attack] whether the client asked to attack next. Returns the answer:
## {"attack_allowed": bool, "mp": int, "skill": MobSkillData or null}.
func handle_move(action: int, used_skill: MobSkillEntry, wants_attack: bool, now_ms: int) -> Dictionary:
	var is_skill: bool = action >= 21
	if is_skill and used_skill != null:
		var skill: MobSkillData = Assets.mob_skill(used_skill.skill_id, used_skill.level)
		if skill != null and _can_use(skill, now_ms):
			_use(skill, now_ms)
			_apply(skill, used_skill, now_ms)
	elif action >= MobAttacks.ATTACK_ACTION:
		var index: int = action - MobAttacks.ATTACK_ACTION
		if index < data.attacks.size() and mp >= data.attacks[index].mp_cost:
			mp -= data.attacks[index].mp_cost
	var offer: MobSkillData = null
	if not (is_skill or wants_attack) and not data.skills.is_empty():
		var entry: MobSkillEntry = data.skills[randi() % data.skills.size()]
		var candidate: MobSkillData = Assets.mob_skill(entry.skill_id, entry.level)
		if candidate != null and _can_use(candidate, now_ms) and candidate.hp >= hp_percent \
				and mp >= candidate.mp_cost:
			offer = candidate
	return {"attack_allowed": aggro, "mp": mp, "skill": offer}


## Returns the summon skills due at [param now_ms], removing them.
func take_due_summons(now_ms: int) -> Array[MobSkillData]:
	var due: Array[MobSkillData] = []
	for summon: Summon in pending_summons.duplicate():
		if now_ms - summon.time_ms >= 0:
			pending_summons.erase(summon)
			due.append(summon.skill)
	return due


## How many of [param skill]'s summons may still appear (Monster.countAvailableMobSummons).
func available_summons(skill: MobSkillData, mobs_on_map: int) -> int:
	if mobs_on_map >= MAX_MAP_MOBS:
		return 0
	summoned = summoned.filter(func(mob: Node) -> bool: return is_instance_valid(mob) and mob.is_inside_tree())
	return mini(skill.summons.size(), maxi(skill.limit - summoned.size(), 0))


func _can_use(skill: MobSkillData, now_ms: int) -> bool:
	var key: String = "%d_%d" % [skill.skill_id, skill.level]
	if _cooldowns.has(key) and now_ms - int(_cooldowns[key]) < 0:
		return false
	return mp >= skill.mp_cost


func _use(skill: MobSkillData, now_ms: int) -> void:
	mp -= skill.mp_cost
	_cooldowns["%d_%d" % [skill.skill_id, skill.level]] = now_ms + skill.interval * 1000


## Carries out a used skill; effects wait for the skill's animation (MobSkill.applyDelayedEffect).
func _apply(skill: MobSkillData, entry: MobSkillEntry, now_ms: int) -> void:
	if skill.skill_id == MobSkillData.Kind.SUMMON:
		var summon := Summon.new()
		summon.time_ms = now_ms + data.get_action_duration(StringName("skill%d" % entry.action))
		summon.skill = skill
		pending_summons.append(summon)

