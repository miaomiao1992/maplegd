## The locally controlled character: reads input, runs its movement every tick and draws its avatar.
class_name Player
extends FieldObject

## The character took a hit: show [param value] (0 for a miss; [param guard] for a shield block) in [param style]
## at [param at] (field coordinates), [param delay_ms] late.
signal damage_shown(value: int, style: DamageNumber.Style, at: Vector2i, critical: bool, guard: bool, delay_ms: int)
## The character entered [param portal], by pressing up or by touching it ([param touched]).
signal portal_entered(portal: PortalData, touched: bool)
## An attack played (the field tests reactors with it).
signal swung(swing: CharacterAttack.Swing)
## The character asks to sit on seat [param seat_id] or chair [param chair_id] (both none: to stand up).
signal sit_requested(seat_id: int, chair_id: int)

## A hit that deals damage shows the "hit" face this long (CUserLocal::SetDamaged 0x9581A9).
const HIT_EXPRESSION_MS: int = 1500
## How long attacking, a skill or a hit holds the battle locks (login-and-channels.md "Channel change").
const BATTLE_LOCK_MS: int = 5000
## A portal teleport lands this far above the target portal, and another can't start until this long after
## it (field.md Portals 6).
const TELEPORT_DROP: int = 10
const TELEPORT_COOLDOWN_MS: int = 120
## Teleport's search reach above / below, its foothold-end margin and nudge, and how much each walk-back step grows
## (skills.md 46).
const TELEPORT_SEARCH: int = 80
const TELEPORT_EDGE: int = 5
const TELEPORT_NUDGE: int = 10
const TELEPORT_STEP: int = 2
## The process Teleport's lockout blocks (none live; skills.md 5.4).
const TELEPORT_LOCKOUT_PROCESS: int = 8
## Rush's dash (skills.md 25): vx = range / this, px per tick; this many full-speed steps, each finding the floor
## within this band; then this many steps slowing by this factor (each band |vx|).
const RUSH_SPEED_DIVISOR: int = 6
const RUSH_FIRST_STEPS: int = 3
const RUSH_FIRST_BAND: int = 30
const RUSH_SLOW_STEPS: int = 6
const RUSH_SLOWDOWN: float = 0.8
## Effect shown on the character when a portal teleports it (Effect/BasicEff.img).
const TELEPORT_EFFECT: String = "Teleport"
## Effect shown on the character when it gains a level (Effect/BasicEff.img).
const LEVEL_UP_EFFECT: String = "LevelUp"
## The puff on every transformation change, on a rope or ladder the other one (items.md "Special consumables" 1).
const TRANSFORM_EFFECT: String = "Transform"
## Metadata on disease art: whether it sits on the head's brow point (else the feet).
const HEAD_ANCHORED_META: StringName = &"disease_on_head"
const TRANSFORM_ON_LADDER_EFFECT: String = "TransformOnLadder"
## The held keys a Truth Booth field ignores (moving, portals with Up, attacking).
const FROZEN_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"attack"]
## Owned effects' default z relative to the character (map-rendering.md 13b), and the name tag's.
const SKILL_EFFECT_Z: int = 3
const JOB_CHANGED_Z: int = -1
const NAME_TAG_Z: int = 2
## An obstacle's knockback without a "dir", and its hit report index (field.md "Obstacles" 6-7).
const OBSTACLE_SPEED: int = 270
const OBSTACLE_ATTACK_INDEX: int = -3
## SP 2464: what a transformed character can't do.
const MORPH_BLOCKED: String = \
		"Unavailable while transforming. Please right-click the icon at the top right corner to cancel the transformation."
const JOB_CHANGED_EFFECT: String = "JobChanged"
const QUEST_CLEAR_EFFECT: String = "QuestClear"
## The scroll result effects (Effect/BasicEff.img).
const SCROLL_SUCCESS_EFFECT: String = "Enchant/Success"
const SCROLL_FAILURE_EFFECT: String = "Enchant/Failure"
## The weapons Soul Arrow shoots for (bows and crossbows).
const SOUL_ARROW_WEAPONS: Array[WeaponAttack.WeaponType] = [WeaponAttack.WeaponType.BOW,
		WeaponAttack.WeaponType.CROSSBOW]
## The numbers of a multi-hit attack on the character stack this far apart and show this much later each.
const DAMAGE_LINE_SPACING: int = 20
## Item categories (id / 10000) of coats, overalls and pants, and the underwear worn without them (male).
const COAT_CATEGORY: int = 104
const OVERALL_CATEGORY: int = 105
const PANTS_CATEGORY: int = 106
const DEFAULT_COAT: int = 1040000
const DEFAULT_PANTS: int = 1060000
const DAMAGE_STAGGER_MS: int = 200
## Invincible's reflected number shows on the mob this much after the touch (combat.md 47).
const REFLECT_DELAY_MS: int = 100
## Walking frames never last longer than at this speed (Classic World, speed stat + 20).
const WALK_DELAY_MIN_SPEED: int = 70
## Attacks and skills are requests to the server, at least this far apart (CWvsContext::CanSendExclRequest
## 0x142D22790).
const REQUEST_GAP_MS: int = 200
## Passives that lengthen shots: The Eye of Amazon (bowmen) and Keen Eyes (thieves).
const EYE_OF_AMAZON: int = 3000001
const KEEN_EYES: int = 4000001
## With the weapon slot empty the character holds this pseudo-weapon: barehands, type 39, stabbing with stabO1 /
## stabO2 (avatar.md 32; combat.md 1.6).
const BAREHANDS: int = 1392000
## Classic World's same-spot attack limits (CUserLocal's constructor 0x1428E4DE0): attacks and skills, skills
## with a cooltime, and three buffs ([constant SAME_SPOT_SPECIAL_SKILLS]).
const SAME_SPOT_LIMIT: int = 90
const SAME_SPOT_COOLTIME_LIMIT: int = 50
const SAME_SPOT_SPECIAL_LIMIT: int = 20
const SAME_SPOT_SPECIAL_SKILLS: Array[int] = [1311005, 2101000, 2201000]
## A buff or toggle request blocks the next one this long from its sending; the client doesn't wait for an answer
## (decomp/spec/skills.md 5.3, CW's default mode).
const BUFF_REQUEST_GAP_MS: int = 500
## The Windows key-repeat delay: a key another control used starts acting at its first repeat.
const KEY_REPEAT_DELAY_MS: int = 500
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
const WRONG_WEAPON_MESSAGE: String = "This skill cannot be used with the current weapon or secondary weapon. " \
		+ "Equip the proper gear."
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
const AFTERIMAGE_SKILLS: Dictionary[int, int] = {1001000: 300, 2001001: 300}
const AFTERIMAGE_SCALE: float = 3.0
## Dark Sight draws the character at this alpha (buffs.md "Using a buff").
const DARK_SIGHT_ALPHA: float = 128.0 / 255.0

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


## Sitting (decomp/spec/field.md "Seats and chairs"): requests at most one at a time, 500 ms apart; a seat is in
## reach within x [sx − 10, sx + 10) and y [sy − 30, sy + 30) of the character.
const SIT_GAP_MS: int = 500
const SEAT_REACH := Rect2i(-10, -30, 20, 60)
## A chair layer at z −1 draws behind the character, others in front.
const CHAIR_BEHIND_Z: int = -1
## SP 4493, 4495.
const NO_CHAIR: String = "Chairs cannot be used here."
const WRONG_GENDER: String = "The selected item is not usable by your gender."
## SP 132: a chair while some dialogs are open (field.md "Seats and chairs" 5).
const BUSY_ELSEWHERE: String = "You cannot do that while doing something else."

## The head bulb: its art and how high it hangs (quests.md 14a).
const QUEST_BULB_UI: String = "QuestIcon"
const QUEST_BULB: String = "12"
const QUEST_BULB_TOP: int = -120
const QUEST_BULB_RISE: int = -20

## Curse's art hangs from the character's position (its frames are drawn high), the others' from the brow.
const CURSE_SKILL: int = 124

## The ring slots, in the order their styles are read.
const RING_SLOTS: Array[int] = [12, 13, 15, 16]

## The body and head ids of skin 0 (each skin adds its number; characters.md).
const BODY_ID: int = 2000
const HEAD_ID: int = 12000
## Avatar parts as [code][category, item id][/code] pairs, body and head first.
@export var look: Array = [["", 2000], ["", 12000], ["Face", 20000], ["Hair", 30000],
		["Coat", 1040002], ["Pants", 1060002], ["Shoes", 1072001]]
## Level, job and ability points; the totals with equipment are worked out on [method spawn].
@export var stats := CharacterStats.new()
## The arrows or throwing stars a ranged weapon fires (an item id, 0 for none). There is no inventory yet, so
## they never run out.
## Whether the character sits, and on which seat (−1 none) or chair (0 none).
var sitting: bool = false
var seat_id: int = -1
var chair_id: int = 0
## The map's seats (set by the field).
var seats: Array[Vector2i] = []
## The skill whose key is held now (0 for none); set by the field from the key map.
var get_held_skill: Callable = func() -> int: return 0
var _sit_pending: bool = false
var _quest_bulb: SpriteAnimationPlayer
var _sit_request_ms: int = -SIT_GAP_MS
var _chair_layers: Array[Node] = []
## Until when (field ms) another buff or toggle request is blocked.
var _buff_request_until_ms: int = 0
## Skills on their server cooldown: skill id → [end (Time.get_ticks_msec), length ms] (the field's, from the
## server's SKILL_COOLDOWN).
var skill_cooldowns: Dictionary[int, Array] = {}
## Shows a system line (a refused skill; set by the field).
var show_message: Callable = func(_text: String) -> void: pass
## Shows a notice dialog (set by the field).
var show_notice: Callable = func(_text: String) -> void: pass
## Whether a dialog that blocks sitting is open (an NPC dialog, a shop or storage, a notice; set by the field).
var is_dialog_open: Callable = func() -> bool: return false
## The map's info (field limits, "noSkill"), set by the field.
var map_info: MapInfoData
var _last_message_ms: int = -MESSAGE_GAP_MS
## The shared notice throttle's last message and when it showed.
var _last_notice: String = ""
var _last_notice_ms: int = -NOTICE_GAP_MS
## The ammunition the attack being played used: [Use-tab slot, item id, count], empty for none.
var _bullet_used: Array = []
var _last_cost_message_ms: int = -COST_MESSAGE_GAP_MS
## The attack key asked to leave Dark Sight; no more asks until the server answers.
var _dark_sight_cancel_sent: bool = false
## Whether the transformation state was seen once (the first one, on map entry, shows without the puff or fade).
var _morph_known: bool = false
## The touch portal the character stood in at the last update (none: null).
var _touched_portal: PortalData

var controller: PlayerMovementController
## Sends a message to the server (set by the field); without one the character plays offline.
var send_message: Callable
## Until when (engine ms) the battle locks hold: the general one (shops, the Cash Shop) and the channel one (a channel
## change; GMs aren't held).
var battle_lock_until_ms: int = 0
var channel_lock_until_ms: int = 0
## Where effects drawn above everything else go (set by the field); null draws them on the character.
var top_layer: Node2D
## The node in [member top_layer] that follows the character.
var _top_anchor: Node2D
## The character's items as the server last reported them: tab → slot → [code][item id, count][/code] (the
## field's, kept from map to map).
var inventory: Dictionary[int, Dictionary] = {}
var avatar: Avatar
var _avatar_group := CanvasGroup.new()
var body_attack := BodyAttack.new()
## The equipped weapon and shield, or null.
var weapon: AvatarPartData
var shield: AvatarPartData
## Everything the avatar wears (the totals' stand-in without an inventory, [method _compute_stats]).
var _equipment: Array[AvatarPartData] = []
## The ammunition the current shot uses (the first fitting Use-tab stack, [method find_bullet]; Soul Arrow's
## stand-in, [method get_bullet]), or null.
var bullet: BulletData
## The range the last basic attack tested, and when it started (for the debug overlay).
var last_attack_area := Rect2i()
var last_attack_ms: int = -1
## Updates counted while flashing.
var _flash_ticks: int = 0
## The weapon's afterimage (trails and ranges), or null.
var _afterimage: AfterimageData
## The swing sound waiting for its afterimage ("" when none).
var _swing_sfx: String = ""
## A Rush dash: where it lands and when (−1: none).
var _dash_steps: Array[Vector2i] = []
var _dashing: bool = false
## The map's obstacles, as the field last passed them ([method check_obstacles]); a Rush dash stops on one.
var _obstacles: Array[MapObject] = []
## Sub-skills waiting to fire: [time ms, skill id, level, mob, facing left, the triggering action].
var _sub_skills: Array = []
## Shots in flight or about to leave: each [CharacterAttack.Shot] with when it leaves and its view (once
## shown).
var _shots: Array[Array] = []
## The map's portals, set by the field.
var portals: PortalList
## Field time of the latest tick.
var _now_ms: int = 0
## When the last attack or skill started (-1 before the first).
var _last_request_ms: int = -1
## Classic World's same-spot counters (see [SpotCounter]).
var _spot_attacks := SpotCounter.new(SAME_SPOT_LIMIT)
var _spot_cooltime_skills := SpotCounter.new(SAME_SPOT_COOLTIME_LIMIT)
var _spot_special_skills := SpotCounter.new(SAME_SPOT_SPECIAL_LIMIT)
## Classic World's skill reuse map (CUserLocal +19048): when each skill can be used again, by skill id.
var _skill_reuse_until_ms: Dictionary[int, int] = {}
## When the unusable-weapon message was last shown (CUserLocal +18796).
## True when the character holds no weapon (and attacks with [constant BAREHANDS]).
var barehanded: bool = false
## While the chat input has the keyboard, the character reads no keys.
var keys_blocked: bool = false
## On a field of type 218 (the Truth Booth, field.md "Field types"): no moving, jumping, attacking, skills, portals or
## pickups; items and NPCs still work.
var frozen_field: bool = false
## Held actions ignored until a field time (a press that closed the chat box; [method hold_off]).
var _held_off: Dictionary[StringName, int] = {}
## A portal teleport waiting for the next update (CUserLocal +0x2B18), where it lands, and until when another
## can't start (+0x2B2C).
var _teleport_pending: bool = false
var _teleport_target := Vector2i.ZERO
var _teleport_cooldown_until_ms: int = 0


## Creates the controller in [param space] and stands the character at ([param x], [param y]), dropping it
## onto the foothold below.
func spawn(space: PhysicalSpace, x: int, y: int) -> void:
	controller = PlayerMovementController.new(space)
	var below: Array = space.find_foothold_below(x, y)
	controller.place(x, below[1] if below[0] != null else y, 0.0, 0.0, 0, below[0])
	avatar = Avatar.new()
	# The avatar draws through a group, so Dark Sight's alpha and the hit flash apply to the composed character.
	_avatar_group.name = &"AvatarGroup"
	add_child(_avatar_group)
	_avatar_group.add_child(avatar)
	_dress()
	avatar.show_move_action(controller.move_action)
	avatar.once_frame_reached.connect(_on_attack_frame)
	controller.landed_hard.connect(_on_landed_hard)
	# CW plays the jump sound (live, confirmed by the user).
	controller.jumped.connect(func() -> void: Sfx.play(self, "Game/Jump"))
	_track(controller)


## Runs one logic tick at field time [param now_ms]: attacks [param mobs] while the attack key is held,
## samples the held directions (ignored while an attack plays), moves, enters touched portals and lands a
## pending portal teleport, then advances the avatar.
func tick(elapsed_ms: int, now_ms: int = 0, mobs: Array[Mob] = []) -> void:
	_now_ms = now_ms
	# At 0 HP the move action turns dead (immediately, even in the air: physics goes on) and back to standing once
	# HP returns (decomp/spec/field.md "Death and revive" 1).
	controller.dead = stats.hp <= 0
	if not _sub_skills.is_empty():
		_fire_sub_skills(now_ms, mobs)
	_step_dash()
	if _is_held(&"attack") and not is_stunned():
		try_attack(now_ms, mobs)
	elif not keys_blocked and not frozen_field:
		var held_skill: int = get_held_skill.call()
		if held_skill != 0:
			try_skill(held_skill, now_ms, mobs)
	var vertical: int = int(_is_held(&"move_down")) - int(_is_held(&"move_up"))
	if sitting:
		# Left / Right stand the character up (500 ms after the last request); Up / Down don't.
		if (_is_held(&"move_left") or _is_held(&"move_right")) and _can_request_sit():
			stand_up()
		else:
			controller.set_input(0, 0)
			controller.work(elapsed_ms)
			avatar.show_action(&"sit", MoveAction.is_facing_left(controller.move_action))
			avatar.advance(elapsed_ms, false)
			_sync_after_tick()
			return
	if is_stunned():
		controller.set_input(0, 0)
	elif avatar.is_playing_once():
		# Holding down keeps a prone stab prone, so the next swing is a prone stab again.
		var prone: bool = MoveAction.get_action(controller.move_action) == MoveAction.PRONE
		controller.set_input(0, 1 if prone and vertical > 0 else 0)
	else:
		controller.set_input(
				int(_is_held(&"move_right")) - int(_is_held(&"move_left")), vertical)
	controller.work(elapsed_ms)
	if not controller.dead and not is_stunned():
		_enter_touched_portal()
		_enter_key_portal()
	_land_teleport()
	avatar.show_move_action(controller.move_action)
	avatar.advance(elapsed_ms, controller.input_y != 0)
	_place_quest_bulb()
	_place_disease_art()
	_sync_after_tick()


func _process(delta: float) -> void:
	super._process(delta)
	# Shots are drawn at the frame's time, which trails the last tick like the rest of the field.
	if _clock != null:
		_update_shots(_now_ms - roundi(_clock.get_render_blend() * GameClockNode.TICK_MS))
	if is_instance_valid(_top_anchor):
		_top_anchor.position = global_position


## Starts a basic attack at [param now_ms] unless one is playing or the character is climbing or dead
## (CUserLocal::HandleAttackKey, Classic World 0x142917150): the mobs it reaches take the damage of
## [method DamageFormulas.roll_attack] when the swing lands, or when the shot arrives.
##
## A ranged weapon with ammunition, while not lying down, first tries a melee attack that reaches at most
## 65 px; when no mob is in reach it shoots instead, unless it is a bow or crossbow in the air (those swing
## anyway). A claw in the air throws straight away.
##
## Nothing refuses a player's attack: without a weapon it attacks barehanded ([constant BAREHANDS]), and a
## weapon whose requirements aren't met still swings, adding no weapon attack. Each melee try and shot counts on
## the same-spot limiter ([method _check_same_spot]).
func try_attack(now_ms: int, mobs: Array[Mob]) -> void:
	if not _can_attack(now_ms) or refuse_while_morphed():
		return
	CharacterAttack.speed_bonus = _get_booster_bonus()
	# In Dark Sight the attack key only asks to leave it (combat.md 1.5).
	if is_in_dark_sight():
		if not _dark_sight_cancel_sent:
			_dark_sight_cancel_sent = true
			_send(Packet.skill_cancel(TemporaryStats.DARK_SIGHT_SKILL))
		return
	var facing_left: bool = MoveAction.is_facing_left(controller.move_action)
	var prone: bool = MoveAction.get_action(controller.move_action) == MoveAction.PRONE
	var swing: CharacterAttack.Swing
	_bullet_used = find_bullet(1) if not prone else []
	bullet = get_bullet(_bullet_used)
	if bullet != null:
		var airborne: bool = controller.foothold == null or controller.jump_requested
		var claw: bool = WeaponAttack.get_weapon_type(weapon.id) == WeaponAttack.WeaponType.CLAW
		swing = _shoot_after_melee_try(mobs, facing_left, not (claw and airborne), airborne and not claw)
	elif _check_same_spot(null, 0):
		swing = CharacterAttack.start(weapon, avatar, shown_position, facing_left, prone, mobs,
				ClientRandom.character, stats)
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
## Stunned (buffs.md 9): no moving, jumping, attacking, skills, portals, sitting or pickup, all silent.
func is_stunned() -> bool:
	return stats.temporary.has_stat(TemporaryStats.STUN)


func try_skill(skill_id: int, now_ms: int, mobs: Array[Mob]) -> void:
	# Sealed, stunned or sitting: every skill use is refused silently (buffs.md 9; skills.md 5.6); so is any use on a
	# Truth Booth field, whatever path it comes from (key or skill window).
	if stats.temporary.has_stat(TemporaryStats.SEAL) or is_stunned() or sitting or frozen_field \
			or refuse_while_morphed():
		return
	if TemporaryStats.is_buff_skill(skill_id):
		_try_buff(skill_id, now_ms)
		return
	if skill_id in SkillData.TELEPORT_SKILLS:
		_try_teleport_skill(skill_id, now_ms)
		return
	if skill_id == SkillData.HEAL:
		_try_heal(now_ms, mobs)
		return
	var skill_level: int = stats.get_skill_level(skill_id)
	var skill: SkillData = Assets.skill(skill_id) if skill_level > 0 else null
	# Attack skills may cut a playing attack short; Three Snails can't (skills.md 5.7 table; Phase 3 audit LIF-07).
	var during_action: bool = skill != null and skill.id != SkillData.THREE_SNAILS
	if skill == null or not _passes_field_gate(skill, now_ms) or not _can_attack(now_ms, true, during_action):
		return
	var kind: SkillData.AttackKind = skill.get_attack_kind()
	if kind == SkillData.AttackKind.NONE:
		return
	# Rush can't be used again while its dash runs (skills.md 25).
	if skill.is_rush() and is_dashing():
		return
	CharacterAttack.speed_bonus = _get_booster_bonus()
	# CW's order (skills.md 5): the cooldowns, the weapon, the state, the air and rope test, the cost, then the Final
	# Attack check.
	if now_ms < int(_skill_reuse_until_ms.get(skill_id, now_ms)):
		return
	# Then the server cooldown (Rush's 2 s; skills.md 5.4, 11).
	if skill_cooldowns.has(skill_id):
		_show_refusal(COOLDOWN_MESSAGE, now_ms)
		return
	# Teleport's 120 ms lockout blocks only process-8 skills (skills.md 5.4; none live).
	if TELEPORT_LOCKOUT_PROCESS in skill.get_process_types() \
			and (_now_ms - _teleport_cooldown_until_ms < 0 or _teleport_pending):
		return
	if not _fits_skill_weapon(skill, now_ms):
		return
	# The air test (skills.md 5.7): off a foothold or with a jump pending (a rope or ladder counts) only skills with
	# marker 22 / 52 go on, silently refused otherwise; one that passes but is on a rope or ladder shows SP 2688.
	if (controller.foothold == null or controller.jump_requested) and not skill.can_use_in_air():
		return
	if controller.ladder_rope != null:
		_show_notice(ROPE_MESSAGE, now_ms)
		return
	var legacy: bool = skill.id == SkillData.THREE_SNAILS
	if legacy and not _check_same_spot(skill, skill_level):
		return
	if not legacy and not _can_count_same_spot(skill):
		return
	if not _can_pay(skill, skill_level, now_ms):
		return
	# A Final Attack goes only while CTS 101 names it: by hand it fails silently (skills.md 5.10, 43).
	if skill.is_final_attack() and stats.temporary.get_n(TemporaryStats.FINAL_ATTACK) != skill_id:
		return
	var hp_cost: int = skill.get_value(skill_level, "hpCon")
	var mp_cost: int = skill.get_value(skill_level, "mpCon")
	var facing_left: bool = MoveAction.is_facing_left(controller.move_action)
	var prone: bool = MoveAction.get_action(controller.move_action) == MoveAction.PRONE
	var swing: CharacterAttack.Swing
	match kind:
		SkillData.AttackKind.MAGIC:
			if skill.id == SkillData.THREE_SNAILS and prone:
				swing = CharacterAttack.start(weapon, avatar, shown_position, facing_left, true, mobs,
						ClientRandom.character, stats)
			elif skill.get_process_type() == SkillData.BOX_MAGIC_PROCESS:
				swing = CharacterAttack.cast_area(weapon, avatar, shown_position, facing_left, mobs,
						ClientRandom.character, skill, skill_level, stats.job)
			else:
				swing = CharacterAttack.cast(weapon, avatar, shown_position, facing_left, mobs,
						ClientRandom.character, skill, skill_level, stats.job, controller.space, controller.group)
		SkillData.AttackKind.SHOOT:
			var needed: int = skill.get_value(skill_level, "bulletConsume")
			if needed <= 0:
				needed = maxi(skill.get_value(skill_level, "bulletCount"), 1)
			_bullet_used = find_bullet(needed) if not prone else []
			bullet = get_bullet(_bullet_used)
			if bullet == null and not prone and WeaponAttack.is_shoot_weapon(weapon):
				_show_notice(NO_STARS_MESSAGE if WeaponAttack.get_weapon_type(weapon.id) \
						== WeaponAttack.WeaponType.CLAW else NO_ARROWS_MESSAGE, now_ms)
			if bullet != null:
				var shot_range: int = skill.get_value(skill_level, "range")
				shot_range = (shot_range + _get_shoot_range_bonus(true) if shot_range > 0
						else WeaponAttack.get_shoot_range(weapon) + _get_shoot_range_bonus(false))
				swing = CharacterAttack.shoot_skill(weapon, avatar, shown_position, facing_left, mobs,
						ClientRandom.character, bullet, controller.space, controller.group, stats.job, skill,
						skill_level, shot_range)
			elif _check_same_spot(null, 0):
				# Without ammunition the legacy melee goes instead, counted like a basic attack (combat.md 24-26).
				swing = CharacterAttack.start(weapon, avatar, shown_position, facing_left, prone, mobs,
						ClientRandom.character, stats)
		_:
			if skill.is_rush():
				swing = CharacterAttack.rush(weapon, avatar, shown_position, facing_left, mobs,
						ClientRandom.character, skill, skill_level, stats.job)
				if swing != null:
					_start_rush_dash(skill.get_value(skill_level, "range"), facing_left)
			else:
				swing = CharacterAttack.start(weapon, avatar, shown_position, facing_left, false, mobs,
						ClientRandom.character, stats, -1, true, skill, skill_level)
	if swing == null:
		return
	if swing.skill != null:
		stats.hp -= hp_cost
		stats.mp -= mp_cost
		# Each Final Attack cast clears CTS 101; the server sets it again for the next proc (skills.md 42).
		if skill.is_final_attack():
			stats.temporary.reset_stat(TemporaryStats.FINAL_ATTACK, skill_id)
		_play_owned_effect(skill.effect, not facing_left, SKILL_EFFECT_Z)
		if not legacy:
			_check_same_spot(skill, skill_level)
		# The old magic path counts from the end of the action at its base speed (0x14292F930, level 0, so no
		# cooltime); the engine adds the delay to a time of its context that isn't identified (step 50000005),
		# taken as the start.
		_skill_reuse_until_ms[skill_id] = (now_ms + avatar.get_action_duration(swing.action_name)
				+ skill.get_reuse_delay(0) if legacy else now_ms + skill.get_reuse_delay(skill_level))
	_play_swing(swing, now_ms)


## Uses buff or toggle skill [param skill_id] (decomp/spec/skills.md 5, 13, 19-20): the client sets no stat
## itself; it plays the skill's action (its first "action", none without one) and effect, sends the request through
## no other buff request for [constant BUFF_REQUEST_GAP_MS] and spends the cost locally; the server's answer sets
## the stats. Buffs work in the air and on ladders and ropes (posing "ladder2" / "rope2" there). Refused: while dead
## (not while another action plays: CW has no action gate for buffs); silently within the reuse delay; with a message on the server cooldown or a weapon the
## skill doesn't take; with the cost message without the HP / MP ([method _can_pay]). A toggle that is on
## sends only the cancel, free. Iron Body and Magic Armor draw an afterimage instead of an effect.
func _try_buff(skill_id: int, now_ms: int) -> void:
	var skill_level: int = stats.get_skill_level(skill_id)
	var skill: SkillData = Assets.skill(skill_id) if skill_level > 0 else null
	# No action gate: only the skill's reuse delay and the request gate limit buffs (skills.md 5, 42).
	if skill == null or MoveAction.get_action(controller.move_action) == MoveAction.DEAD:
		return
	# Before the toggle step: a banned Dark Sight can't be recast off here either.
	if not _passes_field_gate(skill, now_ms):
		return
	if now_ms < _buff_request_until_ms or now_ms < int(_skill_reuse_until_ms.get(skill_id, now_ms)):
		return
	if skill_cooldowns.has(skill_id):
		_show_refusal(COOLDOWN_MESSAGE, now_ms)
		return
	if not _fits_skill_weapon(skill, now_ms):
		return
	# Buffs and toggles go through the same-spot limiter like engine skills: pre-checked here, counted when used
	# (combat.md 24-26).
	if not _can_count_same_spot(skill):
		return
	_skill_reuse_until_ms[skill_id] = now_ms + skill.get_reuse_delay(skill_level)
	if skill_id in TemporaryStats.TOGGLES and not stats.temporary.get_stats_of(skill_id).is_empty():
		_send(Packet.skill_cancel(skill_id))
		return
	if not _can_pay(skill, skill_level, now_ms):
		return
	var hp_cost: int = skill.get_value(skill_level, "hpCon")
	var mp_cost: int = skill.get_value(skill_level, "mpCon")
	_buff_request_until_ms = now_ms + BUFF_REQUEST_GAP_MS
	_last_request_ms = now_ms
	var facing_left: bool = MoveAction.is_facing_left(controller.move_action)
	if AFTERIMAGE_SKILLS.has(skill_id):
		_play_afterimage(AFTERIMAGE_SKILLS[skill_id])
	var action: StringName = StringName(skill.actions[0]) if not skill.actions.is_empty() else &""
	if action != &"" and controller.ladder_rope != null:
		action = LADDER_BUFF_ACTION if controller.ladder_rope.is_ladder else ROPE_BUFF_ACTION
	if action != &"":
		avatar.play_once(action, facing_left)
	_play_owned_effect(skill.effect, not facing_left, SKILL_EFFECT_Z)
	stats.hp -= hp_cost
	stats.mp -= mp_cost
	var at: Vector2i = controller.get_position()
	_check_same_spot(skill, skill_level)
	_play_skill_use(skill_id, skill_level)
	_send(Packet.skill_use(skill_id, skill_level, at.x, at.y))


## Heal (skills.md 28): the request gap, no one-time action, not on a rope or ladder, not dead (all silent); MP short
## shows its message. It casts a magic attack on the undead in its box ([method CharacterAttack.cast_heal], the pool
## damage of [method DamageFormulas.roll_heal]), then sends the skill-use request (party mask 0 alone); the healing
## is the server's. No reuse delay.
func _try_heal(now_ms: int, mobs: Array[Mob]) -> void:
	var skill_level: int = stats.get_skill_level(SkillData.HEAL)
	var skill: SkillData = Assets.skill(SkillData.HEAL) if skill_level > 0 else null
	if skill == null or not _can_attack(now_ms) or not _passes_field_gate(skill, now_ms) \
			or not _fits_skill_weapon(skill, now_ms) or not _can_pay(skill, skill_level, now_ms):
		return
	var facing_left: bool = MoveAction.is_facing_left(controller.move_action)
	var swing: CharacterAttack.Swing = CharacterAttack.cast_heal(weapon, avatar, shown_position, facing_left, mobs,
			ClientRandom.character, skill, skill_level, stats.job, ClientRandom.attacks)
	if swing == null:
		return
	stats.mp -= skill.get_value(skill_level, "mpCon")
	_play_owned_effect(skill.effect, not facing_left, SKILL_EFFECT_Z)
	_play_swing(swing, now_ms)
	var at: Vector2i = controller.get_position()
	_send(Packet.skill_use(SkillData.HEAL, skill_level, at.x, at.y))


## Teleport (skills.md 44-49): the arrow keys give the direction (none: it fails); the target is found by
## [method _find_teleport_target]; then the Teleport effect plays at the origin, the skill-use request goes out with
## the position before the jump, a 120 ms lockout starts, and the character moves there on the next frame. No
## exclusive-request gap and no reuse delay.
func _try_teleport_skill(skill_id: int, now_ms: int) -> void:
	var skill_level: int = stats.get_skill_level(skill_id)
	var skill: SkillData = Assets.skill(skill_id) if skill_level > 0 else null
	if skill == null or MoveAction.get_action(controller.move_action) == MoveAction.DEAD or _teleport_pending \
			or _now_ms - _teleport_cooldown_until_ms < 0 or not _passes_field_gate(skill, now_ms):
		return
	var dx: int = int(_is_held(&"move_right")) - int(_is_held(&"move_left"))
	var dy: int = int(_is_held(&"move_down")) - int(_is_held(&"move_up"))
	if controller.reversed_controls:
		dx = -dx
		dy = -dy
	if dx == 0 and dy == 0:
		return
	if not _can_pay(skill, skill_level, now_ms):
		return
	var at: Vector2i = controller.get_position()
	var distance: int = skill.get_value(skill_level, "range")
	var target: Variant = null
	# With a horizontal and a vertical key held, up / down wins when it has a landing (the user's choice; CW always
	# goes horizontally, skills.md 45); a vertical move that would land in place doesn't count.
	if dx != 0 and dy != 0:
		target = _find_teleport_target(distance, 0, dy)
		if target != null and (target as Vector2i).y == at.y - 1:
			target = null
	if target == null:
		target = _find_teleport_target(distance, dx, dy)
	if target == null:
		return
	stats.mp -= skill.get_value(skill_level, "mpCon")
	var effects: SpriteAnimationSetData = Assets.basic_effects()
	if effects != null:
		OneShotEffect.play(self, effects.get_animation(TELEPORT_EFFECT), Vector2.ZERO)
	_play_skill_use(skill_id, skill_level)
	_send(Packet.skill_use(skill_id, skill_level, at.x, at.y))
	_teleport_cooldown_until_ms = now_ms + TELEPORT_COOLDOWN_MS
	_teleport_pending = true
	_teleport_target = target


## Where Teleport lands (skills.md 46-48), or null: horizontally range px along [param dx] on the nearer foothold
## within 80 px below or above (ties below); when neither is there it walks back toward the character in growing
## steps (2, 4, 6 … px) for one below (failing past the character), nudged 10 px in when within 5 px of that
## foothold's far end (Phase 4 audit P4-11); up, the foothold below (x, y − range), different from the current one
## and above it; down, the floor at or above (x, y + range), different and not above it. The landing is the
## foothold's height − 1.
func _find_teleport_target(distance: int, dx: int, dy: int) -> Variant:
	var space: PhysicalSpace = controller.space
	var x: int = int(controller.x)
	var y: int = int(controller.y)
	var current: Foothold = controller.foothold
	if dx != 0:
		var tx: int = x + distance * dx
		var below: Array = space.find_foothold_below(tx, y, y + TELEPORT_SEARCH)
		var above: Array = space.find_floor_at_or_above(tx, y, y - TELEPORT_SEARCH)
		if below[0] != null and (above[0] == null or int(below[1]) - y <= y - int(above[1])):
			return Vector2i(tx, int(below[1]) - 1)
		if above[0] != null:
			return Vector2i(tx, int(above[1]) - 1)
		var step: int = TELEPORT_STEP
		while true:
			tx -= step * dx
			step += TELEPORT_STEP
			if (tx - x) * dx < 0:
				return null
			below = space.find_foothold_below(tx, y, y + TELEPORT_SEARCH)
			if below[0] == null:
				continue
			var foothold: Foothold = below[0]
			if dx > 0 and foothold.x2 - tx <= TELEPORT_EDGE:
				tx -= TELEPORT_NUDGE
			elif dx < 0 and tx - foothold.x1 <= TELEPORT_EDGE:
				tx += TELEPORT_NUDGE
			else:
				return Vector2i(tx, int(below[1]) - 1)
			# The nudged x searches again for the foothold below it (P4-14).
			below = space.find_foothold_below(tx, y, y + TELEPORT_SEARCH)
			if below[0] == null:
				return null
			return Vector2i(tx, int(below[1]) - 1)
	if dy < 0:
		var up: Array = space.find_foothold_below(x, y - distance)
		if up[0] != null and up[0] != current and int(up[1]) < y:
			# CW cancels the vertical move when nothing blocks the line from the landing down to the character
			# (IsLineClear; skills.md 47): it lands where it stands.
			if space.find_line_block(x, int(up[1]) - 1, x, y - 1, controller.group).is_empty():
				return Vector2i(x, y - 1)
			return Vector2i(x, int(up[1]) - 1)
		return null
	var down: Array = space.find_floor_at_or_above(x, y + distance)
	if down[0] != null and down[0] != current and int(down[1]) >= y:
		return Vector2i(x, int(down[1]) - 1)
	return null


## A snapshot of the character in its current pose that grows to [constant AFTERIMAGE_SCALE] times its size and
## fades out over [param duration_ms], where the character stood.
func _play_afterimage(duration_ms: int) -> void:
	var snapshot := Avatar.new()
	snapshot.set_parts(avatar.parts, Assets.avatar_layers())
	snapshot.show_action(avatar.action if avatar.action != &"" else &"stand1",
			MoveAction.is_facing_left(controller.move_action))
	# Faded as one picture, over the character (a live v83 recording).
	var group := CanvasGroup.new()
	group.position = position
	group.add_child(snapshot)
	get_parent().add_child(group)
	var seconds: float = duration_ms / 1000.0
	var tween: Tween = group.create_tween().set_parallel()
	tween.tween_property(group, ^"scale", Vector2(AFTERIMAGE_SCALE, AFTERIMAGE_SCALE), seconds)
	# self_modulate: the group's modulate would also fade each part, squaring the fade.
	tween.tween_property(group, ^"self_modulate:a", 0.0, seconds)
	tween.chain().tween_callback(group.queue_free)


## Whether the weapon passes [param skill]'s weapon list (skills.md 5.5): an empty list passes anything, bare hands
## and weapons the character can't use included; bare hands count as type 39. A failing list shows its message.
func _fits_skill_weapon(skill: SkillData, now_ms: int) -> bool:
	var weapon_type: int = WeaponAttack.get_weapon_type(weapon.id) if weapon != null \
			else WeaponAttack.get_weapon_type(BAREHANDS)
	if skill.fits_weapon(weapon_type):
		return true
	var bare: bool = weapon == null or weapon.id == BAREHANDS
	_show_notice(NO_WEAPON_MESSAGE if bare else WRONG_WEAPON_MESSAGE, now_ms)
	return false


## The first Use-tab stack, in slot order, of ammunition for the weapon (bows 2060xxx, crossbows 2061xxx, claws
## 207xxxx) holding at least [param count] whose level requirement the character meets (items.md "Ammo" 2):
## [slot, item id, count], empty when there is none or the weapon doesn't shoot. Under Soul Arrow a bow or
## crossbow looks for no ammo at all: slot, id and count are 0 (items.md "Ammo" 5).
func find_bullet(count: int) -> Array:
	if not WeaponAttack.is_shoot_weapon(weapon):
		return []
	var weapon_type: int = WeaponAttack.get_weapon_type(weapon.id)
	if is_soul_arrow_on():
		return [0, 0, 0]
	var slots: Dictionary = inventory.get(ItemData.Tab.USE, {})
	var order: Array = slots.keys()
	order.sort()
	for slot: int in order:
		var item_id: int = int(slots[slot][0])
		if not _is_ammo_for(weapon_type, item_id) or int(slots[slot][1]) < count:
			continue
		var item: ItemData = Assets.item(item_id)
		if item != null and stats.level < int(item.info.get("reqLevel", 0)):
			continue
		if Assets.bullet(item_id) != null:
			return [slot, item_id, count]
	return []


## Whether Soul Arrow is on for the worn bow or crossbow.
func is_soul_arrow_on() -> bool:
	return stats.temporary.has_stat(TemporaryStats.SOUL_ARROW) and weapon != null \
			and WeaponAttack.get_weapon_type(weapon.id) in SOUL_ARROW_WEAPONS


## The projectile [param used] ([method find_bullet]'s answer) shoots, or null. Under Soul Arrow it is a stand-in
## with no attack that flies Soul Arrow's own "ball" (a shooting skill's ball still wins; items.md "Ammo" 6).
func get_bullet(used: Array) -> BulletData:
	if used.is_empty():
		return null
	if int(used[1]) != 0:
		return Assets.bullet(int(used[1]))
	var soul_arrow: SkillData = Assets.skill(stats.temporary.get_reason(TemporaryStats.SOUL_ARROW))
	if soul_arrow == null:
		return null
	var stand_in := BulletData.new()
	stand_in.animation = soul_arrow.get_ball(stats.get_skill_level(soul_arrow.id))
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
	show_message.call(text)


## The map's skill gate (skills.md 5.2): movement skills on a "Limit Skill" map, skills the map's "noSkill" bans
## (by id or the skill's job level) and, on an "only movement skills" map, every other skill are refused with
## a chat error line.
func _passes_field_gate(skill: SkillData, now_ms: int) -> bool:
	var limit: int = map_info.field_limit if map_info != null else 0
	var moving: bool = is_movement_skill(skill)
	if moving and limit & MapInfoData.FieldLimit.LIMIT_MOVE_SKILLS:
		_show_notice(FIELD_SKILL_MESSAGE, now_ms)
		return false
	if map_info != null and is_banned_by_no_skill(map_info.properties.get("noSkill", {}), skill.id):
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
		show_message.call(text)


## Whether the character can pay [param skill]'s cost at [param skill_level] (skills.md 8): HP above "hpCon", MP at
## least "mpCon", the item cost held; otherwise the matching message (at most every 2 s).
func _can_pay(skill: SkillData, skill_level: int, now_ms: int) -> bool:
	var hp_cost: int = skill.get_value(skill_level, "hpCon")
	var text: String = ""
	if hp_cost > 0 and hp_cost >= stats.hp:
		text = NO_HP_MESSAGE
	elif skill.get_value(skill_level, "mpCon") > stats.mp:
		text = NO_MP_MESSAGE
	elif not _has_item_cost(skill, skill_level):
		var item: ItemData = Assets.item(skill.get_value(skill_level, "itemCon"))
		text = NO_ITEM_MESSAGE % (item.item_name if item != null else "")
	if text.is_empty():
		return true
	if now_ms - _last_cost_message_ms >= COST_MESSAGE_GAP_MS:
		_last_cost_message_ms = now_ms
		show_message.call(text)
	return false


## Whether the inventory holds [param skill]'s item cost at [param skill_level] ("itemConNo" of "itemCon"; Three
## Snails' shell), or the skill has none (skills.md 8).
func _has_item_cost(skill: SkillData, skill_level: int) -> bool:
	var item_id: int = skill.get_value(skill_level, "itemCon")
	if item_id <= 0:
		return true
	var held: int = 0
	@warning_ignore("integer_division")
	for entry: Array in inventory.get(item_id / 1000000, {}).values():
		if int(entry[0]) == item_id:
			held += int(entry[1])
	return held >= skill.get_value(skill_level, "itemConNo", 1)


## Whether the character is in Dark Sight (DarkSight with reason 4001001).
func is_in_dark_sight() -> bool:
	return stats.temporary.get_reason(TemporaryStats.DARK_SIGHT) == TemporaryStats.DARK_SIGHT_SKILL


## The temporary stats changed (the server's set or reset): the totals, the shoe and the Dark Sight look follow.
func apply_temporary_change() -> void:
	if not is_in_dark_sight():
		_dark_sight_cancel_sent = false
	apply_stat_change({})
	_update_flash()
	_update_morph()


## Whether a morph item's transformation is on.
func is_morphed() -> bool:
	return stats.temporary.has_stat(TemporaryStats.MORPH)


## Shows the Morph stat's transformation (or the character again): on a change the character stands up, fades in
## and plays the transformation puff (no sound); not on map entry (avatar.md "Transformed characters").
func _update_morph() -> void:
	var shown: MorphData = Assets.morph(stats.temporary.get_n(TemporaryStats.MORPH)) if is_morphed() else null
	if shown == avatar.morph:
		_morph_known = true
		return
	var entering: bool = not _morph_known
	_morph_known = true
	avatar.set_morph(shown, not entering)
	_update_shoe()
	if entering:
		return
	if sitting:
		stand_up()
	var effects: SpriteAnimationSetData = Assets.basic_effects()
	if effects != null:
		var effect: String = TRANSFORM_ON_LADDER_EFFECT if controller.ladder_rope != null else TRANSFORM_EFFECT
		OneShotEffect.play(self, effects.get_animation(effect), Vector2.ZERO,
				not MoveAction.is_facing_left(controller.move_action))


## Refuses an action while transformed, with SP 2464 in the chat; true when refused.
func refuse_while_morphed() -> bool:
	if not is_morphed():
		return false
	show_message.call(MORPH_BLOCKED)
	return true


## The server ended skill [param skill_id]'s cooldown, which also ends its reuse delay.
func end_skill_cooldown(skill_id: int) -> void:
	_skill_reuse_until_ms.erase(skill_id)


## Counts an attack (with [param skill] at [param skill_level], or none) on Classic World's same-spot counters
## where the character stands (CUserLocal::CheckAttackSamePos 0x142929AF0): the main one, plus the cooltime one
## for a skill with a "cooltimeMS" and the special one for [constant SAME_SPOT_SPECIAL_SKILLS]. Every counter is
## counted, and the attack is refused (false) when any of them refuses it.
func _check_same_spot(skill: SkillData, skill_level: int) -> bool:
	var at: Vector2i = controller.get_position()
	var allowed: bool = _spot_attacks.check(at)
	if skill != null and skill.get_value(skill_level, "cooltimeMS") > 0:
		allowed = _spot_cooltime_skills.check(at) and allowed
	if skill != null and skill.id in SAME_SPOT_SPECIAL_SKILLS:
		allowed = _spot_special_skills.check(at) and allowed
	return allowed


## The skill engine's same-spot pre-check for [param skill] (step 10000015, 0x142929EC0): the main and special
## counters must have a count to spare; nothing is counted.
func _can_count_same_spot(skill: SkillData) -> bool:
	var at: Vector2i = controller.get_position()
	return _spot_attacks.can_count(at) and (skill.id not in SAME_SPOT_SPECIAL_SKILLS
			or _spot_special_skills.can_count(at))


## True when the character can start an attack at [param now_ms]: none is playing, the last started at least
## [constant REQUEST_GAP_MS] ago, and it isn't dead or climbing ([param rope_allowed]: skills test the rope later,
## after the air test).
func _can_attack(now_ms: int, rope_allowed: bool = false, during_action: bool = false) -> bool:
	if _last_request_ms >= 0 and now_ms - _last_request_ms < REQUEST_GAP_MS:
		return false
	return not ((avatar.is_playing_once() and not during_action) or (controller.ladder_rope != null and not rope_allowed)
			or MoveAction.get_action(controller.move_action) == MoveAction.DEAD)


## A ranged weapon's basic attack: a melee try reaching at most 65 px when [param melee_first] (kept without a
## mob in reach when [param keep_melee]), else, or when it found no mob, a shot.
func _shoot_after_melee_try(mobs: Array[Mob], facing_left: bool, melee_first: bool,
		keep_melee: bool) -> CharacterAttack.Swing:
	if melee_first:
		if not _check_same_spot(null, 0):
			return null
		var swing: CharacterAttack.Swing = CharacterAttack.start(weapon, avatar, shown_position, facing_left,
				false, mobs, ClientRandom.character, stats, CharacterAttack.SHOT_START, keep_melee)
		if swing == null or not swing.abandoned:
			return swing
	if not _check_same_spot(null, 0):
		return null
	return CharacterAttack.shoot(weapon, avatar, shown_position, facing_left, mobs, ClientRandom.character,
			bullet, controller.space, controller.group, stats.job, _get_shoot_range_bonus(false))


## The range passives add to shots (CSkillInfo::GetShootRange 0x14080EAD0): The Eye of Amazon (3000001) for
## bowmen with a bow or crossbow, Keen Eyes (4000001) for thieves with a claw. A skill with a "range" of its
## own ([param skill_range]) only takes The Eye of Amazon.
func _get_shoot_range_bonus(skill_range: bool) -> int:
	var weapon_type: WeaponAttack.WeaponType = WeaponAttack.get_weapon_type(weapon.id)
	@warning_ignore("integer_division")
	var branch: int = stats.job % 1000 / 100
	var passive: int = 0
	if branch == 3 and weapon_type in [WeaponAttack.WeaponType.BOW, WeaponAttack.WeaponType.CROSSBOW]:
		passive = EYE_OF_AMAZON
	elif branch == 4 and weapon_type == WeaponAttack.WeaponType.CLAW and not skill_range:
		passive = KEEN_EYES
	var level: int = stats.get_skill_level(passive) if passive != 0 else 0
	var data: SkillData = Assets.skill(passive) if level > 0 else null
	return data.get_value(level, "range") if data != null else 0


## Plays [param swing] (if any) started at [param now_ms]: the action, its projectiles, and every line of
## damage queued on the mobs it reaches. The attack goes to the server with its damage (as Classic World's
## attack packets do), which applies it at once.
func _play_swing(swing: CharacterAttack.Swing, now_ms: int) -> void:
	if swing == null:
		return
	var facing_left: bool = MoveAction.is_facing_left(controller.move_action)
	avatar.play_once(swing.action_name, facing_left, swing.delay_scale)
	# The weapon's swing sound (its info/sfx; barehands without a weapon) plays when the afterimage does (audio.md 12;
	# Phase 3 audit AUD-03), at once for a weapon without one.
	var sfx: String = str(weapon.info.get("sfx", "")) if weapon != null else "barehands"
	_swing_sfx = "Weapon/%s/Attack" % sfx if not sfx.is_empty() else ""
	if _afterimage == null and not _swing_sfx.is_empty():
		Sfx.play(self, _swing_sfx)
		_swing_sfx = ""
	# Attacking puts the character in the alert stance for 5000 ms, like a hit (the v83 king slime recording: the
	# alert timer reads 4970 the update a prone stab starts, with no hit taken).
	controller.start_alert()
	_last_request_ms = now_ms
	last_attack_area = swing.area
	last_attack_ms = now_ms
	for shot: CharacterAttack.Shot in swing.shots:
		_shots.append([shot, now_ms + shot.start_ms, null])
	# Classic World rolls Power Knockback's "prop" once per attack (QueueDamage step 0x142A00F30).
	var pushed: bool = (swing.skill != null and swing.skill.id == CharacterAttack.POWER_KNOCKBACK
			and ClientRandom.attacks.next() % 100 < swing.skill.get_value(swing.skill_level, "prop"))
	# An attack skill plays its Use as it starts, and its Hit on each mob it hits (else the mob's Damage).
	var hit_sound: String = ""
	if swing.skill != null:
		_play_skill_use(swing.skill.id, swing.skill_level)
		var skill_hit: String = "Skill/%07d/Hit" % swing.skill.id
		if Assets.sound(skill_hit) != null or Assets.sound(skill_hit + "/0") != null:
			hit_sound = skill_hit
	_resolve_targets(swing, now_ms, facing_left, pushed, hit_sound)
	swung.emit(swing)


## Rolls [param swing]'s damage on each target, queues the hits from [param now_ms] and sends the attack packet
## (melee, magic or shoot). A skill with "extraSkillInfo" schedules its sub-skill on the first mob actually hit, at
## that mob's first hit time + the delay (skills.md 26); marker 48 then clears the main hit's damage.
func _resolve_targets(swing: CharacterAttack.Swing, now_ms: int, facing_left: bool, pushed: bool,
		hit_sound: String) -> void:
	var sub: Array[int] = [0, 0]
	if swing.skill != null:
		sub = swing.skill.get_sub_skill()
	var cleared: bool = swing.skill != null \
			and SkillData.CLEARED_DAMAGE_PROCESS in swing.skill.get_process_types()
	var sent_targets: Array = []
	for target_index: int in swing.targets.size():
		var target: CharacterAttack.Target = swing.targets[target_index]
		var lines: Array[DamageFormulas.Line]
		if swing.skill != null and swing.skill.id == SkillData.HEAL:
			# t = the party members healed (the character alone) + the undead hit (combat.md "Heal vs undead").
			lines = DamageFormulas.roll_heal(stats, target.mob.data, ClientRandom.damage, swing.skill, swing.skill_level,
					1 + mini(swing.targets.size(), CharacterAttack.MAX_CANDIDATES), target.mob.temporary)
		elif swing.magic:
			lines = DamageFormulas.roll_magic(stats, target.mob.data, target.line_ms.size(), ClientRandom.damage,
					swing.skill, swing.skill_level, target.mob.temporary)
		else:
			lines = DamageFormulas.roll_attack(stats, weapon.id if weapon != null else 0, swing.action,
					target.mob.data, target.line_ms.size(), ClientRandom.damage, swing.projectile_attack,
					swing.skill, swing.skill_level, target.mob.temporary, target_index)
		var knockback_type: int = 1
		if swing.shots.is_empty() and not swing.magic:
			if swing.skill != null:
				knockback_type = CharacterAttack.get_skill_knockback(swing.skill, weapon, target.mob.data, pushed,
						ClientRandom.attacks)
			else:
				knockback_type = CharacterAttack.roll_knockback(weapon, target.mob.data,
						ClientRandom.attacks)
		if sub[0] != 0 and lines.any(func(line: DamageFormulas.Line) -> bool: return line.damage > 0):
			_sub_skills.append([now_ms + target.line_ms[0] + sub[1], sub[0], swing.skill_level, target.mob,
					facing_left, swing.action])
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
			target.mob.queue_hit(now_ms + target.line_ms[index], lines[index].damage, facing_left,
					target.hit_effect, target.hit_offset, lines[index].critical, knockback_type,
					target.hit_animations, index, hit_sound, numberless[index], target.push_to_x)
			damages.append(lines[index].damage)
			criticals.append(lines[index].critical)
		sent_targets.append({"id": target.mob.object_id, "damage": damages, "critical": criticals,
				"delays": target.line_ms.duplicate()})
	var op: int = Packet.MELEE_ATTACK
	if swing.magic:
		op = Packet.MAGIC_ATTACK
	elif not swing.shots.is_empty():
		op = Packet.SHOOT_ATTACK
	# A shot names the ammunition it used; the server takes it (combat.md "Attack packets").
	var used: Array = _bullet_used if not swing.shots.is_empty() else []
	# A shot under Soul Arrow also names the Soul Arrow skill (items.md "Ammo" 5).
	var soul_arrow: int = stats.temporary.get_reason(TemporaryStats.SOUL_ARROW) \
			if op == Packet.SHOOT_ATTACK and is_soul_arrow_on() else 0
	_send(Packet.attack(op, swing.skill.id if swing.skill != null else 0, swing.skill_level, sent_targets, used,
			soul_arrow))


## Fires the sub-skills whose time has come (scheduled by [method _resolve_targets]) on their mob, if it is still
## there.
func _fire_sub_skills(now_ms: int, mobs: Array[Mob]) -> void:
	for entry: Array in _sub_skills.duplicate():
		if now_ms < int(entry[0]):
			continue
		_sub_skills.erase(entry)
		var mob: Mob = entry[3]
		var skill: SkillData = Assets.skill(int(entry[1]))
		if skill == null or not is_instance_valid(mob):
			continue
		var swing: CharacterAttack.Swing = CharacterAttack.sub_skill(weapon, mob.shown_position, bool(entry[4]),
				mobs, skill, int(entry[2]))
		# The sub-skill's damage takes the triggering action's row: Arrow Bomb's explosion is a shot (P4-05).
		swing.action = int(entry[5])
		_resolve_targets(swing, now_ms, bool(entry[4]), false, "")


## Shows the shots that have left by [param frame_ms], moves them along their flight and removes the ones
## that arrived (the ball, 0x140E38500: straight from its start to its end).
func _update_shots(frame_ms: int) -> void:
	for entry: Array in _shots.duplicate():
		var shot: CharacterAttack.Shot = entry[0]
		var elapsed: int = frame_ms - int(entry[1])
		if elapsed < 0:
			continue
		var view: ProjectileView = entry[2]
		if elapsed >= shot.flight_ms:
			if view != null:
				view.queue_free()
			_shots.erase(entry)
			continue
		if view == null and shot.animation != null and get_parent() != null:
			view = ProjectileView.new()
			view.animation = shot.animation
			view.aim(Vector2(shot.end - shot.start))
			get_parent().add_child(view)
			entry[2] = view
		if view != null:
			view.position = Vector2(shot.start).lerp(Vector2(shot.end), float(elapsed) / maxf(shot.flight_ms, 1.0))


## Where the character's damage numbers show: above the top of its current frame (0x92EC50).
func get_damage_number_point() -> Vector2i:
	return shown_position - Vector2i(0, avatar.get_height())


## Plays the weapon's trail for [param once_action] when it reaches body frame [param index], on the
## character and mirrored with it (mastery set 0 until skills exist).
func _on_attack_frame(once_action: StringName, index: int) -> void:
	if _afterimage == null:
		return
	var trail: SpriteAnimationData = _afterimage.get_trail(0, once_action, index)
	if trail != null:
		OneShotEffect.play(self, trail, Vector2.ZERO, avatar.scale.x < 0.0)
		if not _swing_sfx.is_empty():
			Sfx.play(self, _swing_sfx)
			_swing_sfx = ""


## Tests the map's obstacles (field.md "Obstacles" 4-7): the swept body against their boxes, last to first, the
## first strict overlap hitting: damage d (± d div 10 when d > 10), the obstacle's impulse or ±270 / −270 by the
## character's movement, and the common hit tail (invincibility, blink, hit face, alert) with hit report index −3.
## Ignored while invincible or dead; no roll, defense or stance.
func check_obstacles(obstacles: Array[MapObject]) -> void:
	_obstacles = obstacles
	if obstacles.is_empty() or not body_attack.is_vulnerable() or is_dashing() \
			or MoveAction.get_action(controller.move_action) == MoveAction.DEAD:
		return
	var area: Rect2i = BodyAttack.get_character_area(controller.move_action, shown_position, shown_previous,
			avatar.get_morph_box())
	for index: int in range(obstacles.size() - 1, -1, -1):
		var obstacle: MapObject = obstacles[index]
		if not is_instance_valid(obstacle):
			continue
		var box: Rect2i = obstacle.get_obstacle_box()
		if box.size == Vector2i.ZERO or not area.intersects(box):
			continue
		var damage: int = obstacle.get_obstacle_damage()
		if damage > 10:
			@warning_ignore("integer_division")
			damage = randi_range(damage - damage / 10, damage + damage / 10)
		if damage <= 0:
			return
		var impulse: Variant = obstacle.get_obstacle_impulse()
		if impulse == null:
			var moved: Vector2i = shown_position - shown_previous
			impulse = Vector2i(signi(moved.x) * OBSTACLE_SPEED, -OBSTACLE_SPEED if moved.y <= 0 else 0)
		_take_damage([DamageFormulas.Result.HIT, damage], 0, [0, OBSTACLE_ATTACK_INDEX])
		controller.add_impact(float((impulse as Vector2i).x), float((impulse as Vector2i).y))
		return


## Tests whether the character touches one of [param mobs] and gets knocked back, then counts the
## invulnerability down; call after [method tick].
func check_mob_touch(mobs: Array[Mob]) -> void:
	if body_attack.is_vulnerable() and MoveAction.get_action(controller.move_action) != MoveAction.DEAD:
		var area: Rect2i = BodyAttack.get_character_area(controller.move_action, shown_position, shown_previous,
				avatar.get_morph_box())
		for mob: Mob in mobs:
			# In Dark Sight touch does nothing (combat.md 27; no live mob ignores it).
			if is_in_dark_sight() and not mob.data.info.get("ignoreDarksightBodyAttack", false):
				continue
			if mob.has_body_attack() and _touches_any(area, mob.get_touch_areas()):
				_on_mob_touched(mob)
				break
	body_attack.update()
	controller.count_down_alert()
	_update_flash()


## Flashes the avatar while invulnerable after a hit (not after a miss, nor while dead); the counter only runs
## while flashing (CUser 0x930B27).
func _update_flash() -> void:
	var dark: bool = false
	if MoveAction.get_action(controller.move_action) != MoveAction.DEAD and body_attack.timer_ms > 0:
		_flash_ticks += 1
		dark = BodyAttack.is_flash_dark(_flash_ticks)
	var color: Color = BodyAttack.FLASH_COLOR if dark else Color.WHITE
	color.a = DARK_SIGHT_ALPHA if is_in_dark_sight() else 1.0
	# self_modulate: a CanvasGroup's modulate also reaches its children, so it would apply twice (0x80 → ¼).
	_avatar_group.self_modulate = color


func _touches_any(area: Rect2i, mob_areas: Array[Rect2i]) -> bool:
	for mob_area: Rect2i in mob_areas:
		if BodyAttack.touches(area, mob_area):
			return true
	return false


## Takes a mob's touch (CUserLocal::SetDamaged): it can miss or be guarded
## ([method DamageFormulas.roll_hit_taken]); a hit deals damage and knocks the character back. Under a Cleric's
## Invincible a hit also reflects damage to the mob ([method _roll_reflect]).
func _on_mob_touched(mob: Mob) -> void:
	if is_dashing():
		return
	var outcome: Array = DamageFormulas.roll_hit_taken(stats, mob.data, null, ClientRandom.damage_taken,
			mob.temporary)
	var reflect: Array = _roll_reflect(mob) if outcome[0] == DamageFormulas.Result.HIT else [0, false]
	if not _take_damage(outcome, 0, [mob.object_id, -1], int(reflect[0])):
		return
	# The reflect is queued on the mob like a hit, 100 ms later: its number and its hit reaction (combat.md 47).
	if int(reflect[0]) > 0:
		mob.queue_hit(_now_ms + REFLECT_DELAY_MS, int(reflect[0]), MoveAction.is_facing_left(controller.move_action),
				"", Vector2i.ZERO, bool(reflect[1]))
	var knockback: Vector2 = BodyAttack.get_knockback(shown_position, shown_previous, mob.shown_position,
			mob.shown_previous, controller.ladder_rope != null)
	if knockback != Vector2.ZERO and not _rolls_stance():
		controller.add_impact(knockback.x, knockback.y)


## Invincible's reflect on a touch (combat.md 47): the DoT formula with Invincible's own dot at its level
## ([method DamageFormulas.roll_dot]), for Clerics only; [damage, critical], damage 0 without it. The crit draw
## takes the hit generator's next value (which generator CW uses is assumed).
func _roll_reflect(mob: Mob) -> Array:
	if DamageFormulas.get_invincible_rate(stats) <= 0.0:
		return [0, false]
	var skill: SkillData = Assets.skill(stats.temporary.get_reason(TemporaryStats.INVINCIBLE))
	return DamageFormulas.roll_dot(stats, skill, stats.temporary.get_n(TemporaryStats.INVINCIBLE), mob.data,
			mob.temporary, ClientRandom.damage_taken.next() % 100)


## Whether a hit's knockback is cancelled by stance (combat.md 48: Dagger Mastery for bandits with a dagger, Iron
## Will for spearmen while it is on; CRand32 % 100 < its "prop"). The stance effect and the attacks' "ignoreStance"
## roll aren't modeled (no art for Dagger Mastery; no live attack has the key).
func _rolls_stance() -> bool:
	var weapon_type: int = WeaponAttack.get_weapon_type(weapon.id) if weapon != null else 0
	var chance: int = Passives.get_stance_chance(stats, weapon_type)
	return chance > 0 and ClientRandom.damage_taken.next() % 100 < chance


## Takes fall damage after landing from [param fast_falling_updates] updates of fast falling
## (CVecCtrlUser 0x140A55500): max(1, 36 - 336 / (updates - 18)), through the same hit as a touch (only while
## the hit timer is at zero; no avoid roll or defense), knocking the character back the way it faces. Maps with
## [constant MapInfoData.FieldLimit.NO_FALL_DAMAGE] take none; flight maps' ×100 isn't modeled.
func _on_landed_hard(fast_falling_updates: int) -> void:
	if (body_attack.timer_ms != 0 or MoveAction.get_action(controller.move_action) == MoveAction.DEAD
			or controller.space.field_limit & MapInfoData.FieldLimit.NO_FALL_DAMAGE):
		return
	@warning_ignore("integer_division")
	var damage: int = maxi(1, 36 - 336 / (fast_falling_updates - 18))
	_take_damage([DamageFormulas.Result.HIT, damage])
	var facing_left: bool = MoveAction.is_facing_left(controller.move_action)
	controller.add_impact(-BodyAttack.KNOCKBACK_SPEED if facing_left else BodyAttack.KNOCKBACK_SPEED,
			-BodyAttack.KNOCKBACK_SPEED)


## Takes a mob attack that landed (CUserLocal::SetDamaged 0x9581A9 with the attack): ignored while
## invulnerable; otherwise knocked back the way the attack faces (or thrown far by "knockback" attacks) and
## invulnerable for a while; physical attacks can miss or be guarded ([method DamageFormulas.roll_hit_taken]).
##
## Rect and targeted attacks land while the hit timer is at or below zero, so a miss's timer doesn't protect, and
## deal each of the attack's hits, clearing the timer before each one (CMob 0x141CC8390 / 0x141CC7410).
func take_mob_attack(mob: Mob, hit: MobAttacks.Hit) -> void:
	if MoveAction.get_action(controller.move_action) == MoveAction.DEAD or is_dashing():
		return
	# In Dark Sight only magic attacks land (combat.md 44; no live attack has "ignoreDarkSight").
	if is_in_dark_sight() and not hit.attack.magic:
		return
	var counted: bool = hit.attack.type in [MobAttackData.Type.RANGE, MobAttackData.Type.TARGETED]
	if not counted:
		if body_attack.is_vulnerable():
			_land_mob_attack(mob, hit)
		return
	if body_attack.timer_ms > 0:
		return
	for hit_index: int in hit.attack.attack_count:
		body_attack.timer_ms = 0
		_land_mob_attack(mob, hit, hit_index)


## Lands hit [param index] of a mob attack: damage, the hit effect, and the knockback (none on a miss or guard).
func _land_mob_attack(mob: Mob, hit: MobAttacks.Hit, index: int = 0) -> void:
	var outcome: Array = DamageFormulas.roll_hit_taken(stats, mob.data, hit.attack, ClientRandom.damage_taken,
			mob.temporary)
	if not _take_damage(outcome, index, [mob.object_id, hit.attack.index]):
		return
	# The mob's CharDam<attack + 1>, unless the attack has its own hit effect (audio.md 15).
	if hit.attack.hit == null:
		Sfx.play(self, "Mob/%07d/CharDam%d" % [mob.data.id, hit.attack.index + 1], 0, mob.position)
	OneShotEffect.play(self, hit.attack.hit, Vector2.ZERO, hit.direction > 0)
	if _rolls_stance():
		return
	if hit.attack.knockback:
		var speed: float = BodyAttack.STRONG_KNOCKBACK_GROUND if controller.foothold != null \
				else BodyAttack.STRONG_KNOCKBACK_AIR
		controller.add_impact(-speed if mob.shown_position.x > shown_position.x else speed, 0.0)
	else:
		controller.add_impact(BodyAttack.KNOCKBACK_SPEED * hit.direction, -BodyAttack.KNOCKBACK_SPEED)


## Takes a hit's [param outcome] ([code][DamageFormulas.Result, damage][/code]): a hit shows its damage with
## the "hit" face, puts the character on alert and makes it invulnerable for a while; a miss shows "Miss" and a
## guard "guard", making it invulnerable the same while without flashing. Hit [param index] of a multi-hit attack
## shows its number 200 ms × index late and 20 px × index higher (animation-and-effects.md 16-17). Returns true
## for a hit.
func _take_damage(outcome: Array, index: int = 0, source: Array = [0, -1], reflect: int = 0) -> bool:
	var hit: bool = outcome[0] == DamageFormulas.Result.HIT
	# Damage stands a sitting character up (field.md "Seats and chairs" 7).
	if hit and sitting:
		stand_up()
	body_attack.start_invulnerability(hit)
	var damage: int = int(outcome[1])
	if hit:
		# Bless absorbs its share first; a hit still deals at least 1 (combat.md 46).
		damage = maxi(damage - DamageFormulas.get_bless_absorbed(stats, damage), 1)
		# Magic Guard takes trunc(damage × n / 100) of it from MP, at most the MP left (buffs.md "Formulas").
		var guard: int = stats.temporary.get_n(TemporaryStats.MAGIC_GUARD)
		@warning_ignore("integer_division")
		var mp_loss: int = mini(damage * guard / 100, stats.mp) if guard > 0 else 0
		stats.hp = maxi(0, stats.hp - (damage - mp_loss))
		stats.mp -= mp_loss
		_send(Packet.user_hit(damage, Packet.HIT_RESULT_HIT, int(source[0]), int(source[1]), reflect))
	else:
		# Misses and guards are reported too (the server's Nimble Recovery reads them).
		_send(Packet.user_hit(0, Packet.HIT_RESULT_GUARD if outcome[0] == DamageFormulas.Result.GUARD
				else Packet.HIT_RESULT_MISS))
		# A shield block plays Game/Guard (audio.md 12; Phase 3 audit AUD-04).
		if outcome[0] == DamageFormulas.Result.GUARD:
			Sfx.play(self, "Game/Guard")
	damage_shown.emit(damage if hit else 0, DamageNumber.Style.TAKEN,
			get_damage_number_point() - Vector2i(0, DAMAGE_LINE_SPACING * index), false,
			outcome[0] == DamageFormulas.Result.GUARD, DAMAGE_STAGGER_MS * index)
	if hit:
		avatar.set_expression(FaceExpression.HIT, HIT_EXPRESSION_MS)
		controller.start_alert()
	return hit


## Takes [param appearance] ({"skin", "face", "hair"}) over the look's body, head, face and hair; the equipment
## stays.
func set_appearance(appearance: Dictionary) -> void:
	var skin: int = int(appearance.get("skin", 0))
	var parts: Array = [["", BODY_ID + skin], ["", HEAD_ID + skin], ["Face", int(appearance.get("face", 20000))],
			["Hair", int(appearance.get("hair", 30000))]]
	look = parts + look.filter(func(entry: Array) -> bool: return EquipSlots.get_slot(int(entry[1])) != 0)
	if avatar != null:
		_dress()


## Builds the avatar from [member look] (and the parts it implies) and works out the totals with it.
func _dress() -> void:
	var avatar_parts: Array[AvatarPartData] = []
	barehanded = look.all(func(entry: Array) -> bool: return entry[0] != "Weapon")
	weapon = null
	shield = null
	_afterimage = null
	for entry: Array in look + _get_implicit_parts():
		var part: AvatarPartData = Assets.avatar_part(entry[0], entry[1])
		if part != null:
			avatar_parts.append(part)
			if entry[0] == "Weapon":
				weapon = part
				_afterimage = Assets.afterimage(str(part.info.get("afterImage", "")))
			elif entry[0] == "Shield":
				shield = part
	_equipment = avatar_parts
	_compute_stats()
	_update_shoe()
	avatar.set_parts(avatar_parts, Assets.avatar_layers())


## Works out the totals from the worn Equip-tab items, as the server does ([method CharacterStats.compute_worn]):
## a normal item under a cash cover still counts. Without an Equip tab (debug harnesses that set [member look]
## directly, or before the server has sent the inventory) the look's parts stand in.
func _compute_stats() -> void:
	if not inventory.has(ItemData.Tab.EQUIP):
		stats.compute(_equipment, weapon, shield)
	else:
		stats.compute_worn(inventory)


## The Sit key (field.md "Seats and chairs" 3): stands a sitting character up; otherwise, standing still on a
## foothold, sits on the first seat in reach, else on the first chair held.
func press_sit() -> void:
	if not _can_request_sit() or is_stunned():
		return
	if sitting:
		stand_up()
		return
	if not _is_still():
		return
	# Transformed: the transform notice (field.md "Seats and chairs" 3; Phase 3 audit LIF-06).
	if is_morphed():
		show_message.call(MORPH_BLOCKED)
		return
	var seat: int = find_seat()
	if seat >= 0:
		_request_sit(seat, 0)
		return
	var chair: int = _get_first_chair()
	if chair != 0:
		use_chair(chair)


## Sits on chair [param item_id] (field.md "Seats and chairs" 5): refused silently while a request is pending or too
## soon, at 0 HP, already sitting, not standing still or in Dark Sight; with a notice on noChair maps or for the
## other gender's chair; silently below its reqLevel; SP 132 while a dialog is open.
func use_chair(item_id: int) -> void:
	if not _can_request_sit() or stats.hp <= 0 or sitting or not _is_still() \
			or stats.temporary.has_stat(TemporaryStats.DARK_SIGHT) or is_stunned() or refuse_while_morphed():
		return
	if map_info != null and int(map_info.properties.get("noChair", 0)) != 0:
		show_message.call(NO_CHAIR)
		return
	var item: ItemData = Assets.item(item_id)
	if item == null:
		return
	var gender: int = int(item.info.get("gender", 2))
	if gender != 2 and gender != stats.gender:
		show_notice.call(WRONG_GENDER)
		return
	if stats.level < int(item.info.get("reqLevel", 0)):
		return
	if is_dialog_open.call():
		show_notice.call(BUSY_ELSEWHERE)
		return
	_request_sit(-1, item_id)
	# The local chair shows at once.
	_sit_down(-1, item_id)


## Stands up at once and tells the server.
func stand_up() -> void:
	_request_sit(-1, 0)
	_stand_local()


## The server's answer: seated on [param new_seat] / [param new_chair], or (both none) standing.
func apply_sit(new_seat: int, new_chair: int) -> void:
	_sit_pending = false
	if new_seat < 0 and new_chair == 0:
		_stand_local()
		return
	if new_seat >= 0 and find_seat() != new_seat:
		# Out of reach by now: stand up instead.
		stand_up()
		return
	_sit_down(new_seat, new_chair)


## The first seat in reach (index order), −1 for none.
func find_seat() -> int:
	var at := Vector2i(int(controller.x), int(controller.y))
	for index: int in seats.size():
		if Rect2i(seats[index] + SEAT_REACH.position, SEAT_REACH.size).has_point(at):
			return index
	return -1


func _can_request_sit() -> bool:
	return not _sit_pending and _now_ms - _sit_request_ms >= SIT_GAP_MS


func _is_still() -> bool:
	return controller.foothold != null and controller.vx == 0.0 and controller.vy == 0.0 \
			and not avatar.is_playing_once() and not controller.dead


func _request_sit(new_seat: int, new_chair: int) -> void:
	_sit_request_ms = _now_ms
	_sit_pending = new_seat >= 0 or new_chair != 0
	sit_requested.emit(new_seat, new_chair)


## The first chair held: the Set-up tab from slot 1.
func _get_first_chair() -> int:
	var slots: Dictionary = inventory.get(ItemData.Tab.SETUP, {})
	var ordered: Array = slots.keys()
	ordered.sort()
	for slot: int in ordered:
		if slot > 0 and ItemData.is_chair(int(slots[slot][0])):
			return int(slots[slot][0])
	return 0


func _sit_down(new_seat: int, new_chair: int) -> void:
	sitting = true
	seat_id = new_seat
	if new_chair != chair_id:
		chair_id = new_chair
		_show_chair()


func _stand_local() -> void:
	sitting = false
	seat_id = -1
	chair_id = 0
	_show_chair()


## The chair's layers ("effect", "effect2"): behind (z −1) or in front, at the feet or (pos 1) the head, flipped with
## the character. The head point is the sit pose's "brow" map point (matched to a live chair).
func _show_chair() -> void:
	for layer: Node in _chair_layers:
		layer.queue_free()
	_chair_layers.clear()
	var item: ItemData = Assets.item(chair_id) if chair_id != 0 else null
	if item == null:
		return
	for index: int in item.effects.size():
		var setting: Dictionary = item.effect_settings[index] if index < item.effect_settings.size() else {}
		var layer := SpriteAnimationPlayer.new()
		layer.animation = item.effects[index]
		if int(setting.get("pos", 0)) == 1:
			# The sit pose's head point: the "brow" map point (matches a live chair; M).
			avatar.show_action(&"sit", MoveAction.is_facing_left(controller.move_action))
			var head := Vector2(avatar.get_anchor("brow"))
			layer.position = Vector2(head.x if MoveAction.is_facing_left(controller.move_action) else -head.x, head.y)
		layer.scale.x = 1.0 if MoveAction.is_facing_left(controller.move_action) else -1.0
		add_child(layer)
		# Behind (z −1): right before the avatar among the character's layers; in front: after it.
		if int(setting.get("z", 0)) == CHAIR_BEHIND_Z:
			move_child(layer, _avatar_group.get_index())
		_chair_layers.append(layer)


## The head bulb (quests.md 14a): UI/QuestIcon.img "12" centered over the character at
## y = max(−120, −20 − the avatar's height), shown while a selfStart quest can start.
func set_quest_bulb(shown: bool) -> void:
	if shown == (_quest_bulb != null):
		return
	if not shown:
		_quest_bulb.queue_free()
		_quest_bulb = null
		return
	var icons: UiLayoutData = Assets.ui_layout(QUEST_BULB_UI)
	var animation: SpriteAnimationData = icons.get_animation(QUEST_BULB) if icons != null else null
	if animation == null:
		return
	_quest_bulb = SpriteAnimationPlayer.new()
	_quest_bulb.animation = animation
	add_child(_quest_bulb)
	_place_quest_bulb()


## The bulb's current frame bounds in the field (a release inside opens its menu); empty without a bulb.
func get_quest_bulb_rect() -> Rect2:
	if _quest_bulb == null or _quest_bulb.animation == null or _quest_bulb.animation.frames.is_empty():
		return Rect2()
	var frame: SpriteData = _quest_bulb.animation.frames[0]
	return Rect2(position + _quest_bulb.position - Vector2(frame.origin), frame.texture.get_size())


func _place_quest_bulb() -> void:
	if _quest_bulb != null:
		_quest_bulb.position = Vector2(0, maxi(QUEST_BULB_TOP, QUEST_BULB_RISE - avatar.get_height()))


## A skill's "Use" sound at its level ("skillLevel/<n>/Use"), else its own (audio.md 13), at full volume.
func _play_skill_use(skill_id: int, skill_level: int) -> void:
	var leveled: String = "Skill/%07d/skillLevel/%d/Use" % [skill_id, skill_level]
	var shown: String = leveled if Assets.has_exact_sound(leveled) else "Skill/%07d/Use" % skill_id
	if Assets.has_exact_sound(shown):
		Sfx.play(self, shown)


## Shows or removes the looping art of the disease mob skill [param reason] (id | level << 16; buffs.md 9): in
## front of the character, at the brow point (pos 1) or, for Curse (124), its position.
func set_disease_art(reason: int, shown: bool) -> void:
	var key: StringName = StringName("Disease%d" % reason)
	var old: Node = get_node_or_null(NodePath(key))
	if not shown:
		if old != null:
			old.queue_free()
		return
	if old != null:
		return
	var skill: MobSkillData = Assets.mob_skill(reason & 0xFFFF, reason >> 16)
	if skill == null or skill.affected == null:
		return
	var art := SpriteAnimationPlayer.new()
	art.name = key
	art.animation = skill.affected
	# Curse sits at the feet; the others on the head's brow point (pos 1).
	art.set_meta(HEAD_ANCHORED_META, reason & 0xFFFF != CURSE_SKILL)
	add_child(art)
	_place_disease_art()


## Keeps the disease art on the head and flipped with facing as the character turns and its frames change
## (buffs.md 9; Phase 3 audit LIF-05).
func _place_disease_art() -> void:
	var facing_left: bool = MoveAction.is_facing_left(controller.move_action)
	var head := Vector2(avatar.get_anchor("brow"))
	for child: Node in get_children():
		if not child.has_meta(HEAD_ANCHORED_META):
			continue
		var art := child as SpriteAnimationPlayer
		var on_head: bool = bool(child.get_meta(HEAD_ANCHORED_META))
		art.position = Vector2(head.x if facing_left else -head.x, head.y) if on_head else Vector2.ZERO
		art.scale.x = 1.0 if facing_left else -1.0


## The worn rings' [param key] ("chatBalloon", "nameTag"; decomp/spec/social.md "Balloon styles"): over ring slots
## 12, 13, 15 and 16, each slot's shown ring (its cash one first), the last that has the key wins; 0 for none.
func get_ring_value(key: String) -> int:
	var found: int = 0
	for slot: int in RING_SLOTS:
		for place: Array in [[ItemData.Tab.DECO, -(EquipSlots.CASH_OFFSET + slot)], [ItemData.Tab.EQUIP, -slot]]:
			var slots: Dictionary = inventory.get(place[0], {})
			if not slots.has(place[1]):
				continue
			var item: ItemData = Assets.item(int(slots[place[1]][0]))
			if item != null and item.info.has(key):
				found = int(item.info[key])
			break
	return found


## The worn equipment changed (the inventory's negative Equip / Deco positions): the look keeps the body, head,
## face and hair and takes the worn items, a cash item hiding the normal one of its slot; the totals count every
## worn normal item, hidden or not ([method _compute_stats]).
func refresh_equipment() -> void:
	var new_look: Array = look.filter(func(entry: Array) -> bool: return EquipSlots.get_slot(int(entry[1])) == 0)
	var cash_slots: Dictionary = inventory.get(ItemData.Tab.DECO, {})
	for tab: int in [ItemData.Tab.EQUIP, ItemData.Tab.DECO]:
		var slots: Dictionary = inventory.get(tab, {})
		for slot: int in slots:
			if slot >= 0:
				continue
			var item_id: int = int(slots[slot][0])
			if tab == ItemData.Tab.EQUIP and cash_slots.has(slot - EquipSlots.CASH_OFFSET):
				continue
			new_look.append([EquipSlots.get_category(item_id), item_id])
	look = new_look
	if avatar != null:
		_dress()
		avatar.show_move_action(controller.move_action)


## Applies a stat change from the server (STAT_CHANGED, stat name → value) and works out the totals again; a
## level gained shows the level-up effect, a new job the JobChanged one.
func apply_stat_change(changed: Dictionary) -> void:
	var old_level: int = stats.level
	var old_job: int = stats.job
	for key: String in changed:
		stats.set(key, changed[key])
	_compute_stats()
	_update_shoe()
	if stats.level > old_level:
		var effects: SpriteAnimationSetData = Assets.basic_effects()
		if effects != null:
			OneShotEffect.play(_get_top_anchor(), effects.get_animation(LEVEL_UP_EFFECT), Vector2.ZERO)
		Sfx.play(self, "Game/LevelUp")
	if stats.job != old_job:
		_play_job_changed()


## A scroll result on this character (items.md "Scrolling" 4): BasicEff's Enchant/Success (else Enchant/Failure)
## once in front of the body (z 3), flipped with it; the local character also hears EnchantSuccess / EnchantFailure.
func play_scroll_result(succeeded: bool, local: bool) -> void:
	var effects: SpriteAnimationSetData = Assets.basic_effects()
	var shown: String = SCROLL_SUCCESS_EFFECT if succeeded else SCROLL_FAILURE_EFFECT
	if effects != null and effects.animations.has(shown):
		_play_owned_effect(effects.get_animation(shown), not MoveAction.is_facing_left(controller.move_action),
				SKILL_EFFECT_Z)
	if local:
		Sfx.play(self, "Game/EnchantSuccess" if succeeded else "Game/EnchantFailure")


## The quest-clear user effect: the QuestClear sound, and BasicEff's "QuestClear" just behind the character (z −1,
## map-rendering.md 13b) when the client has it (CW's BasicEff.img has no such node: the art is with the RE).
func play_quest_clear() -> void:
	Sfx.play(self, "Game/QuestClear")
	var effects: SpriteAnimationSetData = Assets.basic_effects()
	if effects != null and effects.animations.has(QUEST_CLEAR_EFFECT):
		_play_owned_effect(effects.get_animation(QUEST_CLEAR_EFFECT), false, JOB_CHANGED_Z)


## The job-change effect (animation-and-effects.md 22): BasicEff "JobChanged" on the character's own layer, just
## behind it (z −1), and the JobChanged sound (CW has no job-change voice, exp.md "Job change assets").
func _play_job_changed() -> void:
	Sfx.play(self, "Game/JobChanged")
	var effects: SpriteAnimationSetData = Assets.basic_effects()
	if effects == null:
		return
	_play_owned_effect(effects.get_animation(JOB_CHANGED_EFFECT), false, JOB_CHANGED_Z)


## Applies an inventory change from the server to [param items]: the changed slots of [param tab] (slot →
## [code][item id, count][/code]; a count of 0 empties the slot).
static func apply_inventory_change(items: Dictionary[int, Dictionary], tab: int, slots: Dictionary) -> void:
	var tab_items: Dictionary = items.get_or_add(tab, {})
	for slot: int in slots:
		var entry: Array = slots[slot]
		if int(entry[1]) > 0:
			tab_items[slot] = entry.duplicate(true)
		else:
			tab_items.erase(slot)


## The parts the look implies: the underwear a character without a coat or pants wears (avatar.md 4: 1040000
## without a coat or overall, 1060000 without pants or an overall; there are no genders yet, so the male items
## are used), and [constant BAREHANDS] without a weapon.
func _get_implicit_parts() -> Array:
	var categories: Array[int] = []
	for entry: Array in look:
		@warning_ignore("integer_division")
		categories.append(int(entry[1]) / 10000)
	var underwear: Array = []
	if not (COAT_CATEGORY in categories or OVERALL_CATEGORY in categories):
		underwear.append(["Coat", DEFAULT_COAT])
	if not (PANTS_CATEGORY in categories or OVERALL_CATEGORY in categories):
		underwear.append(["Pants", DEFAULT_PANTS])
	if barehanded:
		underwear.append(["Weapon", BAREHANDS])
	return underwear


## Gives the character the shoe its speed and jump make in this map, and paces the walk animation (Classic World:
## walking frames last 100 × delay / max(speed + 20, 70); on maps that ignore the stats the pace follows the shoe,
## assumed).
func _update_shoe() -> void:
	var field_level: int = controller.space.speed_jump_limit
	controller.attributes = MovementAttributes.for_character(stats.total_speed, stats.total_jump, field_level,
			stats.speed_penalty)
	# A transformation's "fs" sets the walk acceleration and drag (near-instant starts and stops at 10); a
	# limitSpeedAndJump map's fixed attributes win (Phase 3 audit FLD-06).
	if avatar != null and avatar.morph != null and field_level == 0:
		var force: float = float(avatar.morph.get_info("fs", 0.0))
		if force > 0.0:
			controller.attributes.walk_acceleration = force
			controller.attributes.walk_drag = force
	var pace: int = (stats.get_shown_speed() + MovementAttributes.SPEED_BONUS if field_level == 0
			else roundi(controller.attributes.walk_speed * 100.0))
	avatar.walk_delay_speed = maxi(pace, WALK_DELAY_MIN_SPEED)


## Plays [param shown] as an effect owned by the character (map-rendering.md 13b): at the character's z + the
## effect node's own "z", else [param default_z]. Below 0 it draws behind the avatar; below the name tag's 2 between
## them; from 2 up it leaves the character for its life layer, sorted at the character's key + z (so +3 skill
## effects cover same-group drops), following the character.
func _play_owned_effect(shown: SpriteAnimationData, mirrored: bool, default_z: int) -> OneShotEffect:
	if shown == null:
		return null
	var relative: int = int(shown.properties.get("z", default_z))
	var container: Node = get_parent()
	if relative < NAME_TAG_Z or container == null:
		var effect: OneShotEffect = OneShotEffect.play(self, shown, Vector2.ZERO, mirrored)
		if effect != null:
			move_child(effect, _avatar_group.get_index() + (0 if relative < 0 else 1))
		return effect
	var owned: OneShotEffect = OneShotEffect.play(container, shown, position, mirrored)
	if owned == null:
		return null
	owned.set_meta(LifeDrawOrder.OWNER_META, self)
	owned.set_meta(LifeDrawOrder.RELATIVE_Z_META, relative)
	var follow := RemoteTransform2D.new()
	follow.update_rotation = false
	follow.update_scale = false
	add_child(follow)
	follow.remote_path = follow.get_path_to(owned)
	owned.tree_exiting.connect(follow.queue_free)
	tree_exiting.connect(owned.queue_free)
	LifeDrawOrder.sort(container)
	return owned


## A node in [member top_layer] that follows the character (map-rendering.md 13b: your own level-up draws at raw z 0,
## above the world and the buff icons), or the character itself without one.
func _get_top_anchor() -> Node2D:
	if top_layer == null:
		return self
	if not is_instance_valid(_top_anchor):
		_top_anchor = Node2D.new()
		top_layer.add_child(_top_anchor)
		tree_exiting.connect(_top_anchor.queue_free)
	_top_anchor.position = global_position
	return _top_anchor


func _send(message: Dictionary) -> void:
	# Attacking or using a skill raises both battle locks, being hit only the general one (login-and-channels.md
	# "Channel change", settled 2026-10-23); each only ever grows.
	match int(message.get("op", -1)):
		Packet.MELEE_ATTACK, Packet.SHOOT_ATTACK, Packet.MAGIC_ATTACK, Packet.SKILL_USE:
			var until: int = Time.get_ticks_msec() + BATTLE_LOCK_MS
			battle_lock_until_ms = maxi(battle_lock_until_ms, until)
			channel_lock_until_ms = maxi(channel_lock_until_ms, until)
		Packet.USER_HIT:
			battle_lock_until_ms = maxi(battle_lock_until_ms, Time.get_ticks_msec() + BATTLE_LOCK_MS)
	if send_message.is_valid():
		send_message.call(message)


## Starts a teleport to [param target] (a portal of this map), landing on the next update unless one is
## already waiting or the last ended under [constant TELEPORT_COOLDOWN_MS] ago, or nothing lies below it
## (CUserLocal 0x957B74). Returns true when it started.
func teleport_to(target: PortalData) -> bool:
	if target == null or _teleport_pending or _now_ms - _teleport_cooldown_until_ms < 0:
		return false
	var landing := Vector2i(target.x, target.y - TELEPORT_DROP)
	if controller.space.find_foothold_below(landing.x, landing.y)[0] == null:
		return false
	_teleport_pending = true
	_teleport_target = landing
	var effects: SpriteAnimationSetData = Assets.basic_effects()
	if effects != null:
		OneShotEffect.play(self, effects.get_animation(TELEPORT_EFFECT), Vector2.ZERO)
	return true


## The server set FinalAttack (CTS 101) to [param skill_id]: the skill's "Use2" at level 1 (else its own) and its
## effect play on the character (audio.md 13); the skill can then be cast by hand while the stat lasts.
func play_final_attack_ready(skill_id: int) -> void:
	var leveled: String = "Skill/%07d/skillLevel/1/Use2" % skill_id
	var shown: String = leveled if Assets.has_exact_sound(leveled) else "Skill/%07d/Use2" % skill_id
	if Assets.has_exact_sound(shown):
		Sfx.play(self, shown)
	var skill: SkillData = Assets.skill(skill_id)
	if skill != null and skill.effect != null:
		_play_owned_effect(skill.effect, not MoveAction.is_facing_left(controller.move_action), SKILL_EFFECT_Z)


## A Booster's x (−2) while its weapon list holds the worn weapon, else 0 (combat.md 7).
func _get_booster_bonus() -> int:
	if not stats.temporary.has_stat(TemporaryStats.BOOSTER):
		return 0
	var booster: SkillData = Assets.skill(stats.temporary.get_reason(TemporaryStats.BOOSTER))
	var weapon_type: int = WeaponAttack.get_weapon_type(weapon.id) if weapon != null else 0
	return stats.temporary.get_n(TemporaryStats.BOOSTER) if booster != null and booster.fits_weapon(weapon_type) \
			else 0


## Rush's dash (skills.md 25): a dash queue played one step per 30 ms tick. vx = ±trunc(range / 6) px per tick:
## three steps of vx (a floor band of 30 px), then six of vx = trunc(vx × 0.8) (a band of |vx|): ±116 px at range 130,
## ±144 at 150. Every hit is ignored while it runs ([method is_dashing]).
func _start_rush_dash(distance: int, facing_left: bool) -> void:
	@warning_ignore("integer_division")
	var vx: int = (-1 if facing_left else 1) * (distance / RUSH_SPEED_DIVISOR)
	_dash_steps.clear()
	for index: int in RUSH_FIRST_STEPS:
		_dash_steps.append(Vector2i(vx, RUSH_FIRST_BAND))
	for index: int in RUSH_SLOW_STEPS:
		vx = int(vx * RUSH_SLOWDOWN)
		_dash_steps.append(Vector2i(vx, absi(vx)))
	_dashing = true


## Whether a Rush dash runs (its steps, and the tick after the last): hits are ignored meanwhile (SetDamaged's
## exit; skills.md 25).
func is_dashing() -> bool:
	return _dashing


## Plays one step of a running Rush dash (skills.md 25): x moves by the step's vx and y follows the nearer floor below
## or above within the step's band (a tie goes below), 1 px over it, x exactly on a foothold chain's end nudged 1 px
## inward; without a floor there (an edge, a gap, a step higher than the band), on an obstacle's rect (the new point,
## M) or at a collision portal the dash ends without moving. Walls aren't tested. The tick after the last step ends
## it. The character is attached to the floor it found (M: CW's foothold resync after the dash isn't traced).
func _step_dash() -> void:
	if not _dashing:
		return
	if _dash_steps.is_empty():
		_dashing = false
		return
	var step: Vector2i = _dash_steps.pop_front()
	var space: PhysicalSpace = controller.space
	var x: int = int(controller.x) + step.x
	var y: int = int(controller.y)
	var below: Array = space.find_foothold_below(x, y, y + step.y)
	var above: Array = space.find_floor_at_or_above(x, y, y - step.y)
	var chosen: Array = []
	if below[0] != null and (above[0] == null or int(below[1]) - y <= y - int(above[1])):
		chosen = below
	elif above[0] != null:
		chosen = above
	if chosen.is_empty() or _blocks_dash(x, int(chosen[1])):
		_dash_steps.clear()
		return
	var landing: Foothold = chosen[0]
	if landing.prev == null and x == mini(landing.x1, landing.x2):
		x += 1
	elif landing.next == null and x == maxi(landing.x1, landing.x2):
		x -= 1
	controller.place(x, int(chosen[1]), 0.0, 0.0, controller.move_action, landing)
	_track(controller)


## Whether a Rush dash step to ([param x], [param y]) stops: on a field obstacle's rect or a collision (touch)
## portal (skills.md 25).
func _blocks_dash(x: int, y: int) -> bool:
	if portals != null and portals.find_touch_portal(x, y) != null:
		return true
	for obstacle: MapObject in _obstacles:
		if is_instance_valid(obstacle) and obstacle.get_obstacle_box().has_point(Vector2i(x, y - 1)):
			return true
	return false


## Whether pressing up may enter a portal: alive and no attack or skill animation playing (field.md Portals 1-2;
## the old "on a ladder or rope" check was a misnamed one-time-action check); no foothold is needed.
func can_enter_portal() -> bool:
	return not (avatar.is_playing_once() or MoveAction.get_action(controller.move_action) == MoveAction.DEAD)


## Uses the portal the character stands on while Up is held, checked every update: key-down events alone miss
## it, since holding left or right stops the OS from repeating Up (live CW enters a portal walked into with Up
## held).
func _enter_key_portal() -> void:
	if portals == null or not _is_held(&"move_up") or not can_enter_portal():
		return
	var portal: PortalData = portals.find_key_portal(int(controller.x), int(controller.y))
	if portal != null:
		portal_entered.emit(portal, false)


## Enters the touch portal the character stands in, if any (0x94DAC6, every update).
func _enter_touched_portal() -> void:
	var portal: PortalData = portals.find_touch_portal(int(controller.x), int(controller.y)) \
			if portals != null else null
	# One request per touch: standing on it doesn't ask again (Phase 3 audit FLD-01).
	if portal != null and portal != _touched_portal:
		portal_entered.emit(portal, true)
	_touched_portal = portal


## Lands a pending teleport: the character moves there, stops and falls onto the ground below, shown there
## at once (0x94E5E5).
func _land_teleport() -> void:
	if not _teleport_pending:
		return
	_teleport_pending = false
	_teleport_cooldown_until_ms = _now_ms + TELEPORT_COOLDOWN_MS
	controller.move_to(_teleport_target.x, _teleport_target.y)
	_track(controller)


func _is_held(action: StringName) -> bool:
	if frozen_field and FROZEN_ACTIONS.has(action):
		return false
	if not keys_blocked and Input.is_action_pressed(action):
		if not _held_off.has(action):
			return true
		if _now_ms >= _held_off[action]:
			_held_off.erase(action)
			return true
		return false
	_held_off.erase(action)
	return false


## Ignores [param action] while held until [constant KEY_REPEAT_DELAY_MS] from now (a press another control used).
func hold_off(action: StringName) -> void:
	_held_off[action] = _now_ms + KEY_REPEAT_DELAY_MS


func _unhandled_input(event: InputEvent) -> void:
	if controller == null or keys_blocked:
		return
	if event.is_action_pressed(&"jump", true) and not frozen_field:
		# Jump stands a sitting character up instead (500 ms after the last request).
		if sitting:
			if _can_request_sit():
				stand_up()
		elif not is_stunned() and not stats.temporary.has_stat(TemporaryStats.WEAKNESS):
			# Weakness: no jump or down-jump (buffs.md 9).
			controller.press_jump(avatar.is_playing_once())
		get_viewport().set_input_as_handled()
