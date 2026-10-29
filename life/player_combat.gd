## The local character's attacks and skills ([Player]): the basic attack, attack skills, buffs, Heal, their gates
## and costs, the same-spot limiter, the swing with its targets and damage, sub-skills and the shots in flight.
class_name PlayerCombat
extends RefCounted

## The weapons Soul Arrow shoots for (bows and crossbows).
const SOUL_ARROW_WEAPONS: Array[WeaponAttack.WeaponType] = [
	WeaponAttack.WeaponType.BOW,
	WeaponAttack.WeaponType.CROSSBOW,
]
## Attacks and skills are requests to the server, at least this far apart (CWvsContext::CanSendExclRequest
## 0x142D22790).
const REQUEST_GAP_MS: int = 200
## Passives that lengthen shots: The Eye of Amazon (bowmen) and Keen Eyes (thieves).
const EYE_OF_AMAZON: int = 3000001
const KEEN_EYES: int = 4000001
## Classic World's same-spot attack limits (CUserLocal's constructor 0x1428E4DE0): attacks and skills, skills
## with a cooltime, and three buffs ([constant SAME_SPOT_SPECIAL_SKILLS]).
const SAME_SPOT_LIMIT: int = 90
const SAME_SPOT_COOLTIME_LIMIT: int = 50
const SAME_SPOT_SPECIAL_LIMIT: int = 20
const SAME_SPOT_SPECIAL_SKILLS: Array[int] = [1311005, 2101000, 2201000]
## A buff or toggle request blocks the next one this long from its sending; the client doesn't wait for an answer
## (decomp/spec/skills.md 5.3, CW's default mode).
const BUFF_REQUEST_GAP_MS: int = 500
## Refusal messages (skills.md 5): a skill on its server cooldown (SP 2525), shown at most every
## [constant MESSAGE_GAP_MS] (buffs.md "Using a buff").
const COOLDOWN_MESSAGE: String = "You cannot use that skill yet."
## Field skill gates (skills.md 5.2): SP 1296 and SP 1297.
const FIELD_SKILL_MESSAGE: String = "You cannot use that skill on this map."
const ONLY_MOVE_SKILL_MESSAGE: String = "Only teleport skills can be used on this map."
## Movement skills (the Teleports, Rushes and process types 8 / 9 / 12; skills.md 5.2).
const MOVE_SKILL_IDS: Array[int] = [2101001, 2201001, 2301000, 8001002]
const MOVE_SKILL_PROCESSES: Array[int] = [8, 9, 12]
const MESSAGE_GAP_MS: int = 1000
## A skill whose weapon list the weapon fails (skills.md 5.5): barehanded (type 0 / 39) SP 2947, otherwise SP 2946
## (SP 2948, a missing secondary weapon, has no classic skill). Out of ammo on a skill shot (skills.md 5.9): SP 2021
## (bow, crossbow) or SP 2022 (claw). These go through the shared notice throttle ([method _show_notice]).
const NO_WEAPON_MESSAGE: String = "Unable to use skill. Weapon not equipped."
const WRONG_WEAPON_MESSAGE: String = (
	"This skill cannot be used with the current weapon or secondary weapon. " + "Equip the proper gear."
)
const NO_ARROWS_MESSAGE: String = "You have used up all of your arrows."
const NO_STARS_MESSAGE: String = "You have used up all of your throwing-stars."
## A skill that passes the air test used on a rope or ladder (SP 2688; the shared notice throttle).
const ROPE_MESSAGE: String = "That cannot be used while you're on a rope or ladder."
## The shared notice throttle (ShowStringPoolNoticeThrottled_q): the same message again within this long is
## dropped; one global last-message slot, so alternating messages always show.
const NOTICE_GAP_MS: int = 1000
## A skill's cost the character can't pay (skills.md 8; SP 1999, 2000, 2010): error lines, at most one every
## [constant COST_MESSAGE_GAP_MS] across them, for buffs and attacks alike.
const NO_HP_MESSAGE: String = "You don't have enough HP to use this skill."
const NO_MP_MESSAGE: String = "You don't have enough MP to use this skill."
const NO_ITEM_MESSAGE: String = "You don't have enough %s to use this skill."
const COST_MESSAGE_GAP_MS: int = 2000
## Buff poses on a ladder and on a rope (buffs.md "Using a buff").
const LADDER_BUFF_ACTION: StringName = &"ladder2"
const ROPE_BUFF_ACTION: StringName = &"rope2"
## Skills without effect art that draw an afterimage instead (a snapshot of the character growing from its feet to
## [constant AFTERIMAGE_SCALE] while fading out, matching a live v83 Iron Body recording), and how long it lasts (Iron
## Body's common "x" 300; Magic Armor's length is assumed the same).
const AFTERIMAGE_SKILLS: Dictionary[int, int] = { 1001000: 300, 2001001: 300 }
const AFTERIMAGE_SCALE: float = 3.0


## One of Classic World's same-spot attack counters (CUserLocal +0x48A0…, SamePosCounter::Check 0x1429B7050),
## an anti-macro measure: an attack more than [constant REACH_X] px across or [constant REACH_Y] px up or down
## from the anchor moves the anchor there and restarts the count; otherwise it is allowed while the count is below
## the limit, and counted. So 1 + limit attacks per spot, then attacks fail silently until the character moves
## away. The anchor only moves on a restart, so drifting doesn't help.
class SpotCounter:
	const REACH_X: int = 5
	const REACH_Y: int = 149

	var anchor := Vector2i.ZERO
	var count: int = 0
	var limit: int = 0


	func _init(spot_limit: int) -> void:
		limit = spot_limit


	## Counts an attack at [param at]; false when it is refused.
	func check(at: Vector2i) -> bool:
		if absi(anchor.x - at.x) > REACH_X or absi(anchor.y - at.y) > REACH_Y:
			anchor = at
			count = 0
			return true
		if count < limit:
			count += 1
			return true
		return false


	## Whether an attack at [param at] would be allowed with a count to spare, without counting it (the skill
	## engine's pre-check, CUserLocal::CanAttackSamePos 0x142929EC0: count + 1 < limit).
	func can_count(at: Vector2i) -> bool:
		return absi(anchor.x - at.x) > REACH_X or absi(anchor.y - at.y) > REACH_Y or count + 1 < limit


## A sub-skill waiting to fire ([method _resolve_targets] schedules it, [method fire_sub_skills] fires it): at
## [member due_ms] on [member mob], facing as the triggering attack did, its damage taking the triggering action's
## row.
class SubSkill:
	var due_ms: int = 0
	var skill_id: int = 0
	var skill_level: int = 0
	var mob: Mob
	var facing_left: bool = false
	var action: int = 0


## A shot in flight or about to leave: the [CharacterAttack.Shot], when it leaves (field ms) and its view (once
## shown).
class ShotFlight:
	var shot: CharacterAttack.Shot
	var leaves_ms: int = 0
	var view: ProjectileView


	func _init(new_shot: CharacterAttack.Shot, new_leaves_ms: int) -> void:
		shot = new_shot
		leaves_ms = new_leaves_ms


## The ammunition the current shot uses (the first fitting Use-tab stack, [method find_bullet]; Soul Arrow's
## stand-in, [method get_bullet]), or null.
var bullet: BulletData
## The attack key asked to leave Dark Sight; no more asks until the server answers.
var dark_sight_cancel_sent: bool = false

var _player: Player
## Until when (field ms) another buff or toggle request is blocked.
var _buff_request_until_ms: int = 0
var _last_message_ms: int = -MESSAGE_GAP_MS
## The shared notice throttle's last message and when it showed.
var _last_notice: String = ""
var _last_notice_ms: int = -NOTICE_GAP_MS
## The ammunition the attack being played used: [Use-tab slot, item id, count], empty for none.
var _bullet_used: Array = []
var _last_cost_message_ms: int = -COST_MESSAGE_GAP_MS
## Sub-skills waiting to fire.
var _sub_skills: Array[SubSkill] = []
## Shots in flight or about to leave: each [CharacterAttack.Shot] with when it leaves and its view (once
## shown).
var _shots: Array[ShotFlight] = []
## When the last attack or skill started (-1 before the first).
var _last_request_ms: int = -1
## A GM (admin) account skips the same-spot limiter (the user, 2026-10-28); the dev tools set it from DEV_STATE.
static var same_spot_exempt: bool = false
## Classic World's same-spot counters (see [SpotCounter]).
var _spot_attacks := SpotCounter.new(SAME_SPOT_LIMIT)
var _spot_cooltime_skills := SpotCounter.new(SAME_SPOT_COOLTIME_LIMIT)
var _spot_special_skills := SpotCounter.new(SAME_SPOT_SPECIAL_LIMIT)
## Classic World's skill reuse map (CUserLocal +19048): when each skill can be used again, by skill id.
var _skill_reuse_until_ms: Dictionary[int, int] = { }


func _init(player: Player) -> void:
	_player = player


## Starts a basic attack at [param now_ms] unless one is playing or the character is climbing or dead
## (CUserLocal::HandleAttackKey, Classic World 0x142917150): the mobs it reaches take the damage of
## [method DamageFormulas.roll_attack] when the swing lands, or when the shot arrives.
##
## A ranged weapon with ammunition, while not lying down, first tries a melee attack that reaches at most
## 65 px; when no mob is in reach it shoots instead, unless it is a bow or crossbow in the air (those swing
## anyway). A claw in the air throws straight away.
##
## Nothing refuses a player's attack: without a weapon it attacks barehanded ([constant Avatar.BAREHANDS]), and a
## weapon whose requirements aren't met still swings, adding no weapon attack. Each melee try and shot counts on
## the same-spot limiter ([method _check_same_spot]).
func try_attack(now_ms: int, mobs: Array[Mob]) -> void:
	if not _can_attack(now_ms) or _player.refuse_while_morphed():
		return
	CharacterAttack.speed_bonus = _get_booster_bonus()
	# In Dark Sight the attack key only asks to leave it (combat.md 1.5).
	if _player.is_in_dark_sight():
		if not dark_sight_cancel_sent:
			dark_sight_cancel_sent = true
			_player.send_request(SkillPackets.skill_cancel(TemporaryStats.DARK_SIGHT_SKILL))
		return
	var facing_left: bool = MoveAction.is_facing_left(_player.controller.move_action)
	var prone: bool = MoveAction.get_action(_player.controller.move_action) == MoveAction.PRONE
	var swing: CharacterAttack.Swing
	_bullet_used = find_bullet(1) if not prone else []
	bullet = get_bullet(_bullet_used)
	if bullet != null:
		var airborne: bool = _player.controller.foothold == null or _player.controller.jump_requested
		var claw: bool = WeaponAttack.get_weapon_type(_player.weapon.id) == WeaponAttack.WeaponType.CLAW
		swing = _shoot_after_melee_try(mobs, facing_left, not (claw and airborne), airborne and not claw)
	elif _check_same_spot(null, 0):
		swing = CharacterAttack.start(
			_player.weapon,
			_player.avatar,
			_player.shown_position,
			facing_left,
			prone,
			mobs,
			ClientRandom.character,
			_player.stats,
		)
	_play_swing(swing, now_ms)


## Uses skill [param skill_id] at [param now_ms] (Classic World DoActiveSkill 0x1429C50E0), when the
## character has it and could attack: the weapon must fit it, and it costs its "hpCon" HP (refused unless
## the character has more) and "mpCon" MP (refused unless it has as much). Only attack skills are handled:
##
## - spells cast at the first mob in front ([method CharacterAttack.cast]); Three Snails swings a basic
##   attack instead while lying down;
## - shooting skills need a ranged weapon with ammunition and shoot straight away
##   ([method CharacterAttack.shoot_skill]; the skill engine has no melee try); without ammunition they make a
##   basic melee attack;
## - the rest swing or stab ([method CharacterAttack.start]).
##
## The kind comes from the skill's process types ([method SkillData.get_attack_kind]; Classic World's skill
## process engine, 0x1429FAA50). In the air, a skill fails unless it can be used there
## ([method SkillData.can_use_in_air]). Classic World also refuses, silently, a skill used again before its
## reuse delay is over ([method SkillData.get_reuse_delay]; Three Snails' after its action) and a skill the
## same-spot limiter refuses ([method _check_same_spot]): Three Snails' old magic path counts the attempt, the
## skill engine only checks first and counts a skill that went ahead (steps 10000015 and 50000005). An
## unusable weapon ([member CharacterStats.weapon_usable]) counts as none.
func try_skill(skill_id: int, now_ms: int, mobs: Array[Mob]) -> void:
	# Sealed, stunned or sitting: every skill use is refused silently (buffs.md 9; skills.md 5.6); so is any use on a
	# Truth Booth field, whatever path it comes from (key or skill window).
	if (
		_player.stats.temporary.has_stat(TemporaryStats.SEAL) or _player.is_stunned()
		or _player.seat.sitting or _player.frozen_field or _player.refuse_while_morphed()
	):
		return
	if TemporaryStats.is_buff_skill(skill_id):
		_try_buff(skill_id, now_ms)
		return
	if skill_id in SkillData.TELEPORT_SKILLS:
		_player.mobility.try_teleport_skill(skill_id, now_ms)
		return
	if skill_id == SkillData.HEAL:
		_try_heal(now_ms, mobs)
		return
	var skill_level: int = _player.stats.get_skill_level(skill_id)
	var skill: SkillData = Assets.skill(skill_id) if skill_level > 0 else null
	# Attack skills wait for a playing attack to finish (the user, live 2026-10-29: Power Strike and Slash Blast can't
	# be used again before their animation ends; skills.md 5.7's table reads them cutting it short).
	if skill == null or not passes_field_gate(skill, now_ms) or not _can_attack(now_ms, true):
		return
	var kind: SkillData.AttackKind = skill.get_attack_kind()
	if kind == SkillData.AttackKind.NONE:
		return
	# Rush can't be used again while its dash runs (skills.md 25).
	if skill.is_rush() and _player.is_dashing():
		return
	CharacterAttack.speed_bonus = _get_booster_bonus()
	# CW's order (skills.md 5): the cooldowns, the weapon, the state, the air and rope test, the cost, then the Final
	# Attack check.
	if now_ms < int(_skill_reuse_until_ms.get(skill_id, now_ms)):
		return
	# Then the server cooldown (Rush's 2 s; skills.md 5.4, 11).
	if _player.skill_cooldowns.has(skill_id):
		_show_refusal(COOLDOWN_MESSAGE, now_ms)
		return
	# Teleport's 120 ms lockout blocks only process-8 skills (skills.md 5.4; none live).
	if (PlayerMobility.TELEPORT_LOCKOUT_PROCESS in skill.get_process_types() and _player.mobility.is_teleport_locked()):
		return
	if not _fits_skill_weapon(skill, now_ms):
		return
	# The air test (skills.md 5.7): off a foothold or with a jump pending (a rope or ladder counts) only skills with
	# marker 22 / 52 go on, silently refused otherwise; one that passes but is on a rope or ladder shows SP 2688.
	if (_player.controller.foothold == null or _player.controller.jump_requested) and not skill.can_use_in_air():
		return
	if _player.controller.ladder_rope != null:
		_show_notice(ROPE_MESSAGE, now_ms)
		return
	var legacy: bool = skill.id == SkillData.THREE_SNAILS
	if legacy and not _check_same_spot(skill, skill_level):
		return
	if not legacy and not _can_count_same_spot(skill):
		return
	if not can_pay(skill, skill_level, now_ms):
		return
	# A Final Attack goes only while CTS 101 names it: by hand it fails silently (skills.md 5.10, 43).
	if skill.is_final_attack() and _player.stats.temporary.get_n(TemporaryStats.FINAL_ATTACK) != skill_id:
		return
	var hp_cost: int = skill.get_value(skill_level, "hpCon")
	var mp_cost: int = skill.get_value(skill_level, "mpCon")
	var facing_left: bool = MoveAction.is_facing_left(_player.controller.move_action)
	var prone: bool = MoveAction.get_action(_player.controller.move_action) == MoveAction.PRONE
	var swing: CharacterAttack.Swing
	match kind:
		SkillData.AttackKind.MAGIC:
			if skill.id == SkillData.THREE_SNAILS and prone:
				swing = CharacterAttack.start(
					_player.weapon,
					_player.avatar,
					_player.shown_position,
					facing_left,
					true,
					mobs,
					ClientRandom.character,
					_player.stats,
				)
			elif skill.get_process_type() == SkillData.BOX_MAGIC_PROCESS:
				swing = CharacterAttack.cast_area(
					_player.weapon,
					_player.avatar,
					_player.shown_position,
					facing_left,
					mobs,
					ClientRandom.character,
					skill,
					skill_level,
					_player.stats.job,
				)
			else:
				swing = CharacterAttack.cast(
					_player.weapon,
					_player.avatar,
					_player.shown_position,
					facing_left,
					mobs,
					ClientRandom.character,
					skill,
					skill_level,
					_player.stats.job,
					_player.controller.space,
					_player.controller.group,
				)
		SkillData.AttackKind.SHOOT:
			var needed: int = skill.get_value(skill_level, "bulletConsume")
			if needed <= 0:
				needed = maxi(skill.get_value(skill_level, "bulletCount"), 1)
			_bullet_used = find_bullet(needed) if not prone else []
			bullet = get_bullet(_bullet_used)
			if bullet == null and not prone and WeaponAttack.is_shoot_weapon(_player.weapon):
				_show_notice(
					(
						NO_STARS_MESSAGE
						if WeaponAttack.get_weapon_type(_player.weapon.id) == WeaponAttack.WeaponType.CLAW
						else NO_ARROWS_MESSAGE
					),
					now_ms,
				)
			if bullet != null:
				var shot_range: int = skill.get_value(skill_level, "range")
				shot_range = (
					shot_range + _get_shoot_range_bonus(true)
					if shot_range > 0
					else WeaponAttack.get_shoot_range(_player.weapon) + _get_shoot_range_bonus(false)
				)
				swing = CharacterAttack.shoot_skill(
					_player.weapon,
					_player.avatar,
					_player.shown_position,
					facing_left,
					mobs,
					ClientRandom.character,
					bullet,
					_player.controller.space,
					_player.controller.group,
					_player.stats.job,
					skill,
					skill_level,
					shot_range,
				)
			elif _check_same_spot(null, 0):
				# Without ammunition the legacy melee goes instead, counted like a basic attack (combat.md 24-26).
				swing = CharacterAttack.start(
					_player.weapon,
					_player.avatar,
					_player.shown_position,
					facing_left,
					prone,
					mobs,
					ClientRandom.character,
					_player.stats,
				)
		_:
			if skill.is_rush():
				swing = CharacterAttack.rush(
					_player.weapon,
					_player.avatar,
					_player.shown_position,
					facing_left,
					mobs,
					ClientRandom.character,
					skill,
					skill_level,
					_player.stats.job,
				)
				if swing != null:
					_player.mobility.start_rush_dash(skill.get_value(skill_level, "range"), facing_left)
			else:
				swing = CharacterAttack.start(
					_player.weapon,
					_player.avatar,
					_player.shown_position,
					facing_left,
					false,
					mobs,
					ClientRandom.character,
					_player.stats,
					-1,
					true,
					skill,
					skill_level,
				)
	if swing == null:
		return
	if swing.skill != null:
		pay(hp_cost, mp_cost)
		# Each Final Attack cast clears CTS 101; the server sets it again for the next proc (skills.md 42).
		if skill.is_final_attack():
			_player.stats.temporary.reset_stat(TemporaryStats.FINAL_ATTACK, skill_id)
		_player.play_skill_effect(skill.effect, not facing_left)
		if not legacy:
			_check_same_spot(skill, skill_level)
		# The old magic path counts from the end of the action at its base speed (0x14292F930, level 0, so no
		# cooltime); the engine adds the delay to a time of its context that isn't identified (step 50000005),
		# taken as the start.
		_skill_reuse_until_ms[skill_id] = (
			now_ms + _player.avatar.get_action_duration(swing.action_name) + skill.get_reuse_delay(0)
			if legacy
			else now_ms + get_skill_reuse_delay(skill, skill_level)
		)
	_play_swing(swing, now_ms)


## Uses buff or toggle skill [param skill_id] (decomp/spec/skills.md 5, 13, 19-20): the client sets no stat itself; it
## plays the skill's action (its first "action", none without one) and effect, sends the request through no other buff
## request for [constant BUFF_REQUEST_GAP_MS] and spends the cost locally; the server's answer sets the stats. Buffs
## work in the air and on ladders and ropes (posing "ladder2" / "rope2" there). Refused: while dead (not while another
## action plays: CW has no action gate for buffs); silently within the reuse delay; with a message on the server
## cooldown or a weapon the skill doesn't take; with the cost message without the HP / MP ([method _can_pay]). A toggle
## that is on sends only the cancel, free. Iron Body and Magic Armor draw an afterimage instead of an effect.
func _try_buff(skill_id: int, now_ms: int) -> void:
	var skill_level: int = _player.stats.get_skill_level(skill_id)
	var skill: SkillData = Assets.skill(skill_id) if skill_level > 0 else null
	# No action gate: only the skill's reuse delay and the request gate limit buffs (skills.md 5, 42).
	if skill == null or MoveAction.get_action(_player.controller.move_action) == MoveAction.DEAD:
		return
	# Before the toggle step: a banned Dark Sight can't be recast off here either.
	if not passes_field_gate(skill, now_ms):
		return
	if now_ms < _buff_request_until_ms or now_ms < int(_skill_reuse_until_ms.get(skill_id, now_ms)):
		return
	if _player.skill_cooldowns.has(skill_id):
		_show_refusal(COOLDOWN_MESSAGE, now_ms)
		return
	if not _fits_skill_weapon(skill, now_ms):
		return
	# Buffs and toggles go through the same-spot limiter like engine skills: pre-checked here, counted when used
	# (combat.md 24-26).
	if not _can_count_same_spot(skill):
		return
	_skill_reuse_until_ms[skill_id] = now_ms + get_skill_reuse_delay(skill, skill_level)
	if skill_id in TemporaryStats.TOGGLES and not _player.stats.temporary.get_stats_of(skill_id).is_empty():
		_player.send_request(SkillPackets.skill_cancel(skill_id))
		return
	if not can_pay(skill, skill_level, now_ms):
		return
	var hp_cost: int = skill.get_value(skill_level, "hpCon")
	var mp_cost: int = skill.get_value(skill_level, "mpCon")
	_buff_request_until_ms = now_ms + int(BUFF_REQUEST_GAP_MS * get_override_factor())
	_last_request_ms = now_ms
	var facing_left: bool = MoveAction.is_facing_left(_player.controller.move_action)
	if AFTERIMAGE_SKILLS.has(skill_id):
		_play_afterimage(AFTERIMAGE_SKILLS[skill_id])
	var action: StringName = StringName(skill.actions[0]) if not skill.actions.is_empty() else &""
	if action != &"" and _player.controller.ladder_rope != null:
		action = LADDER_BUFF_ACTION if _player.controller.ladder_rope.is_ladder else ROPE_BUFF_ACTION
	if action != &"":
		_player.avatar.play_once(action, facing_left, get_override_factor())
	_player.play_skill_effect(skill.effect, not facing_left)
	pay(hp_cost, mp_cost)
	var at: Vector2i = _player.controller.get_position()
	_check_same_spot(skill, skill_level)
	_player.play_skill_use_sound(skill_id, skill_level)
	var mask: int = _player.get_party_mask.call(skill, skill_level) if skill.is_party_skill() else 0
	_player.send_request(SkillPackets.skill_use(skill_id, skill_level, at.x, at.y, mask))


## Heal (skills.md 28): the request gap, no one-time action, not on a rope or ladder, not dead (all silent); MP short
## shows its message. It casts a magic attack on the undead in its box ([method CharacterAttack.cast_heal], the pool
## damage of [method DamageFormulas.roll_heal]), then sends the skill-use request (party mask 0 alone); the healing
## is the server's. No reuse delay.
func _try_heal(now_ms: int, mobs: Array[Mob]) -> void:
	var skill_level: int = _player.stats.get_skill_level(SkillData.HEAL)
	var skill: SkillData = Assets.skill(SkillData.HEAL) if skill_level > 0 else null
	if (
		skill == null or not _can_attack(now_ms) or not passes_field_gate(skill, now_ms)
		or not _fits_skill_weapon(skill, now_ms) or not can_pay(skill, skill_level, now_ms)
	):
		return
	var facing_left: bool = MoveAction.is_facing_left(_player.controller.move_action)
	var swing: CharacterAttack.Swing = CharacterAttack.cast_heal(
		_player.weapon,
		_player.avatar,
		_player.shown_position,
		facing_left,
		mobs,
		ClientRandom.character,
		skill,
		skill_level,
		_player.stats.job,
		ClientRandom.attacks,
	)
	if swing == null:
		return
	pay(0, skill.get_value(skill_level, "mpCon"))
	_player.play_skill_effect(skill.effect, not facing_left)
	_play_swing(swing, now_ms)
	var at: Vector2i = _player.controller.get_position()
	_player.send_request(
		SkillPackets.skill_use(SkillData.HEAL, skill_level, at.x, at.y, _player.get_party_mask.call(skill, skill_level))
	)


## A snapshot of the character in its current pose that grows to [constant AFTERIMAGE_SCALE] times its size and
## fades out over [param duration_ms], where the character stood.
func _play_afterimage(duration_ms: int) -> void:
	var snapshot := Avatar.new()
	snapshot.set_parts(_player.avatar.parts, Assets.avatar_layers())
	snapshot.show_action(
		_player.avatar.action if _player.avatar.action != &"" else &"stand1",
		MoveAction.is_facing_left(_player.controller.move_action),
	)
	# Faded as one picture, over the character (a live v83 recording).
	var group := CanvasGroup.new()
	group.position = _player.position
	group.add_child(snapshot)
	_player.get_parent().add_child(group)
	var seconds: float = duration_ms / 1000.0
	var tween: Tween = group.create_tween().set_parallel()
	tween.tween_property(group, ^"scale", Vector2(AFTERIMAGE_SCALE, AFTERIMAGE_SCALE), seconds)
	# self_modulate: the group's modulate would also fade each part, squaring the fade.
	tween.tween_property(group, ^"self_modulate:a", 0.0, seconds)
	tween.chain().tween_callback(group.queue_free)


## Whether the weapon passes [param skill]'s weapon list (skills.md 5.5): an empty list passes anything, bare hands
## and weapons the character can't use included; bare hands count as type 39. A failing list shows its message.
func _fits_skill_weapon(skill: SkillData, now_ms: int) -> bool:
	var weapon_type: int = (
		WeaponAttack.get_weapon_type(_player.weapon.id)
		if _player.weapon != null
		else WeaponAttack.get_weapon_type(Avatar.BAREHANDS)
	)
	if skill.fits_weapon(weapon_type):
		return true
	var bare: bool = _player.weapon == null or _player.weapon.id == Avatar.BAREHANDS
	_show_notice(NO_WEAPON_MESSAGE if bare else WRONG_WEAPON_MESSAGE, now_ms)
	return false


## The first Use-tab stack, in slot order, of ammunition for the weapon (bows 2060xxx, crossbows 2061xxx, claws
## 207xxxx) holding at least [param count] whose level requirement the character meets (items.md "Ammo" 2):
## [slot, item id, count], empty when there is none or the weapon doesn't shoot. Under Soul Arrow a bow or
## crossbow looks for no ammo at all: slot, id and count are 0 (items.md "Ammo" 5).
func find_bullet(count: int) -> Array:
	if not WeaponAttack.is_shoot_weapon(_player.weapon):
		return []
	var weapon_type: int = WeaponAttack.get_weapon_type(_player.weapon.id)
	if is_soul_arrow_on():
		return [0, 0, 0]
	var slots: Dictionary = _player.inventory.get(ItemData.Tab.USE, { })
	var order: Array = slots.keys()
	order.sort()
	for slot: int in order:
		var item_id: int = int(slots[slot][0])
		if not _is_ammo_for(weapon_type, item_id) or int(slots[slot][1]) < count:
			continue
		var item: ItemData = Assets.item(item_id)
		if item != null and _player.stats.level < int(item.info.get("reqLevel", 0)):
			continue
		if Assets.bullet(item_id) != null:
			return [slot, item_id, count]
	return []


## Whether Soul Arrow is on for the worn bow or crossbow.
func is_soul_arrow_on() -> bool:
	return (
		_player.stats.temporary.has_stat(TemporaryStats.SOUL_ARROW) and _player.weapon != null
		and WeaponAttack.get_weapon_type(_player.weapon.id) in SOUL_ARROW_WEAPONS
	)


## The projectile [param used] ([method find_bullet]'s answer) shoots, or null. Under Soul Arrow it is a stand-in
## with no attack that flies Soul Arrow's own "ball" (a shooting skill's ball still wins; items.md "Ammo" 6).
func get_bullet(used: Array) -> BulletData:
	if used.is_empty():
		return null
	if int(used[1]) != 0:
		return Assets.bullet(int(used[1]))
	var soul_arrow: SkillData = Assets.skill(_player.stats.temporary.get_reason(TemporaryStats.SOUL_ARROW))
	if soul_arrow == null:
		return null
	var stand_in := BulletData.new()
	stand_in.animation = soul_arrow.get_ball(_player.stats.get_skill_level(soul_arrow.id))
	return stand_in


static func _is_ammo_for(weapon_type: int, item_id: int) -> bool:
	@warning_ignore("integer_division")
	var thousands: int = item_id / 1000
	match weapon_type:
		WeaponAttack.WeaponType.BOW:
			return thousands == 2060
		WeaponAttack.WeaponType.CROSSBOW:
			return thousands == 2061
		WeaponAttack.WeaponType.CLAW:
			@warning_ignore("integer_division")
			return thousands / 10 == 207
	return false


## Shows [param text] through the shared notice throttle: dropped when it is the last message shown and that was
## less than [constant NOTICE_GAP_MS] ago.
func _show_notice(text: String, now_ms: int) -> void:
	if text == _last_notice and now_ms - _last_notice_ms < NOTICE_GAP_MS:
		return
	_last_notice = text
	_last_notice_ms = now_ms
	_player.show_message.call(text)


## The map's skill gate (skills.md 5.2): movement skills on a "Limit Skill" map, skills the map's "noSkill" bans
## (by id or the skill's job level) and, on an "only movement skills" map, every other skill are refused with
## a chat error line.
func passes_field_gate(skill: SkillData, now_ms: int) -> bool:
	var limit: int = _player.map_info.field_limit if _player.map_info != null else 0
	var moving: bool = is_movement_skill(skill)
	if moving and limit & MapInfoData.FieldLimit.LIMIT_MOVE_SKILLS:
		_show_notice(FIELD_SKILL_MESSAGE, now_ms)
		return false
	if _player.map_info != null and is_banned_by_no_skill(_player.map_info.properties.get("noSkill", { }), skill.id):
		_show_notice(FIELD_SKILL_MESSAGE, now_ms)
		return false
	if not moving and limit & MapInfoData.FieldLimit.ONLY_MOVE_SKILLS:
		_show_notice(ONLY_MOVE_SKILL_MESSAGE, now_ms)
		return false
	return true


## Whether [param skill] is a movement skill (a Teleport or a Rush).
static func is_movement_skill(skill: SkillData) -> bool:
	if skill.id in MOVE_SKILL_IDS:
		return true
	for process: int in skill.get_process_types():
		if process in MOVE_SKILL_PROCESSES:
			return true
	return false


## Whether a map's "noSkill" ([param rules]: "skill" ids, "class" job levels, "classExcept" exempt ids) bans
## skill [param skill_id]. Job levels count 1 for a 1st-job skill, 2 for a 2nd-job one, …; beginner and
## profession skills never match a level.
static func is_banned_by_no_skill(rules: Dictionary, skill_id: int) -> bool:
	if rules.is_empty() or skill_id in rules.get("classExcept", []):
		return false
	if skill_id in rules.get("skill", []):
		return true
	@warning_ignore("integer_division")
	var job: int = skill_id / 10000
	@warning_ignore("integer_division")
	if job % 1000 == 0 or job / 100 == 92:
		return false
	var level: int = 1 if job % 100 == 0 else job % 10 + 2
	return level in rules.get("class", [])


func _show_refusal(text: String, now_ms: int) -> void:
	if now_ms - _last_message_ms >= MESSAGE_GAP_MS:
		_last_message_ms = now_ms
		_player.show_message.call(text)


## Takes a skill's cost locally (the server's stat change follows) and tells the pet's pouches.
func pay(hp_cost: int, mp_cost: int) -> void:
	_player.stats.hp -= hp_cost
	_player.stats.mp -= mp_cost
	_player.cost_paid.emit(hp_cost, mp_cost)


## Whether the character can pay [param skill]'s cost at [param skill_level] (skills.md 8): HP above "hpCon", MP at
## least "mpCon", the item cost held; otherwise the matching message (at most every 2 s).
func can_pay(skill: SkillData, skill_level: int, now_ms: int) -> bool:
	var hp_cost: int = skill.get_value(skill_level, "hpCon")
	var text: String = ""
	if hp_cost > 0 and hp_cost >= _player.stats.hp:
		text = NO_HP_MESSAGE
	elif skill.get_value(skill_level, "mpCon") > _player.stats.mp:
		text = NO_MP_MESSAGE
	elif not _has_item_cost(skill, skill_level):
		var item: ItemData = Assets.item(skill.get_value(skill_level, "itemCon"))
		text = NO_ITEM_MESSAGE % (item.item_name if item != null else "")
	if text.is_empty():
		return true
	if now_ms - _last_cost_message_ms >= COST_MESSAGE_GAP_MS:
		_last_cost_message_ms = now_ms
		_player.show_message.call(text)
	return false


## Whether the inventory holds [param skill]'s item cost at [param skill_level] ("itemConNo" of "itemCon"; Three
## Snails' shell), or the skill has none (skills.md 8).
func _has_item_cost(skill: SkillData, skill_level: int) -> bool:
	var item_id: int = skill.get_value(skill_level, "itemCon")
	if item_id <= 0:
		return true
	var held: int = 0
	@warning_ignore("integer_division")
	for entry: Array in _player.inventory.get(item_id / 1000000, { }).values():
		if int(entry[0]) == item_id:
			held += int(entry[1])
	return held >= skill.get_value(skill_level, "itemConNo", 1)


## The server ended skill [param skill_id]'s cooldown, which also ends its reuse delay.
func end_skill_cooldown(skill_id: int) -> void:
	_skill_reuse_until_ms.erase(skill_id)


## Counts an attack (with [param skill] at [param skill_level], or none) on Classic World's same-spot counters
## where the character stands (CUserLocal::CheckAttackSamePos 0x142929AF0): the main one, plus the cooltime one
## for a skill with a "cooltimeMS" and the special one for [constant SAME_SPOT_SPECIAL_SKILLS]. Every counter is
## counted, and the attack is refused (false) when any of them refuses it.
func _check_same_spot(skill: SkillData, skill_level: int) -> bool:
	if same_spot_exempt:
		return true
	var at: Vector2i = _player.controller.get_position()
	var allowed: bool = _spot_attacks.check(at)
	if skill != null and skill.get_value(skill_level, "cooltimeMS") > 0:
		allowed = _spot_cooltime_skills.check(at) and allowed
	if skill != null and skill.id in SAME_SPOT_SPECIAL_SKILLS:
		allowed = _spot_special_skills.check(at) and allowed
	return allowed


## The skill engine's same-spot pre-check for [param skill] (step 10000015, 0x142929EC0): the main and special
## counters must have a count to spare; nothing is counted.
func _can_count_same_spot(skill: SkillData) -> bool:
	if same_spot_exempt:
		return true
	var at: Vector2i = _player.controller.get_position()
	return (
		_spot_attacks.can_count(at) and (skill.id not in SAME_SPOT_SPECIAL_SKILLS or _spot_special_skills.can_count(at))
	)


## True when the character can start an attack at [param now_ms]: none is playing, the last started at least
## [constant REQUEST_GAP_MS] ago, and it isn't dead or climbing ([param rope_allowed]: skills test the rope later,
## after the air test).
func _can_attack(now_ms: int, rope_allowed: bool = false) -> bool:
	if _last_request_ms >= 0 and now_ms - _last_request_ms < _get_request_gap_ms():
		return false
	return not (
		_player.avatar.is_playing_once() or (_player.controller.ladder_rope != null and not rope_allowed)
		or MoveAction.get_action(_player.controller.move_action) == MoveAction.DEAD
	)


## [constant REQUEST_GAP_MS], shortened (or lengthened) like the swings under an admin's attack speed override, so a
## quick override attacks quickly too (the dev tools; the user, 2026-10-28).
func _get_request_gap_ms() -> float:
	return REQUEST_GAP_MS * get_override_factor()


## [param skill]'s reuse delay at [param level], scaled like the swings under an admin's attack speed override, so a
## quick override uses Power Strike or Slash Blast as fast as it attacks (the user, 2026-10-29). A cooldown's isn't.
static func get_skill_reuse_delay(skill: SkillData, level: int) -> int:
	var delay: int = skill.get_reuse_delay(level)
	if level > 0 and skill.get_value(level, "cooltimeMS") > 0:
		return delay
	return int(delay * get_override_factor())


## How much an admin's attack speed override stretches what the default speed plays (1 without one): the override's
## frame scale (whatever speed is passed) over the default speed's own. Buffs and their gate follow it too (the
## user, 2026-10-28: skill use uncapped under the override).
static func get_override_factor() -> float:
	if WeaponAttack.override_speed == WeaponAttack.SPEED_OVERRIDE_OFF:
		return 1.0
	var default_scale: float = (WeaponAttack.DEFAULT_SPEED + WeaponAttack.SPEED_OFFSET) / WeaponAttack.SPEED_DIVISOR
	return WeaponAttack.get_speed_scale(WeaponAttack.DEFAULT_SPEED) / default_scale


## A ranged weapon's basic attack: a melee try reaching at most 65 px when [param melee_first] (kept without a
## mob in reach when [param keep_melee]), else, or when it found no mob, a shot.
func _shoot_after_melee_try(
	mobs: Array[Mob],
	facing_left: bool,
	melee_first: bool,
	keep_melee: bool,
) -> CharacterAttack.Swing:
	if melee_first:
		if not _check_same_spot(null, 0):
			return null
		var swing: CharacterAttack.Swing = CharacterAttack.start(
			_player.weapon,
			_player.avatar,
			_player.shown_position,
			facing_left,
			false,
			mobs,
			ClientRandom.character,
			_player.stats,
			CharacterAttack.SHOT_START,
			keep_melee,
		)
		if swing == null or not swing.abandoned:
			return swing
	if not _check_same_spot(null, 0):
		return null
	return CharacterAttack.shoot(
		_player.weapon,
		_player.avatar,
		_player.shown_position,
		facing_left,
		mobs,
		ClientRandom.character,
		bullet,
		_player.controller.space,
		_player.controller.group,
		_player.stats.job,
		_get_shoot_range_bonus(false),
	)


## The range passives add to shots (CSkillInfo::GetShootRange 0x14080EAD0): The Eye of Amazon (3000001) for
## bowmen with a bow or crossbow, Keen Eyes (4000001) for thieves with a claw. A skill with a "range" of its
## own ([param skill_range]) only takes The Eye of Amazon.
func _get_shoot_range_bonus(skill_range: bool) -> int:
	var weapon_type: WeaponAttack.WeaponType = WeaponAttack.get_weapon_type(_player.weapon.id)
	@warning_ignore("integer_division")
	var branch: int = _player.stats.job % 1000 / 100
	var passive: int = 0
	if branch == 3 and weapon_type in [WeaponAttack.WeaponType.BOW, WeaponAttack.WeaponType.CROSSBOW]:
		passive = EYE_OF_AMAZON
	elif branch == 4 and weapon_type == WeaponAttack.WeaponType.CLAW and not skill_range:
		passive = KEEN_EYES
	var level: int = _player.stats.get_skill_level(passive) if passive != 0 else 0
	var data: SkillData = Assets.skill(passive) if level > 0 else null
	return data.get_value(level, "range") if data != null else 0


## Plays [param swing] (if any) started at [param now_ms]: the action, its projectiles, and every line of
## damage queued on the mobs it reaches. The attack goes to the server with its damage (as Classic World's
## attack packets do), which applies it at once.
func _play_swing(swing: CharacterAttack.Swing, now_ms: int) -> void:
	if swing == null:
		return
	var facing_left: bool = MoveAction.is_facing_left(_player.controller.move_action)
	_player.avatar.play_once(swing.action_name, facing_left, swing.delay_scale)
	# The weapon's swing sound (its info/sfx; barehands without a weapon) plays when the afterimage does (audio.md 12;
	# Phase 3 audit AUD-03), at once for a weapon without one.
	_player.start_swing_sound(_player.weapon)
	# Attacking puts the character in the alert stance for 5000 ms, like a hit (the v83 king slime recording: the
	# alert timer reads 4970 the update a prone stab starts, with no hit taken).
	_player.controller.start_alert()
	# Whatever puts the character in the alert stance by its own action (an attack, an attacking skill, Heal) blocks a
	# channel change for a while (live, user 2026-10-24; a hit's alert doesn't).
	_player.channel_lock_until_ms = maxi(_player.channel_lock_until_ms, Time.get_ticks_msec() + Player.BATTLE_LOCK_MS)
	_last_request_ms = now_ms
	_player.last_attack_area = swing.area
	_player.last_attack_ms = now_ms
	for shot: CharacterAttack.Shot in swing.shots:
		_shots.append(ShotFlight.new(shot, now_ms + shot.start_ms))
	# Classic World rolls Power Knockback's "prop" once per attack (QueueDamage step 0x142A00F30).
	var pushed: bool = (
		swing.skill != null and swing.skill.id == CharacterAttack.POWER_KNOCKBACK
		and ClientRandom.attacks.next() % 100 < swing.skill.get_value(swing.skill_level, "prop")
	)
	# An attack skill plays its Use as it starts, and its Hit on each mob it hits (else the mob's Damage).
	var hit_sound: String = ""
	if swing.skill != null:
		_player.play_skill_use_sound(swing.skill.id, swing.skill_level)
		hit_sound = CharacterView.get_skill_hit_sound(swing.skill.id)
	_resolve_targets(swing, now_ms, facing_left, pushed, hit_sound)
	_player.swung.emit(swing)


## Rolls [param swing]'s damage on each target, queues the hits from [param now_ms] and sends the attack packet
## (melee, magic or shoot). A skill with "extraSkillInfo" schedules its sub-skill on the first mob actually hit, at
## that mob's first hit time + the delay (skills.md 26); marker 48 then clears the main hit's damage.
func _resolve_targets(
	swing: CharacterAttack.Swing,
	now_ms: int,
	facing_left: bool,
	pushed: bool,
	hit_sound: String,
) -> void:
	var sub: Array[int] = [0, 0]
	if swing.skill != null:
		sub = swing.skill.get_sub_skill()
	var cleared: bool = swing.skill != null and SkillData.CLEARED_DAMAGE_PROCESS in swing.skill.get_process_types()
	var sent_targets: Array = []
	for target_index: int in swing.targets.size():
		var target: CharacterAttack.Target = swing.targets[target_index]
		var lines: Array[DamageFormulas.Line]
		if swing.skill != null and swing.skill.id == SkillData.HEAL:
			# t = the party members healed (the character alone) + the undead hit (combat.md "Heal vs undead").
			lines = DamageFormulas.roll_heal(
				_player.stats,
				target.mob.data,
				ClientRandom.damage,
				swing.skill,
				swing.skill_level,
				1 + mini(swing.targets.size(), CharacterAttack.MAX_CANDIDATES),
				target.mob.temporary,
			)
		elif swing.magic:
			lines = DamageFormulas.roll_magic(
				_player.stats,
				target.mob.data,
				target.line_ms.size(),
				ClientRandom.damage,
				swing.skill,
				swing.skill_level,
				target.mob.temporary,
			)
		else:
			lines = DamageFormulas.roll_attack(
				_player.stats,
				_player.weapon.id if _player.weapon != null else 0,
				swing.action,
				target.mob.data,
				target.line_ms.size(),
				ClientRandom.damage,
				swing.projectile_attack,
				swing.skill,
				swing.skill_level,
				target.mob.temporary,
				target_index,
			)
		var knockback_type: int = 1
		if swing.shots.is_empty() and not swing.magic:
			if swing.skill != null:
				knockback_type = CharacterAttack.get_skill_knockback(
					swing.skill,
					_player.weapon,
					target.mob.data,
					pushed,
					ClientRandom.attacks,
				)
			else:
				knockback_type = CharacterAttack.roll_knockback(_player.weapon, target.mob.data, ClientRandom.attacks)
		var any_damage: bool = lines.any(
			func(line: DamageFormulas.Line) -> bool:
				return line.damage > 0,
		)
		if sub[0] != 0 and any_damage:
			var scheduled := SubSkill.new()
			scheduled.due_ms = now_ms + target.line_ms[0] + sub[1]
			scheduled.skill_id = sub[0]
			scheduled.skill_level = swing.skill_level
			scheduled.mob = target.mob
			scheduled.facing_left = facing_left
			scheduled.action = swing.action
			_sub_skills.append(scheduled)
			sub = [0, 0]
		# Marker 48 clears the damage and draws no number, except "Miss" for a line that missed (P4-15).
		var numberless: Array[bool] = []
		for line: DamageFormulas.Line in lines:
			numberless.append(cleared and line.damage > 0)
			if cleared:
				line.damage = 0
				line.critical = false
		var damages: Array[int] = []
		var criticals: Array[bool] = []
		for index: int in lines.size():
			var hit := Mob.QueuedHit.new()
			hit.due_ms = now_ms + target.line_ms[index]
			hit.damage = lines[index].damage
			hit.attacker_facing_left = facing_left
			hit.effect = target.hit_effect
			hit.offset = target.hit_offset
			hit.critical = lines[index].critical
			hit.knockback_type = knockback_type
			hit.animations = target.hit_animations
			hit.line = index
			hit.sound = hit_sound
			hit.no_number = numberless[index]
			hit.push_to_x = target.push_to_x
			target.mob.queue(hit)
			damages.append(lines[index].damage)
			criticals.append(lines[index].critical)
		# How the hit looks, for the others (remote-players.md 20): the weapon's hit effect or the skill hit drawn.
		var skill_hits: Array = swing.skill.get_hits(swing.skill_level) if swing.skill != null else []
		var hit_index: int = skill_hits.find(target.hit_animations[0]) if not target.hit_animations.is_empty() else -1
		sent_targets.append(
			{
				"id": target.mob.object_id,
				"damage": damages,
				"critical": criticals,
				"delays": target.line_ms.duplicate(),
				"effect": target.hit_effect,
				"hit": hit_index,
				"offset": [target.hit_offset.x, target.hit_offset.y],
				# Where the mob is drawn (v83's attack packet carries each target's position): a kill's drops start
				# there.
				"x": roundi(target.mob.shown_position.x),
				"y": roundi(target.mob.shown_position.y),
			}
		)
	var op: int = Packet.MELEE_ATTACK
	if swing.magic:
		op = Packet.MAGIC_ATTACK
	elif not swing.shots.is_empty():
		op = Packet.SHOOT_ATTACK
	# A shot names the ammunition it used; the server takes it (combat.md "Attack packets").
	var used: Array = _bullet_used if not swing.shots.is_empty() else []
	# A shot under Soul Arrow also names the Soul Arrow skill (items.md "Ammo" 5).
	var soul_arrow: int = (
		_player.stats.temporary.get_reason(TemporaryStats.SOUL_ARROW)
		if (op == Packet.SHOOT_ATTACK and is_soul_arrow_on())
		else 0
	)
	var message: Dictionary = CombatPackets.attack(
		op,
		swing.skill.id if swing.skill != null else 0,
		swing.skill_level,
		sent_targets,
		used,
		soul_arrow,
	)
	# What the others draw: the action at its speed, the facing, the hit time and the projectiles' flights.
	var shots: Array = []
	for shot: CharacterAttack.Shot in swing.shots:
		shots.append([shot.start_ms, shot.start.x, shot.start.y, shot.end.x, shot.end.y, shot.flight_ms])
	# The mastery picks the others' afterimage set, as live's attack packet carries it (remote-players.md).
	message.merge(
		{
			"action": String(swing.action_name),
			"speed": swing.delay_scale,
			"left": facing_left,
			"shots": shots,
			"mastery": _player.stats.weapon_mastery,
		}
	)
	_player.send_request(message)


## Fires the sub-skills whose time has come (scheduled by [method _resolve_targets]) on their mob, if it is still
## there.
func fire_sub_skills(now_ms: int, mobs: Array[Mob]) -> void:
	if _sub_skills.is_empty():
		return
	for entry: SubSkill in _sub_skills.duplicate():
		if now_ms < entry.due_ms:
			continue
		_sub_skills.erase(entry)
		var mob: Mob = entry.mob
		var skill: SkillData = Assets.skill(entry.skill_id)
		if skill == null or not is_instance_valid(mob):
			continue
		var swing: CharacterAttack.Swing = CharacterAttack.sub_skill(
			_player.weapon,
			mob.shown_position,
			entry.facing_left,
			mobs,
			skill,
			entry.skill_level,
		)
		# The sub-skill's damage takes the triggering action's row: Arrow Bomb's explosion is a shot (P4-05).
		swing.action = entry.action
		_resolve_targets(swing, now_ms, entry.facing_left, false, "")


## Shows the shots that have left by [param frame_ms], moves them along their flight and removes the ones
## that arrived (the ball, 0x140E38500: straight from its start to its end).
func update_shots(frame_ms: int) -> void:
	if _shots.is_empty():
		return
	for entry: ShotFlight in _shots.duplicate():
		var shot: CharacterAttack.Shot = entry.shot
		var elapsed: int = frame_ms - entry.leaves_ms
		if elapsed < 0:
			continue
		var view: ProjectileView = entry.view
		if elapsed >= shot.flight_ms:
			if view != null:
				view.queue_free()
			_shots.erase(entry)
			continue
		if view == null and shot.animation != null and _player.get_parent() != null:
			view = ProjectileView.new()
			view.modulate.a = GameOptions.get_skill_alpha(true)
			view.animation = shot.animation
			view.aim(Vector2(shot.end - shot.start))
			_player.get_parent().add_child(view)
			entry.view = view
		if view != null:
			view.position = Vector2(shot.start).lerp(Vector2(shot.end), float(elapsed) / maxf(shot.flight_ms, 1.0))


## A Booster's x (−2) while its weapon list holds the worn weapon, else 0 (combat.md 7).
func _get_booster_bonus() -> int:
	if not _player.stats.temporary.has_stat(TemporaryStats.BOOSTER):
		return 0
	var booster: SkillData = Assets.skill(_player.stats.temporary.get_reason(TemporaryStats.BOOSTER))
	var weapon_type: int = WeaponAttack.get_weapon_type(_player.weapon.id) if _player.weapon != null else 0
	return (
		_player.stats.temporary.get_n(TemporaryStats.BOOSTER)
		if booster != null and booster.fits_weapon(weapon_type)
		else 0
	)
