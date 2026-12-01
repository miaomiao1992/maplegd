## The server's side of a mob in a field: its template, HP and MP, the client controlling it, whether that client
## has aggro, the damage each character dealt (for EXP), skill cooldowns and summons. The move handling and the
## skills follow the Cosmic server (MoveLifeHandler, Monster, MobSkill), as the offline stand-in before it did.
class_name ServerMob
extends RefCounted

## Most mobs on a map before summon skills stop working (Cosmic MobSkill.summonMonsters).
const MAX_MAP_MOBS: int = 80


## A skill effect (a summon, a buff, a heal) to carry out at [member time_ms].
class DelayedEffect:
	var time_ms: int = 0
	var skill: MobSkillData


## The mob's object id in its field.
var id: int = 0
var data: MobData
## The spawn point it came from (an index into its field's points), or -1 (summoned).
var spawn_point: int = -1
## Where its controller last reported it.
var x: int = 0
var y: int = 0
var foothold_id: int = 0
## Whether it spawned facing right.
var facing_right: bool = false
## How it appeared ([constant MobPackets.APPEAR_NORMAL] …) and the appear option (a revived mob's parent id).
var appear_type: int = MobPackets.APPEAR_NORMAL
var appear_option: int = 0
var hp: int = 0
var max_hp: int = 1
var mp: int = 0
## The session controlling it (moves it and answers for it), or null.
var controller: ClientSession
## The controller has aggro (attacked it, or it attacks on sight).
var aggro: bool = false
## Damage dealt to it, by character id.
var damage_by: Dictionary[int, int] = { }
## Buffs and debuffs on the mob (decomp/spec/buffs.md "Mob buffs and debuffs").
var temporary := TemporaryStats.for_mob()
## Ids of the mobs it summoned that are still in the field.
var summoned: Array[int] = []
## Skill effects (summons, buffs, heals) waiting for the skill animation to end.
var pending_effects: Array[DelayedEffect] = []

## Ready time of each skill on cooldown, by "<id>_<level>".
var _cooldowns: Dictionary = { }
## When the mob next regains its "hpRecovery" / "mpRecovery".
var _next_regen_ms: int = -1
## When (server ms) a mob with "removeAfter" leaves on its own (mobs.md Data; −1 for never).
var remove_at_ms: int = -1
## A thief's Steal landed on this mob: it doesn't land again (CW's skill text).
var stolen: bool = false
## The DoT list (bit 94; buffs.md 26), one entry per caster and skill: Vector2i(caster character id, skill id) →
## {"session", "damage", "interval_ms", "ticks", "next_ms"}.
var dots: Dictionary[Vector2i, Dictionary] = { }


func _init(object_id: int, mob_data: MobData) -> void:
	id = object_id
	data = mob_data
	max_hp = maxi(int(data.get_info("maxHP", 1)), 1)
	hp = max_hp
	mp = int(data.get_info("maxMP", 0))


## Sets (or replaces) [param session]'s character's DoT of [param skill_id]: [param dot] holds its "damage",
## "interval_ms" and "ticks"; the first tick comes one interval after [param now_ms]. Another caster's DoT of the
## same skill runs beside it.
func set_dot(skill_id: int, session: ClientSession, dot: Dictionary, now_ms: int) -> void:
	var entry: Dictionary = dot.duplicate()
	entry["session"] = session
	entry["next_ms"] = now_ms + int(dot["interval_ms"])
	dots[Vector2i(session.character.id, skill_id)] = entry


## Regains the template's "hpRecovery" HP and "mpRecovery" MP every [param interval_ms] from [param now_ms] on
## (a server rule CW doesn't publish; [constant ServerField.REGEN_INTERVAL_MS] is assumed). Returns true when it
## regained any.
func regenerate(now_ms: int, interval_ms: int) -> bool:
	if _next_regen_ms < 0:
		_next_regen_ms = now_ms + interval_ms
		return false
	if now_ms - _next_regen_ms < 0 or hp <= 0:
		return false
	_next_regen_ms = now_ms + interval_ms
	var max_mp: int = int(data.get_info("maxMP", 0))
	var old_hp: int = hp
	var old_mp: int = mp
	hp = mini(hp + int(data.get_info("hpRecovery", 0)), max_hp)
	mp = mini(mp + int(data.get_info("mpRecovery", 0)), max_mp)
	return hp != old_hp or mp != old_mp


## The mob's HP in percent of its max HP (HP-gated skills and the HP indicator use it).
func get_hp_percent() -> int:
	@warning_ignore("integer_division")
	return hp * 100 / max_hp


## True for a template that attacks on sight ("firstAttack").
func attacks_first() -> bool:
	return int(data.get_info("firstAttack", 0)) != 0


## Takes [param amount] from [param character_id] (Cosmic Monster.damage); returns true when it kills the mob.
func damage(amount: int, character_id: int) -> bool:
	if hp <= 0:
		return false
	var dealt: int = mini(maxi(amount, 0), hp)
	hp -= dealt
	damage_by[character_id] = damage_by.get(character_id, 0) + dealt
	return hp == 0


## Handles a move the mob's controller sent (MoveLifeHandler) at [param now_ms]: [param action] is the action
## it carries (-1 for plain movement), [param skill_id] the skill it used when it is a skill action, and
## [param wants_attack] whether the client asked to attack next. Returns the answer:
## {"attack_allowed": bool, "mp": int, "skill": MobSkillData or null}.
func handle_move(action: int, skill_id: int, wants_attack: bool, now_ms: int) -> Dictionary:
	var is_skill: bool = action >= MobData.SKILL_ACTION
	var used_skill: MobSkillData = null
	var used: MobSkillEntry = _find_skill_entry(skill_id) if is_skill else null
	if used != null:
		var skill: MobSkillData = Assets.mob_skill(used.skill_id, used.level)
		if skill != null and _can_use(skill, now_ms):
			_use(skill, now_ms)
			_apply(skill, used, now_ms)
			used_skill = skill
	elif action >= MobAttacks.ATTACK_ACTION:
		var index: int = action - MobAttacks.ATTACK_ACTION
		if index < data.attacks.size() and mp >= data.attacks[index].mp_cost:
			mp -= data.attacks[index].mp_cost
	var offer: MobSkillData = null
	if not (is_skill or wants_attack) and not data.skills.is_empty():
		var entry: MobSkillEntry = data.skills[randi() % data.skills.size()]
		var candidate: MobSkillData = Assets.mob_skill(entry.skill_id, entry.level)
		if (
			candidate != null and _can_use(candidate, now_ms)
			and candidate.hp >= get_hp_percent() and mp >= candidate.mp_cost
		):
			offer = candidate
	return { "attack_allowed": aggro, "mp": mp, "skill": offer, "used": used_skill }


## Returns the skills whose effects are due at [param now_ms], removing them.
func take_due_effects(now_ms: int) -> Array[MobSkillData]:
	var due: Array[MobSkillData] = []
	for delayed: DelayedEffect in pending_effects.duplicate():
		if now_ms - delayed.time_ms >= 0:
			pending_effects.erase(delayed)
			due.append(delayed.skill)
	return due


## How many of [param skill]'s summons may still appear with [param mobs_on_map] mobs in the field
## (Monster.countAvailableMobSummons); [param alive] tells whether a summoned mob id is still there.
func available_summons(skill: MobSkillData, mobs_on_map: int, alive: Callable) -> int:
	if mobs_on_map >= MAX_MAP_MOBS:
		return 0
	summoned = summoned.filter(alive)
	return mini(skill.summons.size(), maxi(skill.limit - summoned.size(), 0))


func _find_skill_entry(skill_id: int) -> MobSkillEntry:
	for entry: MobSkillEntry in data.skills:
		if entry.skill_id == skill_id:
			return entry
	return null


func _can_use(skill: MobSkillData, now_ms: int) -> bool:
	var key: String = "%d_%d" % [skill.skill_id, skill.level]
	if _cooldowns.has(key) and now_ms - int(_cooldowns[key]) < 0:
		return false
	return mp >= skill.mp_cost


func _use(skill: MobSkillData, now_ms: int) -> void:
	mp -= skill.mp_cost
	_cooldowns["%d_%d" % [skill.skill_id, skill.level]] = now_ms + skill.interval * 1000


## Carries out a used skill: a summon, buff or heal waits for the skill's animation (Cosmic's
## MobSkill.applyDelayedEffect; CW's timing is unknown, assumed alike).
func _apply(skill: MobSkillData, entry: MobSkillEntry, now_ms: int) -> void:
	if skill.skill_id == MobSkillData.Kind.SUMMON or MobSkills.handles(skill.skill_id):
		var delayed := DelayedEffect.new()
		delayed.time_ms = now_ms + data.get_action_duration(StringName("skill%d" % entry.action))
		delayed.skill = skill
		pending_effects.append(delayed)
