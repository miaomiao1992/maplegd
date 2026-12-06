## The locally controlled character: reads input, runs its movement every tick and draws its avatar.
class_name Player
extends CharacterView

## Line [param line] of [param line_count] of a hit was reported to the server: [param hp_damage] of its HP (after
## Magic Guard's share, [param mp_damage]; 0 for a miss or guard; the stats fall when their change arrives). A
## multi-hit mob attack reports each line.
@warning_ignore("unused_signal")
signal damage_taken(hp_damage: int, mp_damage: int, line: int, line_count: int)
## A skill's HP / MP cost was taken locally.
@warning_ignore("unused_signal")
signal cost_paid(hp_cost: int, mp_cost: int)
## The character entered [param portal], by pressing up or by touching it ([param touched]).
@warning_ignore("unused_signal")
signal portal_entered(portal: PortalData, touched: bool)
## An attack played (the field tests reactors with it).
@warning_ignore("unused_signal")
signal swung(swing: CharacterAttack.Swing)
## The character asks to sit on seat [param seat_id] or chair [param chair_id] (both none: to stand up).
@warning_ignore("unused_signal")
signal sit_requested(seat_id: int, chair_id: int)
## Standing up from a house furniture seat (the housing client tells the server).
@warning_ignore("unused_signal")
signal furniture_stood

## How long attacking, a skill or a hit holds the battle locks (login-and-channels.md "Channel change").
const BATTLE_LOCK_MS: int = 5000
## SP 2464: what a transformed character can't do.
const MORPH_BLOCKED: String = (
	"Unavailable while transforming. Please right-click the icon at the top right corner to cancel the "
	+ "transformation."
)
## The body and head ids of skin 0 ([constant AvatarLook.BODY_ID]; kept for the character creation window and the
## tests).
const BODY_ID: int = AvatarLook.BODY_ID
const HEAD_ID: int = AvatarLook.HEAD_ID
## Avatar parts as [code][category, item id][/code] pairs, body and head first.
@export var look: Array = [
	["", 2000],
	["", 12000],
	["Face", 20000],
	["Hair", 30000],
	["Coat", 1040002],
	["Pants", 1060002],
	["Shoes", 1072001],
]
## Level, job and ability points; the totals with equipment are worked out on [method spawn].
@export var stats := CharacterStats.new()
## The parts of the character, helpers that [method tick] calls in its fixed order: the keys, attacks and skills,
## its own moves, hits taken, seats, and the look.
var input := PlayerInput.new(self)
var combat := PlayerCombat.new(self)
var mobility := PlayerMobility.new(self)
var hits := PlayerHits.new(self)
var seat := PlayerSeat.new(self)
var wardrobe := PlayerLook.new(self)
## The hook the Sit key tries first ([member PlayerSeat.furniture_sit]; set by the field).
var furniture_sit: Callable:
	get:
		return seat.furniture_sit
	set(value):
		seat.furniture_sit = value
## The map's seats ([member PlayerSeat.seats]; set by the field).
var seats: Array[Vector2i]:
	get:
		return seat.seats
	set(value):
		seat.seats = value
## The party members a party skill reaches, as its request's mask (set by the field; skills.md 19).
var get_party_mask: Callable = func(_skill: SkillData, _level: int) -> int:
	return PartyPackets.NO_PARTY_MASK
## Skills on their server cooldown: skill id → [end (Time.get_ticks_msec), length ms] (the field's, from the
## server's SKILL_COOLDOWN).
var skill_cooldowns: Dictionary[int, Array] = { }
## Shows a system line (a refused skill; set by the field).
var show_message: Callable = func(_text: String) -> void:
	pass
## Shows a notice dialog (set by the field).
var show_notice: Callable = func(_text: String) -> void:
	pass
## Whether a dialog that blocks sitting is open (an NPC dialog, a shop or storage, a notice; set by the field).
var is_dialog_open: Callable = func() -> bool:
	return false
## The map's info (field limits, "noSkill"), set by the field.
var map_info: MapInfoData

var controller: PlayerMovementController
## Sends a message to the server (set by the field); without one the character plays offline.
var send_message: Callable
## Until when (engine ms) the battle locks hold: the general one (shops, the Cash Shop) and the channel one (a channel
## change; GMs aren't held).
var battle_lock_until_ms: int = 0
var channel_lock_until_ms: int = 0
## Where effects drawn above everything else go (set by the field); null draws them on the character.
var top_layer: Node2D
## The character's items as the server last reported them: tab → slot → [code][item id, count][/code] (the
## field's, kept from map to map).
var inventory: Dictionary[int, Dictionary] = { }
var body_attack := BodyAttack.new()
## The equipped weapon and shield, or null.
var weapon: AvatarPartData
var shield: AvatarPartData
## True when the character holds no weapon (and attacks with [constant Avatar.BAREHANDS]).
var barehanded: bool = false
## The character's Effects Settings ([EffectOptions] bits; the field reads them from QuestEx 90013, avatar.md 33a).
var effect_options: int = EffectOptions.ALL_ON
## The range the last basic attack tested, and when it started (for the debug overlay).
var last_attack_area := Rect2i()
var last_attack_ms: int = -1
## The map's portals, set by the field.
var portals: PortalList
## Field time of the latest tick.
var field_time_ms: int = 0
## While the chat input has the keyboard, the character reads no keys ([member PlayerInput.keys_blocked]).
var keys_blocked: bool:
	get:
		return input.keys_blocked
	set(value):
		input.keys_blocked = value
## On a Truth Booth field ([member PlayerInput.frozen_field]).
var frozen_field: bool:
	get:
		return input.frozen_field
	set(value):
		input.frozen_field = value

## The node in [member top_layer] that follows the character.
var _top_anchor: Node2D
## The head bulb, while shown.
var _quest_bulb: QuestBulb


## Creates the controller in [param space] and stands the character at ([param x], [param y]), dropping it
## onto the foothold below.
func spawn(space: PhysicalSpace, x: int, y: int) -> void:
	controller = PlayerMovementController.new(space)
	var below: Array = space.find_foothold_below(x, y)
	controller.place(x, below[1] if below[0] != null else y, 0.0, 0.0, 0, below[0])
	_add_avatar(Avatar.new())
	wardrobe.dress()
	avatar.show_move_action(controller.move_action)
	avatar.once_frame_reached.connect(_on_attack_frame)
	controller.landed_hard.connect(hits.on_landed_hard)
	# CW plays the jump sound (live).
	controller.jumped.connect(
		func() -> void:
			Sfx.play(self, "Game/Jump"),
	)
	_track(controller)


## Runs one logic tick at field time [param now_ms]: attacks [param mobs] while the attack key is held,
## samples the held directions (ignored while an attack plays), moves, enters touched portals and lands a
## pending portal teleport, then advances the avatar.
func tick(elapsed_ms: int, now_ms: int = 0, mobs: Array[Mob] = []) -> void:
	field_time_ms = now_ms
	# At 0 HP the move action turns dead (immediately, even in the air: physics goes on) and back to standing once
	# HP returns (decomp/spec/field.md "Death and revive" 1).
	controller.dead = stats.hp <= 0
	combat.fire_sub_skills(now_ms, mobs)
	if mobility.step_dash():
		_track(controller)
	var attack: bool = input.take_attack_request()
	var skill: int = input.take_skill_request()
	if attack and not is_stunned():
		combat.try_attack(now_ms, mobs)
	elif skill != 0 and not keys_blocked and not frozen_field:
		combat.try_skill(skill, now_ms, mobs)
	var vertical: int = int(input.is_held(&"move_down")) - int(input.is_held(&"move_up"))
	if seat.sitting:
		# Left / Right stand the character up (500 ms after the last request); Up / Down don't.
		if (input.is_held(&"move_left") or input.is_held(&"move_right")) and seat.can_request_sit():
			seat.stand_up()
		else:
			controller.set_input(0, 0)
			controller.work(elapsed_ms)
			avatar.show_action(seat.sit_action, MoveAction.is_facing_left(controller.move_action))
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
		controller.set_input(int(input.is_held(&"move_right")) - int(input.is_held(&"move_left")), vertical)
	controller.work(elapsed_ms)
	if not controller.dead and not is_stunned():
		mobility.enter_touched_portal()
		mobility.enter_key_portal()
	if mobility.land_teleport():
		_track(controller)
	avatar.show_move_action(controller.move_action)
	avatar.advance(elapsed_ms, controller.input_y != 0)
	if _quest_bulb != null:
		_quest_bulb.place(avatar.get_height())
	_place_disease_art()
	_sync_after_tick()


## The trail's set is the weapon mastery now (it changes with the mastery skill's level).
func _get_afterimage_set() -> int:
	return stats.weapon_mastery if stats != null else 0


func _process(delta: float) -> void:
	super._process(delta)
	# Shots are drawn at the frame's time, which trails the last tick like the rest of the field.
	if _clock != null:
		combat.update_shots(field_time_ms - roundi(_clock.get_render_blend() * GameClockNode.TICK_MS))
	if is_instance_valid(_top_anchor):
		_top_anchor.position = global_position


## Starts a basic attack at [param now_ms] on [param mobs] ([method PlayerCombat.try_attack]).
func try_attack(now_ms: int, mobs: Array[Mob]) -> void:
	combat.try_attack(now_ms, mobs)


## Uses skill [param skill_id] at [param now_ms] ([method PlayerCombat.try_skill]).
func try_skill(skill_id: int, now_ms: int, mobs: Array[Mob]) -> void:
	combat.try_skill(skill_id, now_ms, mobs)


## The ammunition stack for a shot of [param count] ([method PlayerCombat.find_bullet]).
func find_bullet(count: int) -> Array:
	return combat.find_bullet(count)


## The projectile [param used] shoots ([method PlayerCombat.get_bullet]).
func get_bullet(used: Array) -> BulletData:
	return combat.get_bullet(used)


## The server ended skill [param skill_id]'s cooldown ([method PlayerCombat.end_skill_cooldown]).
func end_skill_cooldown(skill_id: int) -> void:
	combat.end_skill_cooldown(skill_id)


## Stunned (buffs.md 9): no moving, jumping, attacking, skills, portals, sitting or pickup, all silent.
func is_stunned() -> bool:
	return stats.temporary.has_stat(TemporaryStats.STUN)


## Whether the character is in Dark Sight (DarkSight with reason 4001001).
func is_in_dark_sight() -> bool:
	return stats.temporary.get_reason(TemporaryStats.DARK_SIGHT) == TemporaryStats.DARK_SIGHT_SKILL


## The temporary stats changed (the server's set or reset): the totals, the shoe and the Dark Sight look follow.
func apply_temporary_change() -> void:
	if not is_in_dark_sight():
		combat.dark_sight_cancel_sent = false
	wardrobe.apply_stat_change({ })
	hits.update_flash()
	wardrobe.update_morph()


## Whether a morph item's transformation is on.
func is_morphed() -> bool:
	return stats.temporary.has_stat(TemporaryStats.MORPH)


## Refuses an action while transformed, with SP 2464 in the chat; true when refused.
func refuse_while_morphed() -> bool:
	if not is_morphed():
		return false
	show_message.call(MORPH_BLOCKED)
	return true


## Starts a teleport to portal [param target] ([method PlayerMobility.teleport_to]); true when it started.
func teleport_to(target: PortalData) -> bool:
	return mobility.teleport_to(target)


## Whether a Rush dash runs ([method PlayerMobility.is_dashing]): hits are ignored meanwhile.
func is_dashing() -> bool:
	return mobility.is_dashing()


## Tests the map's obstacles ([method PlayerHits.check_obstacles]); a Rush dash stops on them.
func check_obstacles(obstacles: Array[MapObject]) -> void:
	mobility.obstacles = obstacles
	hits.check_obstacles(obstacles)


## Tests the mob touches and counts the hit timers down ([method PlayerHits.check_mob_touch]); call after
## [method tick].
func check_mob_touch(mobs: Array[Mob]) -> void:
	hits.check_mob_touch(mobs)


## Takes a mob attack that landed ([method PlayerHits.take_mob_attack]).
func take_mob_attack(mob: Mob, hit: MobAttacks.Hit) -> bool:
	return hits.take_mob_attack(mob, hit)


## Takes the character's Effects Settings [param options] ([EffectOptions] bits) and redraws the avatar with them.
func set_effect_options(options: int) -> void:
	effect_options = options
	if avatar != null:
		avatar.set_effect_options(options)


## Takes [param appearance] over the look's body, head, face and hair ([method PlayerLook.set_appearance]).
func set_appearance(appearance: Dictionary) -> void:
	wardrobe.set_appearance(appearance)


## The Sit key ([method PlayerSeat.press_sit]).
func press_sit() -> void:
	seat.press_sit()


## Sits on chair [param item_id] ([method PlayerSeat.use_chair]).
func use_chair(item_id: int) -> void:
	seat.use_chair(item_id)


## Stands up at once and tells the server ([method PlayerSeat.stand_up]).
func stand_up() -> void:
	seat.stand_up()


## Seats the character on a house furniture seat ([method PlayerSeat.sit_on_furniture]).
func sit_on_furniture(at: Vector2, action: StringName, facing_left: bool) -> void:
	seat.sit_on_furniture(at, action, facing_left)


## The server's answer to a sit request ([method PlayerSeat.apply_sit]).
func apply_sit(new_seat: int, new_chair: int) -> void:
	seat.apply_sit(new_seat, new_chair)


## Shows or removes the head bulb (quests.md 14a; [QuestBulb]), shown while a selfStart quest can start.
func set_quest_bulb(shown: bool) -> void:
	if shown == (_quest_bulb != null):
		return
	if not shown:
		_quest_bulb.queue_free()
		_quest_bulb = null
		return
	_quest_bulb = QuestBulb.create()
	if _quest_bulb == null:
		return
	add_child(_quest_bulb)
	_quest_bulb.place(avatar.get_height())


## The bulb's current frame bounds in the field (a release inside opens its menu); empty without a bulb.
func get_quest_bulb_rect() -> Rect2:
	return _quest_bulb.get_field_rect(position) if _quest_bulb != null else Rect2()


## The worn rings' [param key] ("chatBalloon", "nameTag"; decomp/spec/social.md "Balloon styles"): over ring slots
## 12, 13, 15 and 16, each slot's shown ring (its cash one first), the last that has the key wins; 0 for none.
func get_ring_value(key: String) -> int:
	return AvatarLook.get_ring_value(inventory, key)


## The worn equipment changed ([method PlayerLook.refresh_equipment]).
func refresh_equipment() -> void:
	wardrobe.refresh_equipment()


## Applies a stat change from the server ([method PlayerLook.apply_stat_change]).
func apply_stat_change(changed: Dictionary) -> void:
	wardrobe.apply_stat_change(changed)


## Applies an inventory change from the server to [param items]: the changed slots of [param tab] (slot →
## [code][item id, count][/code]; an empty entry clears the slot). A rechargeable (throwing stars, bullets) holds
## its slot at count 0, waiting for a shop to recharge it (items.md "Ammo" 4).
static func apply_inventory_change(items: Dictionary[int, Dictionary], tab: int, slots: Dictionary) -> void:
	var tab_items: Dictionary = items.get_or_add(tab, { })
	for slot: int in slots:
		var entry: Array = slots[slot]
		# A cleared slot arrives as nothing at all. A rechargeable fired down to 0 keeps its slot, so only the other
		# items are dropped on a count of 0 (older senders still say [item id, 0] for a slot they cleared).
		if entry.is_empty() or (int(entry[1]) <= 0 and not ItemData.is_rechargeable(int(entry[0]))):
			tab_items.erase(slot)
		else:
			tab_items[slot] = entry.duplicate(true)


## A node in [member top_layer] that follows the character (map-rendering.md 13b: your own level-up draws at raw z 0,
## above the world and the buff icons), or the character itself without one.
func get_top_anchor() -> Node2D:
	if top_layer == null:
		return self
	if not is_instance_valid(_top_anchor):
		_top_anchor = Node2D.new()
		top_layer.add_child(_top_anchor)
		tree_exiting.connect(_top_anchor.queue_free)
	_top_anchor.position = global_position
	return _top_anchor


## Sends [param message] to the server (offline without [member send_message]), raising the battle lock for an
## attack, a skill or a hit.
func send_request(message: Dictionary) -> void:
	# Attacking, using a skill or being hit raises the general battle lock (login-and-channels.md "Channel change");
	# the channel lock follows the alert stance instead (PlayerCombat's swing). Each only ever grows.
	match int(message.get("op", -1)):
		Packet.MELEE_ATTACK, Packet.SHOOT_ATTACK, Packet.MAGIC_ATTACK, Packet.SKILL_USE, Packet.USER_HIT:
			battle_lock_until_ms = maxi(battle_lock_until_ms, Time.get_ticks_msec() + BATTLE_LOCK_MS)
	if send_message.is_valid():
		send_message.call(message)


## Ignores [param action] while held for a while ([method PlayerInput.hold_off]).
func hold_off(action: StringName) -> void:
	input.hold_off(action)


## The attack key was pressed or repeated: the next tick attacks if it can.
func request_attack() -> void:
	input.request_attack()


## Skill [param skill]'s key was pressed or repeated: the next tick uses it if it can.
func request_skill(skill: int) -> void:
	input.request_skill(skill)


## The jump key was pressed or repeated: jumps (a repeat in the air does nothing, so a held key jumps again once
## landed).
func press_jump() -> void:
	if controller == null or keys_blocked or frozen_field:
		return
	# Jump stands a sitting character up instead (500 ms after the last request).
	if seat.sitting:
		if seat.can_request_sit():
			seat.stand_up()
	elif not is_stunned() and not stats.temporary.has_stat(TemporaryStats.WEAKNESS):
		# Weakness: no jump or down-jump (buffs.md 9). Down is read at the key press, like CW's key state.
		if not avatar.is_playing_once():
			controller.set_vertical_input(int(input.is_held(&"move_down")) - int(input.is_held(&"move_up")))
		controller.press_jump(avatar.is_playing_once())


## Whether the character faces left.
func is_facing_left() -> bool:
	return MoveAction.is_facing_left(controller.move_action)
