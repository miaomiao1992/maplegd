## The local character's attacks, basic or by a skill (v83 CUserLocal 0x950921 / 0x9537D5; Classic World
## TryDoingMeleeAttack 0x142924230, TryDoingShootAttack 0x14292D720 and TryDoingMagicAttack 0x14292F930):
## rolls the action, finds the mobs it reaches when it starts and works out when each line of damage lands
## ([WeaponAttack]).
class_name CharacterAttack
extends RefCounted

## A basic attack hits at most this many mobs (0x678476).
const MAX_TARGETS: int = 1
## A melee attack without a box of its own collects at most this many mobs in reach, in spawn order, before
## keeping the nearest (CMobPool::FindHitMobNearest 0x141D7F890).
const MAX_CANDIDATES: int = 15
## Each mob after the first is hit later: Classic World 90 ms each (0x1409918B0), v83 70 ms each and at most
## 280 ms.
const MOB_DELAY_MS: int = 90
const V83_MOB_DELAY_MS: int = 70
const V83_MAX_MOB_DELAY_MS: int = 280
## Each line of damage after the first lands this much later (CMob::QueueDamage 0x141CB7710; v83 0x66B05E).
const LINE_DELAY_MS: int = 120
## A mob takes at most this many lines of a shot (bullets × lines per bullet; 0x14292D720).
const MAX_LINES: int = 15
## Shots start this far in front of the character, at this height above its feet (0x14292D720).
const SHOT_START: int = 65
const SHOT_HEIGHT: int = 28
## Shots look for a mob in bands this wide, each reaching up and down a quarter of its distance from the
## character (CMobPool::FindMobInBands 0x141D81B00).
const SHOT_BAND_WIDTH: int = 20
const SHOT_BAND_SLOPE: int = 4
## Milliseconds a shot takes per pixel of flight (get_ball_speed_factor 0x1409916E0 with no skill).
const SHOT_MS_PER_PIXEL: float = 1.5
## The bullets of a shot fly this far apart vertically: 7 × (2 × bullet − bullets + 1) (0x14292D720).
const SHOT_SPREAD: int = 7
## Throwing stars leave this far apart (get_bullet_interval 0x1428555C0); other bullets use the skill's
## "ballDelay".
const STAR_INTERVAL_MS: int = 120
const STAR_FIRST_ID: int = 2070000
const STAR_LAST_ID: int = 2079999
## A skill with a "range" but no box of its own gets the box (−min(range, 400), −60) to (−30, 0), facing left
## (0x140852EA0).
const RANGE_BOX_MAX: int = 400
const RANGE_BOX_NEAR: int = 30
const RANGE_BOX_HEIGHT: int = 60
## Spells start this far in front of the character and reach the skill's "range", or this far without one
## (0x14292F930 / 0x1429323F0).
const MAGIC_START: int = 50
const MAGIC_RANGE: int = 300


## A mob an attack reaches: the hit effect it shows (a hit.img effect name, or a skill's animations), where it
## struck relative to the mob's shown position, and when each line of damage lands, in ms after the attack
## starts.
class Target:
	var mob: Mob
	var hit_effect: String = ""
	var hit_animations: Array = []
	var hit_offset := Vector2i.ZERO
	var line_ms: Array[int] = []


## A started attack: the action, its name and frame scale, when its hit lands, the mobs it reaches and the
## projectiles it fires.
class Swing:
	var action: int = 0
	var action_name: StringName
	var delay_scale: float = 1.0
	var hit_ms: int = 0
	var targets: Array[Target] = []
	## The range the attack tested (empty when the weapon has none).
	var area := Rect2i()
	var shots: Array[Shot] = []
	## The skill and level the attack uses (null for a basic attack).
	var skill: SkillData
	var skill_level: int = 0
	## A spell's damage is magic damage.
	var magic: bool = false
	## The weapon attack a shot's projectile adds (throwing stars).
	var projectile_attack: int = 0
	## True for a ranged weapon's melee try given up for want of a mob in reach (it doesn't play).
	var abandoned: bool = false


## A projectile: it leaves [member start] [member start_ms] after the attack starts and reaches [member end]
## [member flight_ms] later.
class Shot:
	var animation: SpriteAnimationData
	var start := Vector2i.ZERO
	var end := Vector2i.ZERO
	var start_ms: int = 0
	var flight_ms: int = 0


## Starts a melee attack with [param weapon] by a character at [param at] (its shown position) facing
## [param facing_left], lying down when [param prone], against [param mobs] (in spawn order).
## [param avatar] gives the action's frames and [param random] is the character's own generator
## (CWvsContext +0x3534), which rolls once per attack. Returns null when the weapon can't attack.
##
## A skill with a box of its own ("lt"/"rb", mirrored by the facing) hits the first of its "mobCount" mobs in
## spawn order; otherwise the action's afterimage range is used and the nearest mobs are kept (up to
## [constant MAX_CANDIDATES] collected in spawn order, ties keeping it; v83 takes the first in spawn order).
## A skill with a "range" instead (Slash Blast) also reaches that far in front ([constant RANGE_BOX_MAX]).
## The mobs are then hit in order along the facing, the farthest first, [constant MOB_DELAY_MS] apart.
##
## A ranged weapon's melee try reaches at most [param max_reach] in front; without a mob in reach it is given
## up ([member Swing.abandoned], after the roll) unless [param keep_without_target].
static func start(weapon: AvatarPartData, avatar: Avatar, at: Vector2i, facing_left: bool, prone: bool,
		mobs: Array[Mob], random: CRand32, job: int = 0, max_reach: int = -1, keep_without_target: bool = true,
		skill: SkillData = null, skill_level: int = 0) -> Swing:
	var roll: int = random.next()
	var action: int = (WeaponAttack.choose_skill_action(weapon, skill, roll) if skill != null
			else WeaponAttack.choose_action(weapon, prone, roll))
	if action < 0:
		return null
	var count: int = skill.get_mob_count(skill_level) if skill != null else MAX_TARGETS
	var area: Rect2i = _get_skill_box(skill, skill_level, at, facing_left)
	var found: Array[Mob]
	if area.has_area():
		found = _find_in_area(mobs, area, count)
	else:
		area = WeaponAttack.get_range(weapon, action, at, facing_left, 0, max_reach)
		var reach: Rect2i = _get_range_box(skill, skill_level, at, facing_left)
		if reach.has_area():
			area = area.merge(reach) if area.has_area() else reach
		found = _find_nearest(mobs, area, at, count) if area.has_area() else []
	var swing := _begin(weapon, avatar, action, job, skill, skill_level)
	swing.area = area
	if found.is_empty() and not keep_without_target:
		swing.abandoned = true
		return swing
	_sort_along_facing(found, area, facing_left)
	var lines: int = skill.get_attack_count(skill_level) if skill != null else 1
	for index: int in found.size():
		var target: Target = _target(found[index], weapon, action, skill, skill_level)
		target.hit_offset = WeaponAttack.get_hit_point(area, found[index].get_body_area()) - found[index].shown_position
		for line: int in lines:
			target.line_ms.append(swing.hit_ms + get_mob_delay(index) + line * LINE_DELAY_MS)
		swing.targets.append(target)
	return swing


## Shoots [param bullet] with [param weapon] from a character at [param at] facing [param facing_left]
## (Classic World 0x14292D720). The shot starts [param start_distance] in front of the character
## ([constant SHOT_START]; v83 passes the melee try's reach) and looks for the first of [param mobs] in
## 20 px bands out to the range: the skill's "range", else the weapon's, plus [param range_bonus] (Eye of
## Amazon / Keen Eyes). [param space] drops a target the terrain hides from the character, of foothold
## [param group] (the shot then stops where the terrain is). The projectiles leave when the action's hit lands
## (bullets after the first later) and each line of damage lands when its bullet arrives, 1.5 ms per pixel
## later. A skill fires its "bulletCount" bullets with its own projectile when it has one; with a "mobCount"
## above 1 it takes that many mobs, band by band, and its bullets go to them in turn (Double Shot: one arrow
## each when two are in range). Returns null when the weapon can't shoot.
static func shoot(weapon: AvatarPartData, avatar: Avatar, at: Vector2i, facing_left: bool, mobs: Array[Mob],
		random: CRand32, bullet: BulletData, space: PhysicalSpace, group: int, job: int = 0,
		start_distance: int = SHOT_START, skill: SkillData = null, skill_level: int = 0,
		range_bonus: int = 0) -> Swing:
	var roll: int = random.next()
	var action: int = WeaponAttack.choose_shoot_action(weapon, roll)
	if skill != null and not skill.actions.is_empty():
		action = WeaponAttack.choose_skill_action(weapon, skill, roll)
	if action < 0:
		return null
	var direction: int = -1 if facing_left else 1
	var shot_range: int = skill.get_value(skill_level, "range") if skill != null else 0
	if shot_range <= 0:
		shot_range = WeaponAttack.get_shoot_range(weapon)
	shot_range += range_bonus
	var y: int = at.y - SHOT_HEIGHT
	var start_x: int = at.x + direction * start_distance
	var end_x: int = at.x + direction * shot_range
	var line := Rect2i(mini(start_x, end_x), y, absi(end_x - start_x), 1)
	var count: int = skill.get_mob_count(skill_level) if skill != null else MAX_TARGETS
	var found: Array[Mob] = []
	var ends: Array[Vector2i] = []
	var miss_end := Vector2i(end_x, y)
	var candidates: Array[Mob] = find_all_in_bands(mobs, at.x, start_x, end_x, y, count)
	for mob: Mob in candidates:
		var hit_point: Vector2i = WeaponAttack.get_hit_point(line, mob.get_body_area())
		var blocked: Array = space.find_line_block(at.x, y, hit_point.x, hit_point.y, group)
		if blocked.is_empty():
			found.append(mob)
			ends.append(hit_point)
		elif found.is_empty():
			# The terrain hides the first target: the shot stops there, with no replacement.
			miss_end = blocked[0]
			break
	if candidates.is_empty():
		var blocked: Array = space.find_line_block(at.x, y, miss_end.x, miss_end.y, group)
		if not blocked.is_empty():
			miss_end = blocked[0]
	var swing := _begin(weapon, avatar, action, job, skill, skill_level)
	@warning_ignore("integer_division")
	swing.area = Rect2i(line.position.x, y - shot_range / SHOT_BAND_SLOPE, line.size.x,
			shot_range / SHOT_BAND_SLOPE * 2)
	swing.projectile_attack = bullet.get_attack()
	var bullets: int = maxi(1, skill.get_value(skill_level, "bulletCount", 1)) if skill != null else 1
	var lines_per_bullet: int = skill.get_attack_count(skill_level) if skill != null else 1
	var interval: int = STAR_INTERVAL_MS if bullet.id >= STAR_FIRST_ID and bullet.id <= STAR_LAST_ID \
			else (skill.get_value(skill_level, "ballDelay") if skill != null else 0)
	var animation: SpriteAnimationData = skill.get_ball(skill_level) if skill != null else null
	var targets: Dictionary = {}
	for index: int in bullets:
		var spread := Vector2i(0, SHOT_SPREAD * (2 * index - bullets + 1) if bullets > 1 else 0)
		# Bullet i goes to target i % targets (0x14292D720).
		var aimed: int = index % found.size() if not found.is_empty() else -1
		var shot := Shot.new()
		shot.animation = animation if animation != null else bullet.animation
		shot.start = Vector2i(start_x, y) + spread
		shot.end = (ends[aimed] if aimed >= 0 else miss_end) + spread
		shot.start_ms = swing.hit_ms + index * interval
		shot.flight_ms = int(Vector2(shot.end - shot.start).length() * SHOT_MS_PER_PIXEL)
		swing.shots.append(shot)
		if aimed < 0:
			continue
		var mob: Mob = found[aimed]
		if not targets.has(mob):
			var target: Target = _target(mob, weapon, action, skill, skill_level)
			target.hit_offset = ends[aimed] - mob.shown_position
			targets[mob] = target
			swing.targets.append(target)
		var hit: Target = targets[mob]
		for line_index: int in lines_per_bullet:
			if hit.line_ms.size() < MAX_LINES:
				hit.line_ms.append(shot.start_ms + shot.flight_ms + line_index * LINE_DELAY_MS)
	return swing


## Casts spell [param skill] at [param skill_level] with [param weapon] from a character at [param at] facing
## [param facing_left] (Classic World TryDoingMagicAttack 0x14292F930 → 0x1429323F0, single-target spells):
## from [constant MAGIC_START] in front of the character at [constant SHOT_HEIGHT] above its feet, the first
## of [param mobs] in 20 px bands out to the spell's "range" ([constant MAGIC_RANGE] without one) takes its
## "attackCount" lines when the action's hit lands. The spell's projectile, if it has one, arrives then. A magic
## ball ([constant SkillData.MAGIC_BALL_PROCESS], Energy Bolt) is stopped by the terrain of [param space] like a
## shot; other spells aren't. Returns null when the weapon can't cast it.
static func cast(weapon: AvatarPartData, avatar: Avatar, at: Vector2i, facing_left: bool, mobs: Array[Mob],
		random: CRand32, skill: SkillData, skill_level: int, job: int = 0, space: PhysicalSpace = null,
		group: int = 0) -> Swing:
	var action: int = WeaponAttack.choose_skill_action(weapon, skill, random.next())
	if action < 0:
		return null
	var direction: int = -1 if facing_left else 1
	var magic_range: int = skill.get_value(skill_level, "range")
	if magic_range <= 0:
		magic_range = MAGIC_RANGE
	var y: int = at.y - SHOT_HEIGHT
	var start_x: int = at.x + direction * MAGIC_START
	var end_x: int = at.x + direction * magic_range
	var line := Rect2i(mini(start_x, end_x), y, absi(end_x - start_x), 1)
	var mob: Mob = find_in_bands(mobs, at.x, start_x, end_x, y)
	var end := Vector2i(end_x, y)
	if mob != null:
		end = WeaponAttack.get_hit_point(line, mob.get_body_area())
	if space != null and SkillData.MAGIC_BALL_PROCESS in skill.get_process_types():
		var blocked: Array = space.find_line_block(at.x, y, end.x, end.y, group)
		if not blocked.is_empty():
			mob = null
			end = blocked[0]
	var swing := _begin(weapon, avatar, action, job, skill, skill_level)
	swing.magic = true
	@warning_ignore("integer_division")
	swing.area = Rect2i(line.position.x, y - magic_range / SHOT_BAND_SLOPE, line.size.x,
			magic_range / SHOT_BAND_SLOPE * 2)
	var ball: SpriteAnimationData = skill.get_ball(skill_level)
	if ball != null:
		# The projectile is assumed to fly at the shot speed and arrive as the hit lands.
		var shot := Shot.new()
		shot.animation = ball
		shot.start = Vector2i(start_x, y)
		shot.end = end
		shot.flight_ms = mini(int(Vector2(end - shot.start).length() * SHOT_MS_PER_PIXEL), swing.hit_ms)
		shot.start_ms = swing.hit_ms - shot.flight_ms
		swing.shots.append(shot)
	if mob != null:
		var target: Target = _target(mob, weapon, action, skill, skill_level)
		target.hit_offset = end - mob.shown_position
		for line_index: int in skill.get_attack_count(skill_level):
			target.line_ms.append(swing.hit_ms + line_index * LINE_DELAY_MS)
		swing.targets.append(target)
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


## Up to [param count] different [param mobs] in the bands of [method find_in_bands], band by band (spawn order
## within a band). Classic World's search for a shot's other targets runs in its protected code; this order is
## assumed.
static func find_all_in_bands(mobs: Array[Mob], from_x: int, start_x: int, end_x: int, y: int,
		count: int) -> Array[Mob]:
	var found: Array[Mob] = []
	var x: int = start_x
	var rightward: bool = start_x <= end_x
	while found.size() < count and ((x < end_x) if rightward else (x > end_x)):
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
			if found.size() < count and mob not in found and mob.can_be_hit() and band.intersects(mob.get_hit_area()):
				found.append(mob)
	return found


## How much later than the first the mob at [param index] of an attack's hit order is hit.
static func get_mob_delay(index: int) -> int:
	if ClientRules.classic_world:
		return MOB_DELAY_MS * index
	return mini(V83_MOB_DELAY_MS * index, V83_MAX_MOB_DELAY_MS)


## The knockback type a melee hit of [param damage] with [param weapon] gives [param mob]: 2 when
## [param random] rolls under the weapon's "knockback" chance (clamped to 0..100), else 1.
## Classic World (TryDoingMeleeAttack 0x142924230) doesn't roll for bosses or mobs with "defenseMob",
## "ignoreMoveImpact" or "invincible"; v83 (0x950921) always rolls, and needs [param damage] to reach the mob's
## "pushed". Shots and spells push with type 1 and roll nothing.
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
static func _begin(weapon: AvatarPartData, avatar: Avatar, action: int, job: int, skill: SkillData,
		skill_level: int) -> Swing:
	var swing := Swing.new()
	swing.action = action
	swing.action_name = WeaponAttack.get_action_name(action)
	swing.delay_scale = WeaponAttack.get_delay_scale(weapon, job)
	swing.hit_ms = WeaponAttack.get_hit_ms(avatar.parts[0] if not avatar.parts.is_empty() else null,
			swing.action_name, avatar.get_action_duration(swing.action_name, swing.delay_scale))
	swing.skill = skill
	swing.skill_level = skill_level
	return swing


## [param mob] as a target of [param action]: the skill's hit animations, else the weapon's hit effect.
static func _target(mob: Mob, weapon: AvatarPartData, action: int, skill: SkillData, skill_level: int) -> Target:
	var target := Target.new()
	target.mob = mob
	if skill != null and not skill.get_hits(skill_level).is_empty():
		target.hit_animations = skill.get_hits(skill_level)
	else:
		target.hit_effect = WeaponAttack.get_hit_effect_name(weapon, action, randi())
	return target


## [param skill]'s own box at [param skill_level] ("lt"/"rb", mirrored when facing right) at [param at];
## empty when it has none.
static func _get_skill_box(skill: SkillData, skill_level: int, at: Vector2i, facing_left: bool) -> Rect2i:
	if skill == null or skill.levels.is_empty():
		return Rect2i()
	var level: Dictionary = skill.levels[clampi(skill_level, 1, skill.levels.size()) - 1]
	if not (level.get("lt") is Vector2i and level.get("rb") is Vector2i):
		return Rect2i()
	var top_left: Vector2i = level["lt"]
	var bottom_right: Vector2i = level["rb"]
	var area := Rect2i(top_left, bottom_right - top_left)
	if not area.has_area():
		return Rect2i()
	if not facing_left:
		area = Rect2i(-area.end.x, area.position.y, area.size.x, area.size.y)
	return Rect2i(area.position + at, area.size)


## The box a skill with a "range" and no box of its own reaches at [param skill_level] (0x140852EA0), at
## [param at] facing [param facing_left]; empty without a range.
static func _get_range_box(skill: SkillData, skill_level: int, at: Vector2i, facing_left: bool) -> Rect2i:
	if skill == null or skill.get_attack_kind() != SkillData.AttackKind.MELEE:
		return Rect2i()
	var reach: int = mini(skill.get_value(skill_level, "range"), RANGE_BOX_MAX)
	if reach <= RANGE_BOX_NEAR:
		return Rect2i()
	var area := Rect2i(-reach, -RANGE_BOX_HEIGHT, reach - RANGE_BOX_NEAR, RANGE_BOX_HEIGHT)
	if not facing_left:
		area = Rect2i(-area.end.x, area.position.y, area.size.x, area.size.y)
	return Rect2i(area.position + at, area.size)


## The first [param count] of [param mobs] (spawn order) that can be hit in [param area]
## (CMobPool::FindHitMobInRect 0x141D8C050).
static func _find_in_area(mobs: Array[Mob], area: Rect2i, count: int) -> Array[Mob]:
	var found: Array[Mob] = []
	for mob: Mob in mobs:
		if found.size() >= count:
			break
		if mob.can_be_hit() and area.intersects(mob.get_hit_area()):
			found.append(mob)
	return found


## The [param count] of [param mobs] in [param area] nearest to [param at] (shown positions): up to
## [constant MAX_CANDIDATES] collected in spawn order, then sorted by distance keeping ties in that order
## (0x141D7F890).
static func _find_nearest(mobs: Array[Mob], area: Rect2i, at: Vector2i, count: int) -> Array[Mob]:
	var found: Array[Mob] = _find_in_area(mobs, area, MAX_CANDIDATES)
	for index: int in range(1, found.size()):
		var mob: Mob = found[index]
		var distance: int = (mob.shown_position - at).length_squared()
		var place: int = index
		while place > 0 and (found[place - 1].shown_position - at).length_squared() > distance:
			found[place] = found[place - 1]
			place -= 1
		found[place] = mob
	return found.slice(0, count)


## Orders [param found] by where [param area] strikes them along the facing, the farthest first, keeping ties
## in order (SortAttackEntriesByHitX 0x1429A1A40).
static func _sort_along_facing(found: Array[Mob], area: Rect2i, facing_left: bool) -> void:
	var direction: int = -1 if facing_left else 1
	for index: int in range(1, found.size()):
		var mob: Mob = found[index]
		var x: int = WeaponAttack.get_hit_point(area, mob.get_body_area()).x * direction
		var place: int = index
		while place > 0 and WeaponAttack.get_hit_point(area, found[place - 1].get_body_area()).x * direction < x:
			found[place] = found[place - 1]
			place -= 1
		found[place] = mob
