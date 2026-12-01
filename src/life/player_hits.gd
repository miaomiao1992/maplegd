## The local character taking hits ([Player]): mob touches, mob attacks, map obstacles and fall damage, with the
## hit's damage report, knockback, stance, Invincible's reflect, Magic Guard's share and the hit flash.
class_name PlayerHits
extends RefCounted

## An obstacle's knockback without a "dir", and its hit report index (field.md "Obstacles" 6-7).
const OBSTACLE_SPEED: int = 270
const OBSTACLE_ATTACK_INDEX: int = -3
## Invincible's reflected number shows on the mob this much after the touch (combat.md 47).
const REFLECT_DELAY_MS: int = 100

var _player: Player
## Updates counted while flashing.
var _flash_ticks: int = 0


func _init(player: Player) -> void:
	_player = player


## Tests the map's obstacles (field.md "Obstacles" 4-7): the swept body against their boxes, last to first, the
## first strict overlap hitting: damage d (± d div 10 when d > 10), the obstacle's impulse or ±270 / −270 by the
## character's movement, and the common hit tail (invincibility, blink, hit face, alert) with hit report index −3.
## Ignored while invincible or dead; no roll, defense or stance.
func check_obstacles(obstacles: Array[MapObject]) -> void:
	if (
		obstacles.is_empty() or not _player.body_attack.is_vulnerable() or _player.is_dashing()
		or MoveAction.get_action(_player.controller.move_action) == MoveAction.DEAD
	):
		return
	var area: Rect2i = BodyAttack.get_character_area(
		_player.controller.move_action,
		_player.shown_position,
		_player.shown_previous,
		_player.avatar.get_morph_box(),
	)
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
			var moved: Vector2i = _player.shown_position - _player.shown_previous
			impulse = Vector2i(signi(moved.x) * OBSTACLE_SPEED, -OBSTACLE_SPEED if moved.y <= 0 else 0)
		_take_damage([DamageFormulas.Result.HIT, damage], 0, [0, OBSTACLE_ATTACK_INDEX])
		_player.controller.add_impact(float((impulse as Vector2i).x), float((impulse as Vector2i).y))
		return


## Tests whether the character touches one of [param mobs] and gets knocked back, then counts the
## invulnerability down; call after [method Player.tick].
func check_mob_touch(mobs: Array[Mob]) -> void:
	if _player.body_attack.is_vulnerable() and MoveAction.get_action(_player.controller.move_action) != MoveAction.DEAD:
		var area: Rect2i = BodyAttack.get_character_area(
			_player.controller.move_action,
			_player.shown_position,
			_player.shown_previous,
			_player.avatar.get_morph_box(),
		)
		for mob: Mob in mobs:
			# In Dark Sight touch does nothing (combat.md 27; no live mob ignores it).
			if _player.is_in_dark_sight() and not mob.data.info.get("ignoreDarksightBodyAttack", false):
				continue
			if mob.has_body_attack() and _touches_any(area, mob.get_touch_areas()):
				_on_mob_touched(mob)
				break
	_player.body_attack.update()
	_player.controller.count_down_alert()
	update_flash()


## Flashes the avatar while invulnerable after a hit (not after a miss, nor while dead); the counter only runs
## while flashing (CUser 0x930B27).
func update_flash() -> void:
	var dark: bool = false
	if MoveAction.get_action(_player.controller.move_action) != MoveAction.DEAD and _player.body_attack.timer_ms > 0:
		_flash_ticks += 1
		dark = BodyAttack.is_flash_dark(_flash_ticks)
	var color: Color = BodyAttack.FLASH_COLOR if dark else Color.WHITE
	color.a = CharacterView.DARK_SIGHT_ALPHA if _player.is_in_dark_sight() else 1.0
	_player.tint_avatar(color)


func _touches_any(area: Rect2i, mob_areas: Array[Rect2i]) -> bool:
	for mob_area: Rect2i in mob_areas:
		if BodyAttack.touches(area, mob_area):
			return true
	return false


## Takes a mob's touch (CUserLocal::SetDamaged): it can miss or be guarded
## ([method DamageFormulas.roll_hit_taken]); a hit deals damage and knocks the character back. Under a Cleric's
## Invincible a hit also reflects damage to the mob ([method _roll_reflect]).
func _on_mob_touched(mob: Mob) -> void:
	if _player.is_dashing():
		return
	var outcome: Array = DamageFormulas.roll_hit_taken(
		_player.stats,
		mob.data,
		null,
		ClientRandom.damage_taken,
		mob.temporary,
	)
	var reflect: Array = _roll_reflect(mob) if outcome[0] == DamageFormulas.Result.HIT else [0, false]
	if not _take_damage(outcome, 0, [mob.object_id, -1], int(reflect[0])):
		return
	# The reflect is queued on the mob like a hit, 100 ms later: its number and its hit reaction (combat.md 47).
	if int(reflect[0]) > 0:
		var reflected := Mob.QueuedHit.new()
		reflected.due_ms = _player.field_time_ms + REFLECT_DELAY_MS
		reflected.damage = int(reflect[0])
		reflected.attacker_facing_left = MoveAction.is_facing_left(_player.controller.move_action)
		reflected.critical = bool(reflect[1])
		mob.queue(reflected)
	var knockback: Vector2 = BodyAttack.get_knockback(
		_player.shown_position,
		_player.shown_previous,
		mob.shown_position,
		mob.shown_previous,
	)
	if knockback != Vector2.ZERO and not _rolls_stance() and not _holds_on(mob):
		_player.controller.add_impact(knockback.x, knockback.y)


## Invincible's reflect on a touch (combat.md 47): the DoT formula with Invincible's own dot at its level
## ([method DamageFormulas.roll_dot]), for Clerics only; [damage, critical], damage 0 without it. The crit draw
## takes the hit generator's next value (which generator CW uses is assumed).
func _roll_reflect(mob: Mob) -> Array:
	if DamageFormulas.get_invincible_rate(_player.stats) <= 0.0:
		return [0, false]
	var skill: SkillData = Assets.skill(_player.stats.temporary.get_reason(TemporaryStats.INVINCIBLE))
	return DamageFormulas.roll_dot(
		_player.stats,
		skill,
		_player.stats.temporary.get_n(TemporaryStats.INVINCIBLE),
		mob.data,
		mob.temporary,
		ClientRandom.damage_taken.next() % 100,
	)


## Whether a hit from [param mob] leaves a climbing character on its ladder or rope: the knockback is zeroed there,
## except for fixed-damage mobs (their own damage path has no ladder check; combat.md 49a, CUserLocal::SetDamaged
## 0x14295EE70 / SetDamagedFixed 0x142940170). v83 only spared climbing up; CW spares any climbing.
func _holds_on(mob: Mob) -> bool:
	return _player.controller.ladder_rope != null and int(mob.data.get_info("fixedDamage", 0)) == 0


## Whether a hit's knockback is canceled by stance (combat.md 48: Dagger Mastery for bandits with a dagger, Iron
## Will for spearmen while it is on; CRand32 % 100 < its "prop"). The stance effect and the attacks' "ignoreStance"
## roll aren't modeled (no art for Dagger Mastery; no live attack has the key).
func _rolls_stance() -> bool:
	var weapon_type: int = WeaponAttack.get_weapon_type(_player.weapon.id) if _player.weapon != null else 0
	var chance: int = Passives.get_stance_chance(_player.stats, weapon_type)
	return chance > 0 and ClientRandom.damage_taken.next() % 100 < chance


## Takes fall damage after landing from [param fast_falling_updates] updates of fast falling
## (CVecCtrlUser 0x140A55500): max(1, 36 - 336 / (updates - 18)), through the same hit as a touch (only while
## the hit timer is at zero; no avoid roll or defense), knocking the character back the way it faces. Maps with
## [constant MapInfoData.FieldLimit.NO_FALL_DAMAGE] take none; flight maps' ×100 isn't modeled.
func on_landed_hard(fast_falling_updates: int) -> void:
	if (
		_player.body_attack.timer_ms != 0 or MoveAction.get_action(_player.controller.move_action) == MoveAction.DEAD
		or _player.controller.space.field_limit & MapInfoData.FieldLimit.NO_FALL_DAMAGE
	):
		return
	@warning_ignore("integer_division")
	var damage: int = maxi(1, 36 - 336 / (fast_falling_updates - 18))
	_take_damage([DamageFormulas.Result.HIT, damage])
	var facing_left: bool = MoveAction.is_facing_left(_player.controller.move_action)
	_player.controller.add_impact(
		-BodyAttack.KNOCKBACK_SPEED if facing_left else BodyAttack.KNOCKBACK_SPEED,
		-BodyAttack.KNOCKBACK_SPEED,
	)


## Takes a mob attack that landed (CUserLocal::SetDamaged 0x9581A9 with the attack): ignored while
## invulnerable; otherwise knocked back the way the attack faces (or thrown far by "knockback" attacks) and
## invulnerable for a while; physical attacks can miss or be guarded ([method DamageFormulas.roll_hit_taken]).
##
## Rect and targeted attacks land while the hit timer is at or below zero, so a miss's timer doesn't protect, and
## deal each of the attack's hits, clearing the timer before each one (CMob 0x141CC8390 / 0x141CC7410). Returns
## whether it landed (a miss or guard counts).
func take_mob_attack(mob: Mob, hit: MobAttacks.Hit) -> bool:
	if MoveAction.get_action(_player.controller.move_action) == MoveAction.DEAD or _player.is_dashing():
		return false
	# In Dark Sight only magic attacks land (combat.md 44; no live attack has "ignoreDarkSight").
	if _player.is_in_dark_sight() and not hit.attack.magic:
		return false
	var counted: bool = hit.attack.type in [MobAttackData.Type.RANGE, MobAttackData.Type.TARGETED]
	if not counted:
		if not _player.body_attack.is_vulnerable():
			return false
		_land_mob_attack(mob, hit)
		return true
	if _player.body_attack.timer_ms > 0:
		return false
	for hit_index: int in hit.attack.attack_count:
		_player.body_attack.timer_ms = 0
		_land_mob_attack(mob, hit, hit_index, hit.attack.attack_count)
	return true


## Lands hit [param index] of [param line_count] of a mob attack: damage, the hit effect, and the knockback (none on
## a miss or guard).
func _land_mob_attack(mob: Mob, hit: MobAttacks.Hit, index: int = 0, line_count: int = 1) -> void:
	var outcome: Array = DamageFormulas.roll_hit_taken(
		_player.stats,
		mob.data,
		hit.attack,
		ClientRandom.damage_taken,
		mob.temporary,
	)
	if not _take_damage(outcome, index, [mob.object_id, hit.attack.index], 0, line_count):
		return
	# The mob's CharDam<attack + 1>, unless the attack has its own hit effect (audio.md 15).
	if hit.attack.hit == null:
		Sfx.play(_player, "Mob/%07d/CharDam%d" % [mob.data.id, hit.attack.index + 1], 0, mob.position)
	OneShotEffect.play(_player, hit.attack.hit, Vector2.ZERO, hit.direction > 0)
	if _rolls_stance() or _holds_on(mob):
		return
	if hit.attack.knockback:
		var speed: float = (
			BodyAttack.STRONG_KNOCKBACK_GROUND
			if _player.controller.foothold != null
			else BodyAttack.STRONG_KNOCKBACK_AIR
		)
		_player.controller.add_impact(-speed if mob.shown_position.x > _player.shown_position.x else speed, 0.0)
	else:
		_player.controller.add_impact(BodyAttack.KNOCKBACK_SPEED * hit.direction, -BodyAttack.KNOCKBACK_SPEED)


## Takes a hit's [param outcome] ([code][DamageFormulas.Result, damage][/code]): a hit shows its damage with
## the "hit" face, puts the character on alert and makes it invulnerable for a while; a miss shows "Miss" and a
## guard "guard", making it invulnerable the same while without flashing. Hit [param index] of a multi-hit attack
## shows its number 200 ms × index late and 20 px × index higher (animation-and-effects.md 16-17). Returns true
## for a hit.
func _take_damage(
	outcome: Array,
	index: int = 0,
	source: Array = [0, -1],
	reflect: int = 0,
	line_count: int = 1,
) -> bool:
	var hit: bool = outcome[0] == DamageFormulas.Result.HIT
	# Damage stands a sitting character up (field.md "Seats and chairs" 7).
	if hit and _player.seat.sitting:
		_player.seat.stand_up()
	_player.body_attack.start_invulnerability(hit)
	var damage: int = int(outcome[1])
	if hit:
		# Bless absorbs its share first; a hit still deals at least 1 (combat.md 46).
		damage = maxi(damage - DamageFormulas.get_bless_absorbed(_player.stats, damage), 1)
		# The server takes the HP (Magic Guard's share from MP) and sends the stat change, which alone moves HP and
		# turns the character dead (combat.md; field.md "Death and revive" 1).
		_player.send_request(
			CombatPackets.user_hit(damage, CombatPackets.HIT_RESULT_HIT, int(source[0]), int(source[1]), reflect)
		)
	else:
		# Misses and guards are reported too (the server's Nimble Recovery reads them).
		_player.send_request(
			CombatPackets.user_hit(
				0,
				(
					CombatPackets.HIT_RESULT_GUARD
					if outcome[0] == DamageFormulas.Result.GUARD
					else CombatPackets.HIT_RESULT_MISS
				),
			)
		)
		# A shield block plays Game/Guard (audio.md 12; Phase 3 audit AUD-04).
		if outcome[0] == DamageFormulas.Result.GUARD:
			Sfx.play(_player, "Game/Guard")
	# A miss or guard line still counts toward a multi-hit attack's sum (as 0; pets.md "HP / MP pouch" 6). The client
	# splits Magic Guard's share itself for the pouches (combat.md 333 "Client side"); the request and the number
	# carry the full damage.
	if hit or line_count > 1:
		var mp_damage: int = get_magic_guard_share(damage) if hit else 0
		_player.damage_taken.emit((damage - mp_damage) if hit else 0, mp_damage, index, line_count)
	_player.show_damage_taken(damage if hit else 0, outcome[0] == DamageFormulas.Result.GUARD, index)
	if hit:
		# The "hit" face lasts the hit's invulnerability (CUserLocal::SetDamaged 0x9581A9; avatar.md 23-26).
		_player.avatar.set_expression(FaceExpression.HIT, _player.body_attack.invulnerable_ms)
		_player.controller.start_alert()
	return hit


## Magic Guard's MP share of a landed hit for [param damage] (combat.md 333): trunc(max(1, damage) × x / 100),
## at most the current MP; 0 without the stat.
func get_magic_guard_share(damage: int) -> int:
	var guard: int = _player.stats.temporary.get_n(TemporaryStats.MAGIC_GUARD)
	if guard <= 0:
		return 0
	@warning_ignore("integer_division")
	return mini(maxi(damage, 1) * guard / 100, maxi(_player.stats.mp, 0))
