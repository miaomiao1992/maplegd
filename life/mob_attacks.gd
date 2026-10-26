## A mob's attacks on the v83 client: choosing one that reaches the target (CMob 0x66A517), queueing it when
## it starts (0x66D9C0) and landing it when its time comes (0x666362). Only the local character is a target.
class_name MobAttacks
extends RefCounted

## First attack action ("attack1"); attack n is action ATTACK_ACTION + n - 1.
const ATTACK_ACTION: int = 12
## Projectile range tests sweep in steps this long, widening by a quarter of the distance traveled.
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
## Area attacks wait this long after the last one before another can be chosen.
const AREA_COOLDOWN_MS: int = 2500
## Ground area attacks strike a column only where a foothold crosses it this close to the mob's height.
const AREA_GROUND_REACH: int = 100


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


## A started attack: where to warn of the area attack columns that will land (field coordinates of their
## bottom centers).
class Started:
	var warnings: Array[Vector2i] = []


## A chosen attack ([method pick]): which one, the way the mob faces for it, and its option: the aimed point for
## projectiles, the target's body for targeted attacks and the struck columns (bit n for column
## [member MobAttackData.area_start] + n) for area attacks; null for range attacks.
class Choice:
	var attack: MobAttackData
	var facing_left: bool = false
	var option: Variant = null


	func _init(chosen: MobAttackData, chosen_facing_left: bool, chosen_option: Variant) -> void:
		attack = chosen
		facing_left = chosen_facing_left
		option = chosen_option


	## The choice as [method MobAttacks.choose] returns it.
	func to_dictionary() -> Dictionary:
		return { "attack": attack, "facing_left": facing_left, "option": option }


## A landed attack: which one and the direction it pushes the target (-1 left, 1 right).
class Hit:
	var attack: MobAttackData
	var direction: int = 1


var pending: Array[Pending] = []
var bullets: Array[Bullet] = []
## When the last area attack was started (CMob +368).
var last_area_ms: int = -AREA_COOLDOWN_MS


## Picks an attack that reaches [param target_body] (the target's body box) from [param mob_position]
## (0x66A517 with the chase target) at [param now_ms], or null. [param random] picks the columns of area attacks and
## rolls between several candidates. [param area_started_ms] is when the mob last started an area attack, and
## [param space] holds the footholds that ground area attacks need. [param cooltimes] maps attack actions to when
## they may start again (Classic World).
static func pick(
	attacks: Array[MobAttackData],
	mob_position: Vector2i,
	facing_left: bool,
	can_turn: bool,
	mp: int,
	target_body: Rect2i,
	random: CRand32,
	now_ms: int = 0,
	area_started_ms: int = -AREA_COOLDOWN_MS,
	space: PhysicalSpace = null,
	cooltimes: Dictionary = { },
) -> Choice:
	var candidates: Array[Choice] = []
	for attack: MobAttackData in attacks:
		if attack.inactive or attack.mp_cost > mp or attack.special_attack:
			continue
		# Classic World: an attack waits out its cooltime (when it may next start, by action; 0x141CD6E50).
		var ready_ms: int = cooltimes.get(ATTACK_ACTION + attack.index, 0)
		if ready_ms != 0 and not now_ms - ready_ms > 0:
			continue
		if is_area(attack):
			if now_ms - area_started_ms < AREA_COOLDOWN_MS:
				continue
			var columns: int = _area_columns(attack, mob_position, facing_left, target_body, random, space)
			if columns != 0:
				candidates.append(Choice.new(attack, facing_left, columns))
			continue
		var reached: Variant = null
		match attack.type:
			MobAttackData.Type.RANGE:
				reached = _range_facing(attack.area, mob_position, facing_left, can_turn, target_body)
			MobAttackData.Type.TARGETED, MobAttackData.Type.PROJECTILE:
				reached = _projectile_facing(attack, mob_position, facing_left, can_turn, target_body)
		if reached == null:
			continue
		var option: Variant = null
		if attack.type == MobAttackData.Type.PROJECTILE:
			option = _aim(attack, mob_position, facing_left, target_body)
		elif attack.type == MobAttackData.Type.TARGETED:
			option = target_body
		candidates.append(Choice.new(attack, reached or not can_turn, option))
	if candidates.is_empty():
		return null
	return candidates[random.next() % candidates.size()]


## [method pick] as a dictionary: {"attack", "facing_left", "option"} (see [MobAttacks.Choice]), or an empty one.
static func choose(
	attacks: Array[MobAttackData],
	mob_position: Vector2i,
	facing_left: bool,
	can_turn: bool,
	mp: int,
	target_body: Rect2i,
	random: CRand32,
	now_ms: int = 0,
	area_started_ms: int = -AREA_COOLDOWN_MS,
	space: PhysicalSpace = null,
	cooltimes: Dictionary = { },
) -> Dictionary:
	var chosen: Choice = pick(
		attacks,
		mob_position,
		facing_left,
		can_turn,
		mp,
		target_body,
		random,
		now_ms,
		area_started_ms,
		space,
		cooltimes,
	)
	return chosen.to_dictionary() if chosen != null else { }


## Returns true for the attacks that strike columns ([enum MobAttackData.Type] AREA_GROUND and AREA).
static func is_area(attack: MobAttackData) -> bool:
	return attack.type == MobAttackData.Type.AREA_GROUND or attack.type == MobAttackData.Type.AREA


## Queues [param attack] to land, started at [param now_ms] by a mob at [param mob_position] (0x66D9C0), with
## the [param option] [method choose] gave. [param space] holds the footholds ground area attacks land on.
func begin(
	attack: MobAttackData,
	now_ms: int,
	mob_position: Vector2i,
	facing_left: bool,
	option: Variant,
	space: PhysicalSpace = null,
) -> Started:
	var started := Started.new()
	match attack.type:
		MobAttackData.Type.RANGE:
			_queue(attack, now_ms, _place(attack.area, mob_position, facing_left), facing_left)
		MobAttackData.Type.TARGETED:
			if _reaches_target(attack, mob_position, facing_left, option):
				_queue(attack, now_ms, Rect2i(), facing_left)
		MobAttackData.Type.PROJECTILE:
			if attack.ball != null:
				bullets.append(_launch(attack, now_ms, mob_position, facing_left, option))
		MobAttackData.Type.AREA_GROUND, MobAttackData.Type.AREA:
			var queued: int = 0
			for column: int in attack.area_count:
				if queued >= attack.area_attack_count:
					break
				if int(option) & (1 << column) == 0:
					continue
				var x: int = _column_x(attack, mob_position, facing_left, attack.area_start + column)
				var ground: Variant = _column_ground(attack, x, mob_position.y, space)
				if ground == null:
					continue
				var area: Rect2i = _place(attack.area, Vector2i(x, ground), facing_left)
				_queue(attack, now_ms, area, facing_left)
				queued += 1
				last_area_ms = now_ms
				@warning_ignore("integer_division")
				started.warnings.append(Vector2i(area.position.x + attack.area.size.x / 2, area.end.y))
	return started


func _queue(attack: MobAttackData, now_ms: int, area: Rect2i, facing_left: bool) -> void:
	var entry := Pending.new()
	entry.time_ms = now_ms + attack.attack_after
	entry.attack = attack
	entry.area = area
	entry.facing_left = facing_left
	pending.append(entry)


## Lands what is due at [param now_ms] (0x666362) against the character's swept body [param body]
## ([param on_foothold] while it stands on one); projectiles are where they were last drawn, at
## [param drawn_ms]. Returns the hits.
func process(now_ms: int, body: Rect2i, on_foothold: bool, drawn_ms: int = -1) -> Array[Hit]:
	var hits: Array[Hit] = []
	if bullets.is_empty() and pending.is_empty():
		return hits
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
		match entry.attack.type:
			MobAttackData.Type.TARGETED:
				# Nothing dodges it once it is queued.
				hits.append(_hit(entry.attack, entry.facing_left))
			MobAttackData.Type.RANGE:
				if body.intersects(entry.area) and (not entry.attack.jump_attack or on_foothold):
					hits.append(_hit(entry.attack, entry.facing_left))
			_:
				if body.intersects(entry.area):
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


## The columns an area attack strikes this time, as bits (0 when it can't reach [param target]).
## All of its columns together must touch the target. They span from column [member MobAttackData.area_start]
## onwards, rightwards while the mob faces left. Facing right the span is mirrored with its sides swapped,
## which IntersectRect never accepts, so area attacks only start while facing left. The struck columns are
## drawn at random without repeats (0x66AEBF), and ground attacks drop the ones with no foothold nearby.
static func _area_columns(
	attack: MobAttackData,
	at: Vector2i,
	facing_left: bool,
	target: Rect2i,
	random: CRand32,
	space: PhysicalSpace,
) -> int:
	var width: int = attack.area.size.x
	var side: int = 1 if facing_left else -1
	var left: int = at.x + attack.area_start * width * side
	var right: int = at.x + width * (attack.area_count + attack.area_start) * side
	var top: int = at.y + attack.area.position.y
	var bottom: int = at.y + attack.area.end.y
	if (
		maxi(left, target.position.x) >= mini(right, target.end.x)
		or maxi(top, target.position.y) >= mini(bottom, target.end.y)
	):
		return 0
	var columns: int = 0
	for column: int in _pick_columns(attack.area_start, attack.area_count, attack.area_attack_count, random):
		if _column_ground(attack, _column_x(attack, at, facing_left, column), at.y, space) != null:
			columns |= 1 << (column - attack.area_start)
	return columns


## Draws [param picks] columns from [param first] .. [param first] + [param count] - 1 without repeats,
## starting over once all were drawn (0x66AEBF).
static func _pick_columns(first: int, count: int, picks: int, random: CRand32) -> Array[int]:
	var picked: Array[int] = []
	var pool: Array[int] = []
	var left: int = picks
	while left > 0 and count > 0:
		var round_picks: int = mini(count, left)
		for column: int in count:
			pool.append(first + column)
		for _pick: int in round_picks:
			var index: int = random.next() % pool.size()
			picked.append(pool[index])
			pool.remove_at(index)
		left -= round_picks
	return picked


## The x of column [param column]'s center for a mob at [param at].
static func _column_x(attack: MobAttackData, at: Vector2i, facing_left: bool, column: int) -> int:
	var width: int = attack.area.size.x
	@warning_ignore("integer_division")
	return at.x + (width / 2 + width * column) * (1 if facing_left else -1)


## The height a column at [param x] strikes at. Ground attacks use the first rightwards foothold crossing x
## within [constant AREA_GROUND_REACH] of [param mob_y] (0xA456F9), or null when there is none. The others use
## the mob's height.
static func _column_ground(attack: MobAttackData, x: int, mob_y: int, space: PhysicalSpace) -> Variant:
	if attack.type != MobAttackData.Type.AREA_GROUND:
		return mob_y
	if space == null:
		return null
	var low: int = mob_y - AREA_GROUND_REACH
	var high: int = mob_y + AREA_GROUND_REACH
	for foothold: Foothold in space.find_footholds(x - 1, low - 1, x + 1, high + 1):
		if foothold.x1 < foothold.x2 and foothold.x1 <= x and foothold.x2 >= x:
			@warning_ignore("integer_division")
			var y: int = foothold.y1 + (x - foothold.x1) * (foothold.y2 - foothold.y1) / (foothold.x2 - foothold.x1)
			if y >= low and y <= high:
				return y
	return null


## Whether a targeted attack started now reaches [param target]. It does when the target's near edge (inset),
## at the start point's height kept inside the target, lies within the attack's reach plus a margin
## (0x66D9C0).
static func _reaches_target(attack: MobAttackData, at: Vector2i, facing_left: bool, target: Rect2i) -> bool:
	var start := Vector2i(
		at.x + (attack.start_point.x if facing_left else -attack.start_point.x),
		attack.start_point.y + at.y,
	)
	@warning_ignore("integer_division")
	var center_x: int = (target.end.x + target.position.x) / 2
	var x: int
	if facing_left:
		x = target.end.x - AIM_INSET if center_x < target.end.x - AIM_INSET else center_x
	else:
		x = target.position.x + AIM_INSET if target.position.x + AIM_INSET < center_x else center_x
	var y: int = clampi(start.y, target.position.y, target.end.y)
	var distance: float = sqrt(float(y - start.y) * float(y - start.y) + float(x - start.x) * float(x - start.x))
	return float(absi(attack.reach) + TARGETED_MARGIN) >= distance


## Which way a range attack reaches [param target]: the current facing first, then the other one when the
## mob can turn. Returns true (left) / false (right), or null.
static func _range_facing(area: Rect2i, at: Vector2i, facing_left: bool, can_turn: bool, target: Rect2i) -> Variant:
	if facing_left:
		if _place(area, at, true).intersects(target):
			return true
		if not can_turn:
			return null
		if _place(area, at, false).intersects(target):
			return false
		return null
	if _place(area, at, false).intersects(target):
		return false
	if _place(area, at, true).intersects(target):
		return true
	return null


static func _projectile_facing(
	attack: MobAttackData,
	at: Vector2i,
	facing_left: bool,
	can_turn: bool,
	target: Rect2i,
) -> Variant:
	var left_x: int = attack.start_point.x + at.x
	var right_x: int = at.x - attack.start_point.x
	var y: int = attack.start_point.y + at.y
	if facing_left:
		if _sweep(left_x, left_x - attack.reach, y, target):
			return true
		if not can_turn:
			return null
		if _sweep(right_x, right_x + attack.reach, y, target):
			return false
		return null
	if _sweep(right_x, right_x + attack.reach, y, target):
		return false
	if _sweep(left_x, left_x - attack.reach, y, target):
		return true
	return null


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


## The point a projectile aims at in [param target]: its near edge (inset) horizontally, and its center or
## the nearest inset edge vertically (0x66A517).
static func _aim(attack: MobAttackData, at: Vector2i, facing_left: bool, target: Rect2i) -> Vector2i:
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


## A projectile from the mob's start point toward [param aim], cut to the attack's reach (0x66D9C0).
static func _launch(attack: MobAttackData, now_ms: int, at: Vector2i, facing_left: bool, aim: Vector2i) -> Bullet:
	var start := Vector2i(
		at.x + (attack.start_point.x if facing_left else -attack.start_point.x),
		attack.start_point.y + at.y,
	)
	var target_x: int = aim.x
	var target_y: int = aim.y
	var run: int = start.x - target_x if facing_left else target_x - start.x
	var rise: int = target_y - start.y
	if run <= 0:
		target_x = start.x - 1 if facing_left else start.x + 1
		target_y = start.y
		rise = 0
		run = 1
	var drop: float = rise
	if ClientRules.classic_world:
		# Classic World compares the slope in floating point, so it caps every slope steeper than the cap
		# (0x141D18C90).
		if absf(float(rise) / run) > MAX_SLOPE:
			drop = signf(rise) * MAX_SLOPE * run
	else:
		# v83 divides integers, so it only caps slopes of 1 and steeper (0x66DD59).
		@warning_ignore("integer_division")
		if absf(float(rise / run)) > MAX_SLOPE:
			drop = int(start.y + (run if rise > 0 else -run) * MAX_SLOPE) - start.y
	var length: float = sqrt(run * run + drop * drop)
	var scale: float = float(attack.reach) / length
	var bullet := Bullet.new()
	bullet.start = start
	bullet.end = Vector2i(int((target_x - start.x) * scale + start.x), int(drop * scale + start.y))
	var flight_ms: int = int(attack.reach * BULLET_TIME_SCALE / attack.bullet_speed)
	bullet.start_ms = now_ms + attack.attack_after
	bullet.end_ms = bullet.start_ms + flight_ms
	bullet.attack = attack
	bullet.facing_left = facing_left
	return bullet
