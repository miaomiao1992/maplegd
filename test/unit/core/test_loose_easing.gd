## LooseEasing (core/loose_easing.gd): IWzVector2D's "loose" trailing, 1 / gap' = 1 / gap +
## elapsed / (1000 * level) per axis, with a 28 px dead zone and half-away-from-zero rounding.
extends "res://test/fixtures/cw_test.gd"


func test_first_update_snaps_onto_the_target() -> void:
	var easing := LooseEasing.new(10)
	assert_eq(easing.update(Vector2i(300, -40), 1000), Vector2i(300, -40))


func test_gap_closes_by_the_loose_formula() -> void:
	var easing := LooseEasing.new(10)
	easing.update(Vector2i.ZERO, 0)
	# Gap 100 after 100 ms at level 10: 10000 * 100 / (100 * 100 + 10000) = 50 left.
	assert_eq(easing.update(Vector2i(100, 0), 100), Vector2i(50, 0))
	# Gap 50: 500000 / 15000 = 33.33 left -> 66.67, rounded to 67.
	assert_eq(easing.update(Vector2i(100, 0), 200), Vector2i(67, 0))
	# Gap 33.33: 25 left.
	assert_eq(easing.update(Vector2i(100, 0), 300), Vector2i(75, 0))
	# Gap 25 is inside the dead zone: no more movement.
	assert_eq(easing.update(Vector2i(100, 0), 1300), Vector2i(75, 0))


func test_dead_zone_holds_each_axis_alone() -> void:
	var easing := LooseEasing.new(10)
	easing.update(Vector2i.ZERO, 0)
	assert_eq(easing.update(Vector2i(28, 100), 100), Vector2i(0, 50), "28 px is still inside")
	assert_eq(LooseEasing.DEAD_ZONE, 28.0)


func test_moves_toward_lower_targets() -> void:
	var easing := LooseEasing.new(10)
	easing.update(Vector2i(100, 100), 0)
	assert_eq(easing.update(Vector2i(0, 0), 100), Vector2i(50, 50))


func test_higher_levels_trail_further() -> void:
	var slow := LooseEasing.new(20)
	slow.update(Vector2i.ZERO, 0)
	var fast := LooseEasing.new(5)
	fast.update(Vector2i.ZERO, 0)
	# Level 20: 20000 * 200 / (100 * 200 + 20000) = 100 left; level 5: 5000 * 200 / 25000 = 40 left.
	assert_eq(slow.update(Vector2i(200, 0), 100), Vector2i(100, 0))
	assert_eq(fast.update(Vector2i(200, 0), 100), Vector2i(160, 0))


func test_no_time_no_movement() -> void:
	var easing := LooseEasing.new(10)
	easing.update(Vector2i.ZERO, 500)
	assert_eq(easing.update(Vector2i(400, 0), 500), Vector2i.ZERO)


func test_rounds_half_away_from_zero() -> void:
	var easing := LooseEasing.new(10)
	easing.set_state(10.5, -10.5, 0)
	assert_eq(easing.update(Vector2i(10, -10), 0), Vector2i(11, -11))


func test_set_state_continues_without_snapping() -> void:
	var easing := LooseEasing.new(10)
	easing.set_state(0.0, 0.0, 0)
	assert_eq(easing.update(Vector2i(100, 0), 100), Vector2i(50, 0))


func test_reset_snaps_again() -> void:
	var easing := LooseEasing.new(10)
	easing.update(Vector2i.ZERO, 0)
	easing.update(Vector2i(100, 0), 100)
	easing.reset()
	assert_eq(easing.update(Vector2i(-500, 70), 200), Vector2i(-500, 70))


func test_trail_table_snapshot() -> void:
	var easing := LooseEasing.new(15)
	easing.update(Vector2i.ZERO, 0)
	var trail: Array[Vector2i] = []
	for step: int in range(1, 25):
		trail.append(easing.update(Vector2i(600, -300), step * 30))
	assert_snapshot("core/loose_easing_trail_level15", trail)
