## MobAttacks (a mob's attacks on the local character): choosing one that reaches (range,
## projectile, targeted, area; turning, MP, cooltimes, the area cooldown), queueing it and landing
## it; projectiles' flight and the CW vs v83 slope cap.
extends "res://test/fixtures/cw_test.gd"

const AT := Vector2i.ZERO


func after_each() -> void:
	ClientRules.client = ClientRules.Client.CLASSIC_WORLD


func _random(seed_value: int) -> CRand32:
	return CRand32.new(seed_value * 7919, seed_value * 104729 + 1, seed_value * 1299709 + 2)


func _range_attack(index: int = 0) -> MobAttackData:
	var attack := MobAttackData.new()
	attack.index = index
	attack.type = MobAttackData.Type.RANGE
	attack.area = Rect2i(-100, -50, 100, 50)
	attack.attack_after = 300
	return attack


func _projectile() -> MobAttackData:
	var attack := MobAttackData.new()
	attack.index = 1
	attack.type = MobAttackData.Type.PROJECTILE
	attack.start_point = Vector2i(-20, -30)
	attack.reach = 300
	attack.bullet_speed = 100
	attack.attack_after = 200
	attack.ball = SpriteAnimationData.new()
	return attack


func _targeted() -> MobAttackData:
	var attack := MobAttackData.new()
	attack.index = 2
	attack.type = MobAttackData.Type.TARGETED
	attack.start_point = Vector2i(-20, -30)
	attack.reach = 100
	attack.attack_after = 500
	return attack


func _area_attack() -> MobAttackData:
	var attack := MobAttackData.new()
	attack.index = 3
	attack.type = MobAttackData.Type.AREA
	attack.area = Rect2i(-25, -60, 50, 60)
	attack.area_start = 0
	attack.area_count = 4
	attack.area_attack_count = 2
	attack.attack_after = 400
	return attack


func _choose(
	attacks: Array[MobAttackData],
	facing_left: bool,
	can_turn: bool,
	target: Rect2i,
	seed_value: int = 1,
	now_ms: int = 10000,
	cooltimes: Dictionary = { },
) -> Dictionary:
	var chosen: MobAttacks.Choice = MobAttacks.pick(
		attacks,
		AT,
		facing_left,
		can_turn,
		100,
		target,
		_random(seed_value),
		now_ms,
		-MobAttacks.AREA_COOLDOWN_MS,
		null,
		cooltimes,
	)
	return chosen.to_dictionary() if chosen != null else { }


func test_range_attack_in_front() -> void:
	var attack: MobAttackData = _range_attack()
	var chosen: Dictionary = _choose([attack], true, false, Rect2i(-60, -40, 20, 40))
	assert_eq(chosen, { "attack": attack, "facing_left": true, "option": null })


## Behind the mob: chosen facing the other way only when it can turn.
func test_range_attack_turns_when_allowed() -> void:
	var attack: MobAttackData = _range_attack()
	var behind := Rect2i(40, -40, 20, 40)
	assert_eq(_choose([attack], true, true, behind)["facing_left"], false)
	assert_eq(_choose([attack], true, false, behind), { })
	assert_eq(_choose([attack], false, true, Rect2i(-60, -40, 20, 40))["facing_left"], true)
	assert_eq(_choose([attack], true, true, Rect2i(500, -40, 20, 40)), { })


## CW: only noFlip templates can't turn, and they always face left, so their
## attacks are always chosen facing left, whatever facing they're given
## (intended behavior, code review B14).
func test_no_flip_mob_always_attacks_facing_left() -> void:
	var attack: MobAttackData = _range_attack()
	var right_side := Rect2i(40, -40, 20, 40)
	assert_eq(_choose([attack], false, false, right_side)["facing_left"], true)


func test_skipped_attacks() -> void:
	var target := Rect2i(-60, -40, 20, 40)
	var costly: MobAttackData = _range_attack()
	costly.mp_cost = 101
	var inactive: MobAttackData = _range_attack()
	inactive.inactive = true
	var special: MobAttackData = _range_attack()
	special.special_attack = true
	assert_eq(_choose([costly, inactive, special], true, true, target), { })
	costly.mp_cost = 100
	assert_eq(_choose([costly], true, true, target)["attack"], costly)


## CW: an attack waits until its cooltime's end (by action 12 + index) has passed.
func test_cooltime_blocks_until_passed() -> void:
	var attack: MobAttackData = _range_attack(1)
	var target := Rect2i(-60, -40, 20, 40)
	assert_eq(_choose([attack], true, true, target, 1, 1000, { 13: 1500 }), { })
	assert_eq(_choose([attack], true, true, target, 1, 1500, { 13: 1500 }), { })
	assert_false(_choose([attack], true, true, target, 1, 1501, { 13: 1500 }).is_empty())
	assert_false(_choose([attack], true, true, target, 1, 1000, { 12: 5000 }).is_empty())


## Projectiles aim at the target's near edge (inset 10) and its center or nearest inset edge
## vertically.
func test_projectile_aim_option() -> void:
	var attack: MobAttackData = _projectile()
	var chosen: Dictionary = _choose([attack], true, false, Rect2i(-150, -60, 40, 60))
	assert_eq(chosen["option"], Vector2i(-120, -30))
	assert_eq(_choose([attack], true, false, Rect2i(-400, -60, 40, 60)), { }, "beyond its reach")
	var high: Dictionary = _choose([attack], true, false, Rect2i(-150, -40, 40, 30))
	assert_eq(high["option"], Vector2i(-120, -25))


func test_targeted_option_is_target() -> void:
	var target := Rect2i(-90, -40, 20, 40)
	var chosen: Dictionary = _choose([_targeted()], true, false, target)
	assert_eq(chosen["option"], target)


## Area attacks: bits for the struck columns (area_attack_count of area_count); none within the
## cooldown.
func test_area_attack_columns() -> void:
	var attack: MobAttackData = _area_attack()
	var target := Rect2i(60, -50, 20, 50)
	var picks: Array = []
	for seed_value: int in 8:
		var chosen: Dictionary = _choose([attack], true, false, target, seed_value)
		var columns: int = int(chosen["option"])
		var count: int = 0
		for bit: int in 4:
			count += (columns >> bit) & 1
		assert_eq(count, 2)
		picks.append(columns)
	assert_snapshot("life/mob_area_columns", picks)
	var cooling: MobAttacks.Choice = MobAttacks.pick(
		[attack] as Array[MobAttackData],
		AT,
		true,
		false,
		100,
		target,
		_random(1),
		10000,
		9000,
	)
	assert_null(cooling, "the area cooldown still runs")
	assert_eq(_choose([attack], true, false, Rect2i(-300, -50, 20, 50)), { })


func test_is_area() -> void:
	assert_true(MobAttacks.is_area(_area_attack()))
	assert_false(MobAttacks.is_area(_range_attack()))


## Several attacks in reach: one picked by the generator.
func test_random_pick_among_candidates() -> void:
	var attacks: Array[MobAttackData] = [_range_attack(0), _range_attack(1), _targeted()]
	var picks: Array[int] = []
	for seed_value: int in 20:
		picks.append(
			(
				_choose(attacks, true, false, Rect2i(-60, -40, 20, 40), seed_value)["attack"]
				as MobAttackData
			).index
		)
	assert_true(picks.has(0) and picks.has(1) and picks.has(2))
	assert_snapshot("life/mob_attack_picks", picks)


func test_range_attack_lands_after_delay() -> void:
	var attacks := MobAttacks.new()
	var attack: MobAttackData = _range_attack()
	attacks.begin(attack, 1000, AT, true, null)
	assert_eq(attacks.pending.size(), 1)
	var body := Rect2i(-60, -40, 20, 40)
	assert_eq(attacks.process(1299, body, true).size(), 0)
	var hits: Array[MobAttacks.Hit] = attacks.process(1300, body, true)
	assert_eq(hits.size(), 1)
	assert_eq(hits[0].attack, attack)
	assert_eq(hits[0].direction, -1)
	assert_eq(attacks.pending.size(), 0)


func test_range_attack_misses_moved_body() -> void:
	var attacks := MobAttacks.new()
	attacks.begin(_range_attack(), 0, AT, false, null)
	assert_eq(attacks.process(300, Rect2i(-60, -40, 20, 40), true).size(), 0)
	attacks.begin(_range_attack(), 0, AT, false, null)
	var hits: Array[MobAttacks.Hit] = attacks.process(300, Rect2i(40, -40, 20, 40), true)
	assert_eq(hits[0].direction, 1)


## A jump attack only hits a target standing on a foothold.
func test_jump_attack_needs_foothold() -> void:
	var attacks := MobAttacks.new()
	var attack: MobAttackData = _range_attack()
	attack.jump_attack = true
	var body := Rect2i(-60, -40, 20, 40)
	attacks.begin(attack, 0, AT, true, null)
	assert_eq(attacks.process(300, body, false).size(), 0)
	attacks.begin(attack, 0, AT, true, null)
	assert_eq(attacks.process(300, body, true).size(), 1)


## A targeted attack queued in reach lands whatever the body does; out of reach it isn't queued.
func test_targeted_attack_cannot_be_dodged() -> void:
	var attacks := MobAttacks.new()
	attacks.begin(_targeted(), 0, AT, true, Rect2i(-90, -40, 20, 40))
	assert_eq(attacks.process(500, Rect2i(9000, 9000, 1, 1), true).size(), 1)
	attacks.begin(_targeted(), 0, AT, true, Rect2i(-400, -40, 20, 40))
	assert_eq(attacks.pending.size(), 0)


func test_projectile_flight() -> void:
	var attacks := MobAttacks.new()
	attacks.begin(_projectile(), 1000, AT, true, Vector2i(-120, -30))
	assert_eq(attacks.bullets.size(), 1)
	var bullet: MobAttacks.Bullet = attacks.bullets[0]
	assert_eq([bullet.start_ms, bullet.end_ms], [1200, 3000])
	assert_eq([bullet.start, bullet.end], [Vector2i(-20, -30), Vector2i(-320, -30)])
	assert_eq(attacks.process(1199, Rect2i(-30, -40, 20, 20), true).size(), 0)
	assert_eq(bullet.shown_ms, -1)
	# Shown at 1200: at its start point, inside the body.
	assert_eq(attacks.process(1200, Rect2i(-30, -40, 20, 20), true).size(), 1)
	assert_eq(bullet.shown_ms, 1200)
	assert_eq(bullet.position_at(2100), [-170.0, -30.0] as Array[float])
	assert_eq(attacks.process(2100, Rect2i(-30, -40, 20, 20), true).size(), 0)
	attacks.process(3000, Rect2i(), true)
	assert_eq(attacks.bullets.size(), 0)


func test_projectile_without_ball_not_launched() -> void:
	var attacks := MobAttacks.new()
	var attack: MobAttackData = _projectile()
	attack.ball = null
	attacks.begin(attack, 0, AT, true, Vector2i(-120, -30))
	assert_eq(attacks.bullets.size(), 0)


## CW caps any slope steeper than 0.6 in floating point; v83 divides integers and only caps slopes ≥
## 1.
func test_projectile_slope_cap_by_client() -> void:
	var rows: Dictionary = { }
	for client: ClientRules.Client in [ClientRules.Client.CLASSIC_WORLD, ClientRules.Client.V83]:
		ClientRules.client = client
		var ends: Array = []
		for aim: Vector2i in [
			Vector2i(-120, 30),
			Vector2i(-120, 50),
			Vector2i(-120, 200),
			Vector2i(50, -30),
		]:
			var attacks := MobAttacks.new()
			attacks.begin(_projectile(), 0, AT, true, aim)
			ends.append(attacks.bullets[0].end)
		rows[client] = ends
	assert_snapshot("life/projectile_slope_ends", rows)
	# 0.8 slope (rise 80 over 100): CW caps it, v83 keeps it.
	assert_ne(rows[ClientRules.Client.CLASSIC_WORLD][1], rows[ClientRules.Client.V83][1])


func test_area_attack_begin_and_land() -> void:
	var attacks := MobAttacks.new()
	var attack: MobAttackData = _area_attack()
	var started: MobAttacks.Started = attacks.begin(attack, 500, AT, true, 0b0101)
	assert_eq(started.warnings, [Vector2i(25, 0), Vector2i(125, 0)] as Array[Vector2i])
	assert_eq(attacks.pending.size(), 2)
	assert_eq(attacks.last_area_ms, 500)
	var hits: Array[MobAttacks.Hit] = attacks.process(900, Rect2i(110, -30, 10, 30), true)
	assert_eq(hits.size(), 1)
	assert_eq(attacks.pending.size(), 0)


## At most area_attack_count columns are queued even when more bits are set.
func test_area_attack_count_limits_columns() -> void:
	var attacks := MobAttacks.new()
	var started: MobAttacks.Started = attacks.begin(_area_attack(), 0, AT, true, 0b1111)
	assert_eq(started.warnings.size(), 2)
