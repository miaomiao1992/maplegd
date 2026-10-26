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
## Each mob after the first is hit this much later (0x1409918B0).
const MOB_DELAY_MS: int = 90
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
## Throwing stars leave this far apart (get_bullet_interval 0x1428555C0); a shooting skill with more than one
## bullet and a "ballDelay" list uses that instead.
const STAR_INTERVAL_MS: int = 120
## A skill's bullets spread 5 px apart instead of 7 when there are more than two (get_ball_y_spread).
const SHOT_WIDE_SPREAD: int = 5
## Balls of [constant SkillData.FORWARD_BALL_SKILLS] start this far in front of the character.
const BALL_FORWARD: int = 30
## A shooting skill without the band line (process type 119) searches a box this far above and below the shot
## line (its own lt/rb aren't used yet; SkillStep_SetShootRect 0x1429FC8C0).
const SHOT_BOX_REACH: int = 10
## The "ballDelay" keys a skill lists its bullets' delays under ("ballDelay", "ballDelay1" … "ballDelay7").
const MAX_BALL_DELAYS: int = 8
const STAR_FIRST_ID: int = 2070000
const STAR_LAST_ID: int = 2079999
## Spells start this far in front of the character and reach the skill's "range", or this far without one
## (0x14292F930 / 0x1429323F0).
const MAGIC_START: int = 50
const MAGIC_RANGE: int = 300
## Legacy magic areas (Heal) space their targets this far apart (combat.md 21).
const LEGACY_AREA_DELAY_MS: int = 50
## A target without a push goal; how far past Rush's box edge its push goes (combat.md 18).
const NO_PUSH_TARGET: int = -(1 << 30)
const RUSH_PUSH_PAST: int = 30
## The mob templates no push beyond type 1 reaches (combat.md 18).
const PUSH_IMMUNE_KEYS: Array[String] = ["defenseMob", "ignoreMoveImpact", "boss", "invincible"]
## A skill with both of these processes rolls no knockback (Poison Breath's cloud, Arrow Bomb's explosion).
const NO_ROLL_PROCESSES: Array[int] = [19, 27]
## Power Knockback: when its "prop" passes for an attack, every mob it hits that isn't a boss is pushed its "x"
## (200 px) the way the character faces (Classic World QueueDamage step 0x142A00F30).
const POWER_KNOCKBACK: int = 3001003
## Skills of process type 1 roll the weapon's knockback chance like a basic attack; other skills don't.
const KNOCKBACK_ROLL_PROCESS: int = 1


## A mob an attack reaches: the hit effect it shows (a hit.img effect name, or a skill's animations), where it
## struck relative to the mob's shown position, and when each line of damage lands, in ms after the attack
## starts.
class Target:
	var mob: Mob
	var hit_effect: String = ""
	var hit_animations: Array = []
	var hit_offset := Vector2i.ZERO
	var line_ms: Array[int] = []
	## A Rush push's goal x (knockback type 5; combat.md 18), or [constant NO_PUSH_TARGET].
	var push_to_x: int = NO_PUSH_TARGET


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


## A speed bonus for the next attacks built (a Booster's x; combat.md 7), set by the character before it attacks:
## the builders pass only the job down.
static var speed_bonus: int = 0


## Starts a melee attack with [param weapon] by a character at [param at] (its shown position) facing
## [param facing_left], lying down when [param prone], against [param mobs] (in spawn order).
## [param avatar] gives the action's frames and [param random] is the character's own generator
## (CWvsContext +0x3534), which rolls once per attack. Returns null when the weapon can't attack.
##
## The area is a skill's own box ("lt"/"rb", mirrored by the facing), else the action's afterimage range; the
## nearest mobs in it are kept (up to [constant MAX_CANDIDATES] collected in spawn order, ties keeping it; a
## skill keeps "mobCount" of them; SkillStep_FindTargets 0x1429FD690). Spawn order only counts for process
## type 58, which no live skill has. A skill with process type [constant SkillData.REACH_PROCESS] (Slash Blast,
## Power Knockback) stretches the swing's front edge to its "range" from the character, but only when a mob is
## inside the swing itself.
##
## A basic attack hits its mobs in order along the facing, the farthest first (the legacy path,
## SortAttackEntriesByHitX 0x1429A1A40); a skill hits them nearest first (SkillStep_QueueDamage 0x142A00F30).
## Each is [constant MOB_DELAY_MS] after the one before.
##
## A ranged weapon's melee try reaches at most [param max_reach] in front; without a mob in reach it is given
## up ([member Swing.abandoned], after the roll) unless [param keep_without_target].
static func start(
	weapon: AvatarPartData,
	avatar: Avatar,
	at: Vector2i,
	facing_left: bool,
	prone: bool,
	mobs: Array[Mob],
	random: CRand32,
	stats: CharacterStats = null,
	max_reach: int = -1,
	keep_without_target: bool = true,
	skill: SkillData = null,
	skill_level: int = 0,
) -> Swing:
	var job: int = stats.job if stats != null else 0
	var roll: int = random.next()
	var action: int = WeaponAttack.choose_action(weapon, prone, roll)
	if skill != null:
		# A Final Attack swings with the weapon's alternate row (combat.md 6).
		action = (
			WeaponAttack.choose_final_attack_action(weapon, false, roll)
			if skill.is_final_attack()
			else WeaponAttack.choose_skill_action(weapon, skill, roll)
		)
	if action < 0:
		return null
	var count: int = skill.get_mob_count(skill_level) if skill != null else MAX_TARGETS
	var area: Rect2i = _get_skill_box(skill, skill_level, at, facing_left)
	var found: Array[Mob]
	if area.has_area():
		found = _find_nearest(mobs, area, at, count)
	else:
		# The afterimage set is the weapon mastery (animation-and-effects.md 9).
		area = WeaponAttack.get_range(
			weapon,
			action,
			at,
			facing_left,
			stats.weapon_mastery if stats != null else 0,
			max_reach,
		)
		if (
			area.has_area() and skill != null and SkillData.REACH_PROCESS in skill.get_process_types()
			and not _find_in_area(mobs, area, 1).is_empty()
		):
			area = _stretch_front(area, at, facing_left, skill.get_value(skill_level, "range"))
		found = _find_nearest(mobs, area, at, count) if area.has_area() else []
	var swing := _begin(weapon, avatar, action, job, skill, skill_level)
	swing.area = area
	if found.is_empty() and not keep_without_target:
		swing.abandoned = true
		return swing
	if skill == null:
		_sort_along_facing(found, area, facing_left)
	var lines: int = skill.get_attack_count(skill_level) if skill != null else 1
	for index: int in found.size():
		var target: Target = _target(found[index], weapon, action, skill, skill_level)
		target.hit_offset = WeaponAttack.get_hit_point(area, found[index].get_body_area()) - found[index].shown_position
		for line: int in lines:
			target.line_ms.append(swing.hit_ms + get_mob_delay(index) + line * LINE_DELAY_MS)
		swing.targets.append(target)
	return swing


## Shoots [param bullet] with [param weapon] from a character at [param at] facing [param facing_left], a basic
## shot (0x14292D720). The shot starts [constant SHOT_START] in front of the character and looks for the first of
## [param mobs] in 20 px bands out to the weapon's range plus [param range_bonus] (Eye of Amazon / Keen Eyes).
## [param space] drops a target the terrain hides from the character, of foothold [param group] (the shot then
## stops where the terrain is). The projectile leaves when the action's hit lands and the damage lands when it arrives,
## 1.5 ms per pixel later. Returns null when the weapon can't shoot.
static func shoot(
	weapon: AvatarPartData,
	avatar: Avatar,
	at: Vector2i,
	facing_left: bool,
	mobs: Array[Mob],
	random: CRand32,
	bullet: BulletData,
	space: PhysicalSpace,
	group: int,
	job: int = 0,
	range_bonus: int = 0,
) -> Swing:
	var action: int = WeaponAttack.choose_shoot_action(weapon, random.next())
	if action < 0:
		return null
	var direction: int = -1 if facing_left else 1
	var shot_range: int = WeaponAttack.get_shoot_range(weapon) + range_bonus
	var y: int = at.y - SHOT_HEIGHT
	var start_x: int = at.x + direction * SHOT_START
	var end_x: int = at.x + direction * shot_range
	var line := Rect2i(mini(start_x, end_x), y, absi(end_x - start_x), 1)
	var mob: Mob = find_in_bands(mobs, at.x, start_x, end_x, y)
	var end := Vector2i(end_x, y)
	if mob != null:
		end = WeaponAttack.get_hit_point(line, mob.get_body_area())
	var blocked: Array = space.find_line_block(at.x, y, end.x, end.y, group)
	if not blocked.is_empty():
		mob = null
		end = blocked[0]
	var swing := _begin(weapon, avatar, action, job, null, 0)
	@warning_ignore("integer_division")
	swing.area = Rect2i(
		line.position.x,
		y - shot_range / SHOT_BAND_SLOPE,
		line.size.x,
		shot_range / SHOT_BAND_SLOPE * 2,
	)
	swing.projectile_attack = bullet.get_attack()
	var shot := Shot.new()
	shot.animation = bullet.animation
	shot.start = Vector2i(start_x, y)
	shot.end = end
	shot.start_ms = swing.hit_ms
	shot.flight_ms = int(Vector2(end - shot.start).length() * SHOT_MS_PER_PIXEL)
	swing.shots.append(shot)
	if mob != null:
		var target: Target = _target(mob, weapon, action, null, 0)
		target.hit_offset = end - mob.shown_position
		target.line_ms.append(shot.start_ms + shot.flight_ms)
		swing.targets.append(target)
	return swing


## Fires shooting skill [param skill] at [param skill_level] with [param weapon] and [param bullet] from a
## character at [param at] facing [param facing_left] (Classic World's skill process engine:
## SkillStep_SetBandLine 0x1429FCAE0, SkillStep_FindTargets 0x1429FD690, SkillComponent::PrepareShoot
## 0x142079D50, SkillStep_QueueDamage 0x142A00F30; see decomp/notes/research_passes/skills_projectiles.md):
##
## - targets: up to "mobCount" of [param mobs] in 20 px bands from 65 px out to [param shot_range] (process
##   type 119; otherwise the nearest in a 20 px tall box), nearest first by distance from the origin (the
##   character at feet − 28); one the terrain of [param space] hides (foothold [param group]) is dropped, not
##   replaced;
## - "bulletCount" balls leave the origin (30 px further forward with process type 134) when the action's hit
##   lands, later ones after the "ballDelay" list (else 120 ms apart for stars), spread 7 px apart (5 for
##   more than two), and fly 1.5 ms per pixel to their target's hit point (x jittered by a few pixels), else to
##   the end of the range or the terrain;
## - with process type 117, ball i goes to target i % targets, which takes that slot's balls × "attackCount"
##   lines, line k when ball k / attackCount arrives; without it every ball flies at the farthest target and
##   each target is hit as a ball passes it (Iron Arrow's pierce);
## - without process type 134, line k lands 120 ms × k later (CMob::QueueDamage).
##
## Returns null when the weapon can't shoot.
static func shoot_skill(
	weapon: AvatarPartData,
	avatar: Avatar,
	at: Vector2i,
	facing_left: bool,
	mobs: Array[Mob],
	random: CRand32,
	bullet: BulletData,
	space: PhysicalSpace,
	group: int,
	job: int,
	skill: SkillData,
	skill_level: int,
	shot_range: int,
) -> Swing:
	var roll: int = random.next()
	var action: int = (
		WeaponAttack.choose_skill_action(weapon, skill, roll)
		if not skill.actions.is_empty()
		else WeaponAttack.choose_shoot_action(weapon, roll)
	)
	if skill.is_final_attack():
		action = WeaponAttack.choose_final_attack_action(weapon, true, roll)
	if action < 0:
		return null
	var processes: Array[int] = skill.get_process_types()
	var direction: int = -1 if facing_left else 1
	var origin := Vector2i(at.x, at.y - SHOT_HEIGHT)
	var near_x: int = at.x + direction * SHOT_START
	var far_x: int = at.x + direction * shot_range
	var count: int = skill.get_mob_count(skill_level)
	var area: Rect2i
	var candidates: Array[Mob]
	if SkillData.BAND_LINE_PROCESS in processes:
		area = Rect2i(mini(near_x, far_x), origin.y, absi(far_x - near_x), 1)
		candidates = find_all_in_bands(mobs, at.x, near_x, far_x, origin.y, count)
	else:
		area = Rect2i(mini(near_x, far_x), origin.y - SHOT_BOX_REACH, absi(far_x - near_x), SHOT_BOX_REACH * 2)
		candidates = _find_nearest(mobs, area, origin, count)
	_sort_by_distance(candidates, origin)
	var found: Array[Mob] = []
	var ends: Array[Vector2i] = []
	var miss_end := Vector2i(far_x, origin.y)
	var wall: Array = space.find_line_block(origin.x, origin.y, miss_end.x, miss_end.y, group)
	if not wall.is_empty():
		miss_end = wall[0]
	for mob: Mob in candidates:
		var hit_point: Vector2i = WeaponAttack.get_hit_point(area, mob.get_body_area())
		var blocked: Array = space.find_line_block(origin.x, origin.y, hit_point.x, hit_point.y, group)
		if blocked.is_empty():
			found.append(mob)
			ends.append(hit_point)
		else:
			miss_end = blocked[0]
	var swing := _begin(weapon, avatar, action, job, skill, skill_level)
	@warning_ignore("integer_division")
	swing.area = (
		Rect2i(area.position.x, origin.y - shot_range / SHOT_BAND_SLOPE, area.size.x, shot_range / SHOT_BAND_SLOPE * 2)
		if area.size.y == 1
		else area
	)
	swing.projectile_attack = bullet.get_attack()
	var bullets: int = maxi(1, skill.get_value(skill_level, "bulletCount", 1))
	var lines_per_ball: int = skill.get_attack_count(skill_level)
	var spread_unit: int = SHOT_SPREAD if bullets <= 2 else SHOT_WIDE_SPREAD
	var delays: Array[int] = _get_ball_delays(skill, skill_level)
	var star: bool = bullet.id >= STAR_FIRST_ID and bullet.id <= STAR_LAST_ID
	var spread_targets: bool = SkillData.SPREAD_PROCESS in processes
	var animation: SpriteAnimationData = skill.get_ball(skill_level)
	var ball_start: Vector2i = origin
	if skill.id in SkillData.FORWARD_BALL_SKILLS:
		ball_start.x += direction * BALL_FORWARD
	var slots: Array = []
	for index: int in found.size():
		slots.append([])
	for index: int in bullets:
		var delay: int = 0
		if bullets > 1 and not delays.is_empty():
			for previous: int in mini(index, delays.size()):
				delay += delays[previous]
		else:
			delay = index * (STAR_INTERVAL_MS if star else 0)
		var aimed: int = -1
		if spread_targets and not found.is_empty():
			aimed = index % found.size()
		elif not spread_targets and found.size() >= count:
			# A piercing arrow (Iron Arrow) ends at target number mobCount when that many were chosen, else flies
			# on to the wall or its full range (skills.md 37).
			aimed = count - 1
		var end: Vector2i = ends[aimed] if aimed >= 0 else miss_end
		end.x += randi_range(-2, 4) if facing_left else randi_range(-4, 2)
		var spread := Vector2i(0, spread_unit * (2 * index - bullets + 1) if bullets > 1 else 0)
		var shot := Shot.new()
		shot.animation = animation if animation != null else bullet.animation
		shot.start = ball_start + spread
		shot.end = end + spread
		shot.start_ms = swing.hit_ms + delay
		shot.flight_ms = int(Vector2(shot.end - shot.start).length() * SHOT_MS_PER_PIXEL)
		swing.shots.append(shot)
		if aimed >= 0 and spread_targets:
			(slots[aimed] as Array).append(shot)
	var line_delay: int = 0 if SkillData.PROJECTILE_TIMING_PROCESS in processes else LINE_DELAY_MS
	for index: int in found.size():
		var mob: Mob = found[index]
		var target: Target = _target(mob, weapon, action, skill, skill_level)
		target.hit_offset = ends[index] - mob.shown_position
		var balls: Array = slots[index] if spread_targets else swing.shots
		for line: int in mini(balls.size() * lines_per_ball, MAX_LINES):
			@warning_ignore("integer_division")
			var ball: Shot = balls[line / lines_per_ball]
			var arrival: int = ball.start_ms + ball.flight_ms
			if not spread_targets:
				# A piercing ball hits each mob as it passes it.
				arrival = ball.start_ms + int(Vector2(ends[index] - ball.start).length() * SHOT_MS_PER_PIXEL)
			target.line_ms.append(arrival + line * line_delay)
		if not target.line_ms.is_empty():
			swing.targets.append(target)
	return swing


## Casts spell [param skill] at [param skill_level] with [param weapon] from a character at [param at] facing
## [param facing_left] (Classic World TryDoingMagicAttack 0x14292F930 → 0x1429323F0, single-target spells):
## from [constant MAGIC_START] in front of the character at [constant SHOT_HEIGHT] above its feet, the first
## of [param mobs] in 20 px bands out to the spell's "range" ([constant MAGIC_RANGE] without one) takes its
## "attackCount" lines. A magic ball ([constant SkillData.MAGIC_BALL_PROCESS], Energy Bolt) is a projectile like
## a shot: stopped by the terrain of [param space], launched when the action's hit lands, its lines landing when it
## arrives (120 ms apart without process 134); other spells land when the hit lands. Spells play at the base speed 6 whatever the weapon (0x14292F930). Returns null
## when the weapon can't cast it.
static func cast(
	weapon: AvatarPartData,
	avatar: Avatar,
	at: Vector2i,
	facing_left: bool,
	mobs: Array[Mob],
	random: CRand32,
	skill: SkillData,
	skill_level: int,
	job: int = 0,
	space: PhysicalSpace = null,
	group: int = 0,
) -> Swing:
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
	var swing := _begin(weapon, avatar, action, job, skill, skill_level, WeaponAttack.DEFAULT_SPEED)
	swing.magic = true
	@warning_ignore("integer_division")
	swing.area = Rect2i(
		line.position.x,
		y - magic_range / SHOT_BAND_SLOPE,
		line.size.x,
		magic_range / SHOT_BAND_SLOPE * 2,
	)
	var ball: SpriteAnimationData = skill.get_ball(skill_level)
	# A magic ball is a real projectile, like a shot: it leaves from the character when the action's hit lands,
	# flies 1.5 ms per pixel to its (jittered) end, and the damage lands when it arrives. Other spells' balls are
	# assumed to arrive as the hit lands.
	var magic_ball: bool = ball != null and SkillData.MAGIC_BALL_PROCESS in skill.get_process_types()
	# Three Snails' shell is the legacy magic ball (skills.md 10): from (x ± 50, feet − 28) at the hit time, flying
	# trunc(distance × 1.5) ms, the damage landing on arrival (one ball: its bulletCount is 1).
	var legacy_ball: bool = ball != null and skill.id == SkillData.THREE_SNAILS
	var arrival_ms: int = swing.hit_ms
	if ball != null:
		var shot := Shot.new()
		shot.animation = ball
		shot.end = end
		if legacy_ball:
			shot.start = Vector2i(start_x, y)
			shot.start_ms = swing.hit_ms
			shot.flight_ms = int(Vector2(shot.end - shot.start).length() * SHOT_MS_PER_PIXEL)
			arrival_ms = shot.start_ms + shot.flight_ms
		elif magic_ball:
			shot.end.x += randi_range(-2, 4) if facing_left else randi_range(-4, 2)
			shot.start = Vector2i(at.x, y)
			shot.start_ms = swing.hit_ms
			shot.flight_ms = int(Vector2(shot.end - shot.start).length() * SHOT_MS_PER_PIXEL)
			arrival_ms = shot.start_ms + shot.flight_ms
		else:
			shot.start = Vector2i(start_x, y)
			shot.flight_ms = mini(int(Vector2(end - shot.start).length() * SHOT_MS_PER_PIXEL), swing.hit_ms)
			shot.start_ms = swing.hit_ms - shot.flight_ms
		swing.shots.append(shot)
	if mob != null:
		var target: Target = _target(mob, weapon, action, skill, skill_level)
		target.hit_offset = end - mob.shown_position
		var line_delay: int = (
			0
			if magic_ball and SkillData.PROJECTILE_TIMING_PROCESS in skill.get_process_types()
			else LINE_DELAY_MS
		)
		for line_index: int in skill.get_attack_count(skill_level):
			target.line_ms.append(arrival_ms + line_index * line_delay)
		swing.targets.append(target)
	return swing


## Heal's attack (skills.md 28; combat.md 15): the skill's lt / rb box centered on the character (0x1429323F0;
## Phase 4 audit P4-11), the undead mobs in it up to min(mobCount, 15) nearest first, then shuffled with
## [param shuffle_random] (the attack generator: each i swaps with a drawn index); 50 ms × index after the hit; at
## the base speed. [param random] picks the action. Returns null when the weapon can't cast it.
static func cast_heal(
	weapon: AvatarPartData,
	avatar: Avatar,
	at: Vector2i,
	facing_left: bool,
	mobs: Array[Mob],
	random: CRand32,
	skill: SkillData,
	skill_level: int,
	job: int = 0,
	shuffle_random: CRand32 = null,
) -> Swing:
	var action: int = WeaponAttack.choose_skill_action(weapon, skill, random.next())
	if action < 0:
		return null
	var area: Rect2i = _get_skill_box(skill, skill_level, at, facing_left)
	var undead: Array[Mob] = mobs.filter(
		func(mob: Mob) -> bool:
			return int(mob.data.get_info("undead", 0)) != 0,
	)
	var found: Array[Mob] = (
		_find_nearest(undead, area, at, mini(skill.get_mob_count(skill_level), MAX_CANDIDATES))
		if area.has_area()
		else []
	)
	if shuffle_random == null:
		shuffle_random = random
	for index: int in found.size():
		var other: int = shuffle_random.next() % found.size()
		var kept: Mob = found[index]
		found[index] = found[other]
		found[other] = kept
	var swing := _begin(weapon, avatar, action, job, skill, skill_level, WeaponAttack.DEFAULT_SPEED)
	swing.magic = true
	swing.area = area
	for index: int in found.size():
		var target: Target = _target(found[index], weapon, action, skill, skill_level)
		target.hit_offset = WeaponAttack.get_hit_point(area, found[index].get_body_area()) - found[index].shown_position
		target.line_ms.append(swing.hit_ms + LEGACY_AREA_DELAY_MS * index)
		swing.targets.append(target)
	return swing


## Rush (skills.md 25): its action by weapon, its targets up to mobCount nearest first in its level's lt / rb box
## (mirrored when facing right) at the starting position; a melee attack whose targets are pushed (type 5) to
## [constant RUSH_PUSH_PAST] px past the box edge on the facing side (combat.md 18). The dash itself is the
## player's.
static func rush(
	weapon: AvatarPartData,
	avatar: Avatar,
	at: Vector2i,
	facing_left: bool,
	mobs: Array[Mob],
	random: CRand32,
	skill: SkillData,
	skill_level: int,
	job: int = 0,
) -> Swing:
	var action: int = WeaponAttack.choose_skill_action(weapon, skill, random.next())
	if action < 0:
		return null
	var swing := _begin(weapon, avatar, action, job, skill, skill_level)
	swing.area = _get_skill_box(skill, skill_level, at, facing_left)
	var found: Array[Mob] = (
		_find_nearest(mobs, swing.area, at, skill.get_mob_count(skill_level))
		if swing \
				.area \
				.has_area()
		else []
	)
	var push_to_x: int = swing.area.position.x - RUSH_PUSH_PAST if facing_left else swing.area.end.x + RUSH_PUSH_PAST
	for index: int in found.size():
		var target: Target = _target(found[index], weapon, action, skill, skill_level)
		target.push_to_x = push_to_x
		target.hit_offset = (
			WeaponAttack.get_hit_point(swing.area, found[index].get_body_area()) - found[index].shown_position
		)
		for line: int in skill.get_attack_count(skill_level):
			target.line_ms.append(swing.hit_ms + get_mob_delay(index) + line * LINE_DELAY_MS)
		swing.targets.append(target)
	return swing


## A triggered sub-skill (skills.md 26: Poison Breath's cloud, Arrow Bomb's explosion) fired on the mob at
## [param center]: its own lt / rb box around that mob (facing as the character), up to mobCount nearest the mob
## first, its lines from now [constant LINE_DELAY_MS] apart; the magic packet when its processes include 2 or 116.
## No action plays.
static func sub_skill(
	weapon: AvatarPartData,
	center: Vector2i,
	facing_left: bool,
	mobs: Array[Mob],
	skill: SkillData,
	skill_level: int,
) -> Swing:
	var swing := Swing.new()
	swing.action = -1
	swing.skill = skill
	swing.skill_level = skill_level
	var processes: Array[int] = skill.get_process_types()
	swing.magic = SkillData.BOX_MAGIC_PROCESS in processes or SkillData.MAGIC_BALL_PROCESS in processes
	swing.area = _get_skill_box(skill, skill_level, center, facing_left)
	var found: Array[Mob] = (
		_find_nearest(mobs, swing.area, center, skill.get_mob_count(skill_level))
		if swing \
				.area \
				.has_area()
		else []
	)
	for index: int in found.size():
		var target: Target = _target(found[index], weapon, -1, skill, skill_level)
		for line: int in skill.get_attack_count(skill_level):
			target.line_ms.append(get_mob_delay(index) + line * LINE_DELAY_MS)
		swing.targets.append(target)
	return swing


## A process-2 spell (Magic Claw, Slow, Cold Beam, Thunder Bolt; skills.md 22, combat.md 16, 20-21): its targets
## from a band-line search (marker 119) or its own lt / rb box, nearest first, up to mobCount, then shuffled with
## [param random]; no terrain check; per-mob delay 90 ms × index after the hit, lines [constant LINE_DELAY_MS]
## apart. Cast at the base speed like every spell. Returns null when the weapon can't cast it.
static func cast_area(
	weapon: AvatarPartData,
	avatar: Avatar,
	at: Vector2i,
	facing_left: bool,
	mobs: Array[Mob],
	random: CRand32,
	skill: SkillData,
	skill_level: int,
	job: int = 0,
) -> Swing:
	var action: int = WeaponAttack.choose_skill_action(weapon, skill, random.next())
	if action < 0:
		return null
	var count: int = skill.get_mob_count(skill_level)
	var found: Array[Mob] = []
	var area: Rect2i
	if SkillData.BAND_LINE_PROCESS in skill.get_process_types():
		var direction: int = -1 if facing_left else 1
		var magic_range: int = skill.get_value(skill_level, "range")
		if magic_range <= 0:
			magic_range = MAGIC_RANGE
		var y: int = at.y - SHOT_HEIGHT
		var start_x: int = at.x + direction * MAGIC_START
		var end_x: int = at.x + direction * magic_range
		found = find_all_in_bands(mobs, at.x, start_x, end_x, y, mini(count, MAX_CANDIDATES))
		_sort_by_distance(found, at)
		@warning_ignore("integer_division")
		area = Rect2i(
			mini(start_x, end_x),
			y - magic_range / SHOT_BAND_SLOPE,
			absi(end_x - start_x),
			magic_range / SHOT_BAND_SLOPE * 2,
		)
	else:
		area = _get_skill_box(skill, skill_level, at, facing_left)
		found = _find_nearest(mobs, area, at, count) if area.has_area() else []
	# Shuffled with its own generator (CW: an mt19937 seeded per call from the OS, std::shuffle): it draws nothing
	# from the client's generators (combat.md 16).
	found.shuffle()
	var swing := _begin(weapon, avatar, action, job, skill, skill_level, WeaponAttack.DEFAULT_SPEED)
	swing.magic = true
	swing.area = area
	var lines: int = skill.get_attack_count(skill_level)
	for index: int in found.size():
		var target: Target = _target(found[index], weapon, action, skill, skill_level)
		target.hit_offset = WeaponAttack.get_hit_point(area, found[index].get_body_area()) - found[index].shown_position
		for line: int in lines:
			target.line_ms.append(swing.hit_ms + get_mob_delay(index) + line * LINE_DELAY_MS)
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
			if mob.can_be_hit() and mob.is_hit_by(band):
				return mob
	return null


## Up to [param count] different [param mobs] in the bands of [method find_in_bands], band by band (spawn order
## within a band). Classic World's search for a shot's other targets runs in its protected code; this order is
## assumed.
static func find_all_in_bands(
	mobs: Array[Mob],
	from_x: int,
	start_x: int,
	end_x: int,
	y: int,
	count: int,
) -> Array[Mob]:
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
			if found.size() < count and mob not in found and mob.can_be_hit() and mob.is_hit_by(band):
				found.append(mob)
	return found


## The delays between a skill's bullets ("ballDelay", "ballDelay1", …), empty without any.
static func _get_ball_delays(skill: SkillData, skill_level: int) -> Array[int]:
	var delays: Array[int] = []
	for index: int in MAX_BALL_DELAYS:
		var delay: int = skill.get_value(skill_level, "ballDelay" if index == 0 else "ballDelay%d" % index)
		if delay <= 0:
			break
		delays.append(delay)
	return delays


## Orders [param found] by squared distance from [param origin], nearest first, keeping ties in order
## (SortMobsByDistance2 0x142A0DE10).
static func _sort_by_distance(found: Array[Mob], origin: Vector2i) -> void:
	for index: int in range(1, found.size()):
		var mob: Mob = found[index]
		var distance: int = (mob.shown_position - origin).length_squared()
		var place: int = index
		while place > 0 and (found[place - 1].shown_position - origin).length_squared() > distance:
			found[place] = found[place - 1]
			place -= 1
		found[place] = mob


## How much later than the first the mob at [param index] of an attack's hit order is hit.
static func get_mob_delay(index: int) -> int:
	return MOB_DELAY_MS * index


## The knockback type a melee hit with [param weapon] gives [param mob]: 2 when [param random] rolls under the
## weapon's "knockback" chance (clamped to 0..100), else 1. Bosses and mobs with "defenseMob", "ignoreMoveImpact"
## or "invincible" aren't rolled for (TryDoingMeleeAttack 0x142924230). Shots and spells push with type 1 and roll
## nothing.
static func roll_knockback(weapon: AvatarPartData, mob: MobData, random: CRand32) -> int:
	var chance: int = clampi(int(weapon.info.get("knockback", 0)) if weapon != null else 0, 0, 100)
	if is_push_immune(mob):
		return 1
	return 2 if random.next() % 100 < chance else 1


## Whether [param mob]'s template takes no push beyond type 1 (boss, defenseMob, ignoreMoveImpact, invincible).
static func is_push_immune(mob: MobData) -> bool:
	return PUSH_IMMUNE_KEYS.any(
		func(key: String) -> bool:
			return int(mob.get_info(key, 0)) != 0,
	)


## The knockback type a hit of melee skill [param skill] gives [param mob] (Classic World QueueDamage step
## 0x142A00F30; combat.md 18): none beyond type 1 for mobs with "defenseMob", "ignoreMoveImpact", "boss" or
## "invincible"; else type 5 for Rush; type 2 for Power Knockback when its "prop" passed for the attack
## ([param pushed]), and for process-type-1 skills without both 19 and 27 when [param random] rolls under
## [param weapon]'s chance; type 1 otherwise, with no roll. For an immune mob a process-1 skill still draws its roll
## (using up a random number) and gives type 1.
static func get_skill_knockback(
	skill: SkillData,
	weapon: AvatarPartData,
	mob: MobData,
	pushed: bool,
	random: CRand32,
) -> int:
	var immune: bool = is_push_immune(mob)
	if skill.is_rush():
		return 1 if immune else 5
	if pushed:
		return 1 if immune else 2
	var processes: Array[int] = skill.get_process_types()
	if NO_ROLL_PROCESSES.all(
		func(process: int) -> bool:
			return process in processes,
	):
		return 1
	if KNOCKBACK_ROLL_PROCESS in processes:
		var chance: int = clampi(int(weapon.info.get("knockback", 0)) if weapon != null else 0, 0, 100)
		var rolled: bool = random.next() % 100 < chance
		return 2 if rolled and not immune else 1
	return 1


## A swing of [param action]: its name, frame scale (at [param speed], else the weapon's) and when its hit
## lands.
static func _begin(
	weapon: AvatarPartData,
	avatar: Avatar,
	action: int,
	job: int,
	skill: SkillData,
	skill_level: int,
	speed: int = -1,
) -> Swing:
	var swing := Swing.new()
	swing.action = action
	swing.action_name = WeaponAttack.get_action_name(action)
	swing.delay_scale = (
		WeaponAttack.get_speed_scale(speed)
		if speed >= 0
		else WeaponAttack.get_delay_scale(weapon, job, speed_bonus)
	)
	swing.hit_ms = WeaponAttack.get_hit_ms(
		avatar.parts[0] if not avatar.parts.is_empty() else null,
		swing.action_name,
		avatar.get_action_duration(swing.action_name, swing.delay_scale),
	)
	swing.skill = skill
	swing.skill_level = skill_level
	return swing


## [param mob] as a target of [param action]: the skill's hit animations (Classic World: one "hit/N" picked at
## random per target), else the weapon's hit effect.
static func _target(mob: Mob, weapon: AvatarPartData, action: int, skill: SkillData, skill_level: int) -> Target:
	var target := Target.new()
	target.mob = mob
	var hits: Array = skill.get_hits(skill_level) if skill != null else []
	if not hits.is_empty():
		target.hit_animations = [hits[randi() % hits.size()]]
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


## [param area] with its front edge (the side [param facing_left] faces) moved out to at least [param reach]
## from [param at]; the back, top and bottom stay (0x1429FE520: left = min(left, −range), mirrored).
static func _stretch_front(area: Rect2i, at: Vector2i, facing_left: bool, reach: int) -> Rect2i:
	if facing_left:
		var left: int = mini(area.position.x, at.x - reach)
		return Rect2i(left, area.position.y, area.end.x - left, area.size.y)
	var right: int = maxi(area.end.x, at.x + reach)
	return Rect2i(area.position.x, area.position.y, right - area.position.x, area.size.y)


## The first [param count] of [param mobs] (spawn order) that can be hit in [param area]
## (CMobPool::FindHitMobInRect 0x141D8C050).
static func _find_in_area(mobs: Array[Mob], area: Rect2i, count: int) -> Array[Mob]:
	var found: Array[Mob] = []
	for mob: Mob in mobs:
		if found.size() >= count:
			break
		if mob.can_be_hit() and mob.is_hit_by(area):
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
