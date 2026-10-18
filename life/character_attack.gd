## The local character's basic attack (no skill; v83 CUserLocal 0x950921 / 0x9537D5, Classic World
## TryDoingMeleeAttack 0x142924230 / TryDoingShootAttack 0x14292D720): rolls the weapon's attack action, finds
## the mob it reaches when it starts and works out when the hit lands ([WeaponAttack]).
class_name CharacterAttack
extends RefCounted

## A basic attack hits at most this many mobs (0x678476).
const MAX_TARGETS: int = 1
## Shots start this far in front of the character, at this height above its feet (0x14292D720).
const SHOT_START: int = 65
const SHOT_HEIGHT: int = 28
## Shots look for a mob in bands this wide, each reaching up and down a quarter of its distance from the
## character (CMobPool::FindMobInBands 0x141D81B00).
const SHOT_BAND_WIDTH: int = 20
const SHOT_BAND_SLOPE: int = 4
## Milliseconds a shot takes per pixel of flight (get_ball_speed_factor 0x1409916E0 with no skill).
const SHOT_MS_PER_PIXEL: float = 1.5


## A started attack: the action, its name and frame scale, when its hit lands, and the mob it reaches (null
## when none).
class Swing:
	var action: int = 0
	var action_name: StringName
	var delay_scale: float = 1.0
	var hit_ms: int = 0
	var target: Mob
	## The hit effect shown on the target, and where it struck relative to the target's shown position.
	var hit_effect: String = ""
	var hit_offset := Vector2i.ZERO
	## The weapon's range the attack tested (empty when the weapon has none).
	var area := Rect2i()
	## The projectile of a shot, or null for a melee attack.
	var shot: Shot
	## True for a ranged weapon's melee try given up for want of a mob in reach (it doesn't play).
	var abandoned: bool = false


## A shot's projectile: it leaves [member start] [member start_ms] after the attack starts and reaches
## [member end] [member flight_ms] later.
class Shot:
	var bullet: BulletData
	var start := Vector2i.ZERO
	var end := Vector2i.ZERO
	var start_ms: int = 0
	var flight_ms: int = 0


## Starts a melee attack with [param weapon] by a character at [param at] (its shown position) facing
## [param facing_left], lying down when [param prone], against [param mobs] (in spawn order): the nearest one
## whose body the range touches, ties going to the one that spawned first (Classic World's rule; v83 takes the
## first in spawn order, 0x678476). Nearest is measured between shown positions.
## [param avatar] gives the action's frames and [param random] is the character's own generator
## (CWvsContext +0x3534), which rolls once per attack. Returns null when the weapon can't attack.
##
## A ranged weapon's melee try reaches at most [param max_reach] in front; without a mob in reach it is given
## up ([member Swing.abandoned], after the roll) unless [param keep_without_target].
static func start(weapon: AvatarPartData, avatar: Avatar, at: Vector2i, facing_left: bool, prone: bool,
		mobs: Array[Mob], random: CRand32, job: int = 0, max_reach: int = -1,
		keep_without_target: bool = true) -> Swing:
	var action: int = WeaponAttack.choose_action(weapon, prone, random.next())
	if action < 0:
		return null
	var area: Rect2i = WeaponAttack.get_range(weapon, action, at, facing_left, 0, max_reach)
	var target: Mob = null
	if area.has_area():
		var nearest: int = -1
		for mob: Mob in mobs:
			if not mob.can_be_hit() or not area.intersects(mob.get_hit_area()):
				continue
			var distance: int = (mob.shown_position - at).length_squared()
			if nearest < 0 or distance < nearest:
				nearest = distance
				target = mob
	var swing := _begin(weapon, avatar, action, job)
	swing.area = area
	if target == null and not keep_without_target:
		swing.abandoned = true
		return swing
	swing.target = target
	if target != null:
		swing.hit_effect = WeaponAttack.get_hit_effect_name(weapon, action, randi())
		swing.hit_offset = WeaponAttack.get_hit_point(area, target.get_body_area()) - target.shown_position
	return swing


## Shoots [param bullet] with [param weapon] from a character at [param at] facing [param facing_left]
## (Classic World 0x14292D720). The shot starts [param start_distance] in front of the character
## ([constant SHOT_START]; v83 passes the melee try's reach) and looks for the first of [param mobs] in
## 20 px bands out to the weapon's range. [param space] drops a target the terrain hides from the character,
## of foothold [param group] (the shot then stops where the terrain is). The projectile leaves when the
## action's hit lands, and the damage lands when it arrives, 1.5 ms per pixel later. Returns null when the
## weapon can't shoot.
static func shoot(weapon: AvatarPartData, avatar: Avatar, at: Vector2i, facing_left: bool, mobs: Array[Mob],
		random: CRand32, bullet: BulletData, space: PhysicalSpace, group: int, job: int = 0,
		start_distance: int = SHOT_START) -> Swing:
	var action: int = WeaponAttack.choose_shoot_action(weapon, random.next())
	if action < 0:
		return null
	var direction: int = -1 if facing_left else 1
	var shot_range: int = WeaponAttack.get_shoot_range(weapon)
	var y: int = at.y - SHOT_HEIGHT
	var start_x: int = at.x + direction * start_distance
	var end_x: int = at.x + direction * shot_range
	var line := Rect2i(mini(start_x, end_x), y, absi(end_x - start_x), 1)
	var target: Mob = find_in_bands(mobs, at.x, start_x, end_x, y)
	var end := Vector2i(end_x, y)
	if target != null:
		end = WeaponAttack.get_hit_point(line, target.get_body_area())
	var blocked: Array = space.find_line_block(at.x, y, end.x, end.y, group)
	if not blocked.is_empty():
		target = null
		end = blocked[0]
	var swing := _begin(weapon, avatar, action, job)
	@warning_ignore("integer_division")
	swing.area = Rect2i(line.position.x, y - shot_range / SHOT_BAND_SLOPE, line.size.x,
			shot_range / SHOT_BAND_SLOPE * 2)
	swing.shot = Shot.new()
	swing.shot.bullet = bullet
	swing.shot.start = Vector2i(start_x, y)
	swing.shot.end = end
	swing.shot.start_ms = swing.hit_ms
	swing.shot.flight_ms = int(Vector2(end - swing.shot.start).length() * SHOT_MS_PER_PIXEL)
	swing.hit_ms += swing.shot.flight_ms
	swing.target = target
	if target != null:
		swing.hit_effect = WeaponAttack.get_hit_effect_name(weapon, action, randi())
		swing.hit_offset = end - target.shown_position
	return swing


## The first of [param mobs] (in spawn order) in the bands from [param start_x] to [param end_x] at height
## [param y], each [constant SHOT_BAND_WIDTH] wide and reaching up and down its distance from [param from_x]
## / [constant SHOT_BAND_SLOPE] (0x141D81B00); null when none.
static func find_in_bands(mobs: Array[Mob], from_x: int, start_x: int, end_x: int, y: int) -> Mob:
	var x: int = start_x
	var rightward: bool = start_x <= end_x
	while (x < end_x) if rightward else (x > end_x):
		var left: int
		var right: int
		var distance: int
		if rightward:
			left = x
			distance = x - from_x
			x += SHOT_BAND_WIDTH
			right = mini(x, end_x)
		else:
			right = x
			distance = from_x - x
			x -= SHOT_BAND_WIDTH
			left = maxi(x, end_x)
		@warning_ignore("integer_division")
		var reach: int = distance / SHOT_BAND_SLOPE
		var band := Rect2i(left, y - reach, right - left, reach * 2)
		for mob: Mob in mobs:
			if mob.can_be_hit() and band.intersects(mob.get_hit_area()):
				return mob
	return null


## The knockback type a basic melee hit of [param damage] with [param weapon] gives [param mob]: 2 when
## [param random] rolls under the weapon's "knockback" chance (clamped to 0..100), else 1.
## Classic World (TryDoingMeleeAttack 0x142924230) doesn't roll for bosses or mobs with "defenseMob",
## "ignoreMoveImpact" or "invincible"; v83 (0x950921) always rolls, and needs [param damage] to reach the mob's
## "pushed". Shots push with type 1 and roll nothing.
static func roll_knockback(weapon: AvatarPartData, mob: MobData, damage: int, random: CRand32) -> int:
	var chance: int = clampi(int(weapon.info.get("knockback", 0)) if weapon != null else 0, 0, 100)
	if ClientRules.classic_world:
		for key: String in ["defenseMob", "ignoreMoveImpact", "boss", "invincible"]:
			if int(mob.get_info(key, 0)) != 0:
				return 1
		return 2 if random.next() % 100 < chance else 1
	var passed: bool = random.next() % 100 < chance
	return 2 if passed and damage >= int(mob.get_info("pushed", 0)) else 1


## A swing of [param action]: its name, frame scale and when its hit lands.
static func _begin(weapon: AvatarPartData, avatar: Avatar, action: int, job: int) -> Swing:
	var swing := Swing.new()
	swing.action = action
	swing.action_name = WeaponAttack.get_action_name(action)
	swing.delay_scale = WeaponAttack.get_delay_scale(weapon, job)
	swing.hit_ms = WeaponAttack.get_hit_ms(avatar.parts[0] if not avatar.parts.is_empty() else null,
			swing.action_name, avatar.get_action_duration(swing.action_name, swing.delay_scale))
	return swing
