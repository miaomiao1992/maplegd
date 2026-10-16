## A mob's attacks on the v83 client: choosing one that reaches the target (CMob 0x66A517), queueing it when
## it starts (0x66D9C0) and landing it when its time comes (0x666362). Only the local character is a target.
class_name MobAttacks
extends RefCounted

## First attack action ("attack1"); attack n is action ATTACK_ACTION + n - 1.
const ATTACK_ACTION: int = 12
## Projectile range tests sweep in steps this long, widening by a quarter of the distance travelled.
const SWEEP_STEP: int = 20
const SWEEP_SPREAD: int = 4
## Projectiles aim at the target's body, this far inside its near edge (and its top/bottom).
const AIM_INSET: int = 10
## Projectile paths climb or fall at most this steeply.
const MAX_SLOPE: float = 0.6
## Projectiles fly [member MobAttackData.reach] px in reach × this / bullet speed ms.
const BULLET_TIME_SCALE: float = 600.0
## Targeted attacks reach this much further than their range.
const TARGETED_MARGIN: int = 10


## An attack waiting to land.
class Pending:
	var time_ms: int = 0
	var attack: MobAttackData
	var area: Rect2i
	var facing_left: bool = false


## A projectile on its way. It appears at the first update after [member start_ms] and flies in a straight
## line for end - start ms from then (its layer's move, 0x666362), vanishing at [member end_ms].
class Bullet:
	var start_ms: int = 0
	var end_ms: int = 0
	var start := Vector2i.ZERO
	var end := Vector2i.ZERO
	var attack: MobAttackData
	var facing_left: bool = false
	## Update time it appeared at, or -1 before then.
	var shown_ms: int = -1

	## Where the projectile is drawn at [param time_ms]; kept in doubles like the client.
	func position_at(time_ms: int) -> Array[float]:
		var flight: float = maxf(float(end_ms - start_ms), 1.0)
		var t: float = clampf(float(time_ms - (shown_ms if shown_ms >= 0 else start_ms)) / flight, 0.0, 1.0)
		return [start.x + (end.x - start.x) * t, start.y + (end.y - start.y) * t]


## A landed attack: which one and the direction it pushes the target (-1 left, 1 right).
class Hit:
	var attack: MobAttackData
	var direction: int = 1


var pending: Array[Pending] = []
var bullets: Array[Bullet] = []


## Picks an attack that reaches [param target_body] (the target's body box) from [param mob_position]
## (0x66A517 with the chase target). Returns {"attack", "facing_left", "option"} or an empty dictionary.
## [param random] rolls between several candidates.
static func choose(attacks: Array[MobAttackData], mob_position: Vector2i, facing_left: bool, can_turn: bool,
		mp: int, target_body: Rect2i, random: CRand32) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for attack: MobAttackData in attacks:
		if attack.inactive or attack.mp_cost > mp or attack.special_attack:
			continue
		var reached: Variant = null
		match attack.type:
			MobAttackData.Type.RANGE, MobAttackData.Type.TARGETED:
				reached = _range_facing(attack.range, mob_position, facing_left, can_turn, target_body)
			MobAttackData.Type.PROJECTILE:
				reached = _projectile_facing(attack, mob_position, facing_left, can_turn, target_body)
		if reached == null:
			continue
		var option: Vector2i = Vector2i.ZERO
		if attack.type == MobAttackData.Type.PROJECTILE:
			option = _aim(attack, mob_position, facing_left, reached, target_body)
		candidates.append({"attack": attack, "facing_left": reached or not can_turn, "option": option})
	if candidates.is_empty():
		return {}
	return candidates[random.next() % candidates.size()]


## Queues [param attack] to land, started at [param now_ms] by a mob at [param mob_position] (0x66D9C0);
## [param option] is the aimed point for projectiles.
func begin(attack: MobAttackData, now_ms: int, mob_position: Vector2i, facing_left: bool,
		option: Vector2i) -> void:
	match attack.type:
		MobAttackData.Type.RANGE:
			var entry := Pending.new()
			entry.time_ms = now_ms + attack.attack_after
			entry.attack = attack
			entry.area = _place(attack.range, mob_position, facing_left)
			entry.facing_left = facing_left
			pending.append(entry)
		MobAttackData.Type.PROJECTILE:
			if attack.ball != null:
				bullets.append(_launch(attack, now_ms, mob_position, facing_left, option))


## Lands what is due at [param now_ms] (0x666362) against the character's swept body [param body]
## ([param on_foothold] while it stands on one); projectiles are where they were last drawn, at
## [param drawn_ms]. Returns the hits.
func process(now_ms: int, body: Rect2i, on_foothold: bool, drawn_ms: int = -1) -> Array[Hit]:
	var hits: Array[Hit] = []
	for bullet: Bullet in bullets.duplicate():
		if now_ms - bullet.end_ms >= 0:
			bullets.erase(bullet)
			continue
		if now_ms - bullet.start_ms < 0:
			continue
		if bullet.shown_ms < 0:
			bullet.shown_ms = now_ms
		var point: Array[float] = bullet.position_at(drawn_ms if drawn_ms >= 0 else now_ms)
		if body.has_point(Vector2i(int(point[0]), int(point[1]))):
			hits.append(_hit(bullet.attack, bullet.facing_left))
	for entry: Pending in pending.duplicate():
		if now_ms - entry.time_ms < 0:
			continue
		pending.erase(entry)
		if body.intersects(entry.area) and (not entry.attack.jump_attack or on_foothold):
			hits.append(_hit(entry.attack, entry.facing_left))
	return hits


static func _hit(attack: MobAttackData, facing_left: bool) -> Hit:
	var hit := Hit.new()
	hit.attack = attack
	hit.direction = -1 if facing_left else 1
	return hit


## [param area] (drawn facing left) placed at [param at], mirrored when facing right.
static func _place(area: Rect2i, at: Vector2i, facing_left: bool) -> Rect2i:
	if not facing_left:
		area = Rect2i(-area.end.x, area.position.y, area.size.x, area.size.y)
	return Rect2i(area.position + at, area.size)


## Which way a range attack reaches [param target]: the current facing first, then the other one when the
## mob can turn. Returns true (left) / false (right), or null.
static func _range_facing(area: Rect2i, at: Vector2i, facing_left: bool, can_turn: bool,
		target: Rect2i) -> Variant:
	if facing_left:
		if _place(area, at, true).intersects(target):
			return true
		if not can_turn:
			return null
		return false if _place(area, at, false).intersects(target) else null
	if _place(area, at, false).intersects(target):
		return false
	return true if _place(area, at, true).intersects(target) else null


static func _projectile_facing(attack: MobAttackData, at: Vector2i, facing_left: bool, can_turn: bool,
		target: Rect2i) -> Variant:
	var left_x: int = attack.start_point.x + at.x
	var right_x: int = at.x - attack.start_point.x
	var y: int = attack.start_point.y + at.y
	if facing_left:
		if _sweep(left_x, left_x - attack.reach, y, target):
			return true
		if not can_turn:
			return null
		return false if _sweep(right_x, right_x + attack.reach, y, target) else null
	if _sweep(right_x, right_x + attack.reach, y, target):
		return false
	return true if _sweep(left_x, left_x - attack.reach, y, target) else null


## Tests a widening sweep from [param from_x] to [param to_x] at height [param y] (0x66AFB7).
static func _sweep(from_x: int, to_x: int, y: int, target: Rect2i) -> bool:
	var x: int = from_x
	var backwards: bool = from_x > to_x
	while (x > to_x) if backwards else (x < to_x):
		var distance: int
		var left: int
		var right: int
		if backwards:
			distance = from_x - x
			right = x
			x -= SWEEP_STEP
			left = maxi(to_x, x)
		else:
			distance = x - from_x
			left = x
			x += SWEEP_STEP
			right = mini(x, to_x)
		@warning_ignore("integer_division")
		var spread: int = distance / SWEEP_SPREAD
		if Rect2i(left, y - spread, right - left, spread * 2 + 1).intersects(target):
			return true
	return false


## The point a projectile aims at in [param target]: its near edge (inset) horizontally, and its centre or
## the nearest inset edge vertically (0x66A517).
static func _aim(attack: MobAttackData, at: Vector2i, facing_left: bool, turned_left: bool,
		target: Rect2i) -> Vector2i:
	@warning_ignore("integer_division")
	var center_x: int = (target.end.x + target.position.x) / 2
	var x: int
	if facing_left:
		x = target.end.x - AIM_INSET if center_x < target.end.x - AIM_INSET else center_x
	else:
		x = target.position.x + AIM_INSET if target.position.x + AIM_INSET < center_x else center_x
	var start_y: int = attack.start_point.y + at.y
	var y: int
	if start_y < target.position.y + AIM_INSET:
		y = target.position.y + AIM_INSET
	elif start_y > target.end.y - AIM_INSET:
		y = target.end.y - AIM_INSET
	else:
		@warning_ignore("integer_division")
		y = (target.end.y + target.position.y) / 2
	return Vector2i(x, y)


## A projectile from the mob's start point towards [param aim], cut to the attack's reach (0x66D9C0).
static func _launch(attack: MobAttackData, now_ms: int, at: Vector2i, facing_left: bool, aim: Vector2i) -> Bullet:
	var start := Vector2i(at.x + (attack.start_point.x if facing_left else -attack.start_point.x),
			attack.start_point.y + at.y)
	var target_x: int = aim.x
	var target_y: int = aim.y
	var run: int = start.x - target_x if facing_left else target_x - start.x
	var rise: int = target_y - start.y
	if run <= 0:
		target_x = start.x - 1 if facing_left else start.x + 1
		target_y = start.y
		rise = 0
		run = 1
	@warning_ignore("integer_division")
	if absf(float(rise / run)) > MAX_SLOPE:
		target_y = int(start.y + (run if rise > 0 else -run) * MAX_SLOPE)
		rise = target_y - start.y
	var length: float = sqrt(float(run * run + rise * rise))
	var scale: float = float(attack.reach) / length
	var bullet := Bullet.new()
	bullet.start = start
	bullet.end = Vector2i(int((target_x - start.x) * scale + start.x), int((target_y - start.y) * scale + start.y))
	var flight_ms: int = int(attack.reach * BULLET_TIME_SCALE / attack.bullet_speed)
	bullet.start_ms = now_ms + attack.attack_after
	bullet.end_ms = bullet.start_ms + flight_ms
	bullet.attack = attack
	bullet.facing_left = facing_left
	return bullet
