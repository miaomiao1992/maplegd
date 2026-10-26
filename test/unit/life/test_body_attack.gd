## BodyAttack (touch damage): the invulnerability timer and flash, the character's and the mob's
## touch areas (sweeps, insets, mirroring, morph boxes), frame parts, overlap and the knockback
## direction (CW vs v83).
extends "res://test/fixtures/cw_test.gd"


func after_each() -> void:
	ClientRules.client = ClientRules.Client.CLASSIC_WORLD


func test_flash_pattern() -> void:
	var dark: Array[bool] = []
	for counter: int in 8:
		dark.append(BodyAttack.is_flash_dark(counter))
	assert_eq(dark, [true, true, false, false, true, true, false, false] as Array[bool])


## After damage the timer counts down from +1500, after a miss up from −1500, 30 ms per update.
func test_invulnerability_timer() -> void:
	var body := BodyAttack.new()
	assert_true(body.is_vulnerable())
	body.start_invulnerability(true)
	assert_eq(body.timer_ms, 1500)
	assert_false(body.is_vulnerable())
	for step: int in 49:
		body.update()
	assert_eq(body.timer_ms, 30)
	body.update()
	assert_true(body.is_vulnerable())
	body.update()
	assert_eq(body.timer_ms, 0)
	body.start_invulnerability(false)
	assert_eq(body.timer_ms, -1500)
	body.update()
	assert_eq(body.timer_ms, -1470)


func test_custom_invulnerable_time() -> void:
	var body := BodyAttack.new()
	body.invulnerable_ms = 45
	body.start_invulnerability(true)
	body.update()
	body.update()
	assert_eq(body.timer_ms, 0)


func test_character_area_standing_and_prone() -> void:
	var stand_left: int = MoveAction.make(MoveAction.STAND, true)
	var prone_left: int = MoveAction.make(MoveAction.PRONE, true)
	var prone_right: int = MoveAction.make(MoveAction.PRONE, false)
	var at := Vector2i(100, 200)
	assert_eq(BodyAttack.get_character_area(stand_left, at, at), Rect2i(78, 135, 44, 65))
	assert_eq(BodyAttack.get_character_area(prone_left, at, at), Rect2i(54, 169, 46, 31))
	assert_eq(BodyAttack.get_character_area(prone_right, at, at), Rect2i(100, 169, 46, 31))


## The area sweeps from the previous shown position; a morph's frame box replaces the body.
func test_character_area_sweep_and_morph() -> void:
	var stand_right: int = MoveAction.make(MoveAction.STAND, false)
	var swept: Rect2i = BodyAttack.get_character_area(
		stand_right,
		Vector2i(100, 200),
		Vector2i(60, 190),
	)
	assert_eq(swept, Rect2i(38, 125, 84, 75))
	var morph := Rect2i(-10, -40, 30, 40)
	assert_eq(
		BodyAttack.get_character_area(stand_right, Vector2i(0, 0), Vector2i(0, 0), morph),
		Rect2i(-20, -40, 30, 40),
	)


## A mob's frame bounds shrink by 25 / 30 / 25 / 10, never past its center.
func test_mob_area_insets() -> void:
	var bounds := Rect2i(-30, -60, 60, 60)
	assert_eq(
		BodyAttack.get_mob_area(bounds, true, Vector2i.ZERO, Vector2i.ZERO),
		Rect2i(-5, -31, 10, 21),
	)
	var small := Rect2i(-10, -20, 20, 20)
	assert_eq(
		BodyAttack.get_mob_area(small, true, Vector2i.ZERO, Vector2i.ZERO),
		Rect2i(-1, -11, 2, 2),
	)


func test_mob_part_area_mirrors_and_sweeps() -> void:
	var part := Rect2i(-40, -20, 10, 20)
	assert_eq(
		BodyAttack.get_mob_part_area(part, true, Vector2i(5, 5), Vector2i(5, 5)),
		Rect2i(-35, -15, 10, 20),
	)
	assert_eq(
		BodyAttack.get_mob_part_area(part, false, Vector2i.ZERO, Vector2i.ZERO),
		Rect2i(30, -20, 10, 20),
	)
	assert_eq(
		BodyAttack.get_mob_part_area(part, true, Vector2i(20, 0), Vector2i.ZERO),
		Rect2i(-40, -20, 30, 20),
	)


func test_frame_parts_until_gap() -> void:
	var frame := SpriteData.new()
	frame.properties = {
		"rect": {
			"0": { "lt": Vector2i(-10, -20), "rb": Vector2i(10, 0) },
			"1": { },
			"3": { "lt": Vector2i(0, 0), "rb": Vector2i(5, 5) },
		},
	}
	assert_eq(
		BodyAttack.get_frame_parts(frame),
		[Rect2i(-10, -20, 20, 20), Rect2i()] as Array[Rect2i],
	)
	assert_eq(BodyAttack.get_frame_parts(SpriteData.new()), [] as Array[Rect2i])


func test_touching_edges_dont_count() -> void:
	assert_true(BodyAttack.touches(Rect2i(0, 0, 10, 10), Rect2i(9, 9, 10, 10)))
	assert_false(BodyAttack.touches(Rect2i(0, 0, 10, 10), Rect2i(10, 0, 10, 10)))


## Away from the mob's motion relative to the character; right when neither moved.
func test_knockback_direction() -> void:
	var zero := Vector2i.ZERO
	assert_eq(BodyAttack.get_knockback(zero, zero, zero, zero, false), Vector2(270, -270))
	assert_eq(
		BodyAttack.get_knockback(zero, zero, Vector2i(-5, 0), zero, false),
		Vector2(-270, -270),
	)
	assert_eq(
		BodyAttack.get_knockback(Vector2i(5, 0), zero, zero, zero, false),
		Vector2(-270, -270),
	)
	assert_eq(
		BodyAttack.get_knockback(Vector2i(-5, 0), zero, zero, zero, false),
		Vector2(270, -270),
	)


## v83 gives no knockback while climbing upwards; CW's touch has no such case.
func test_climbing_knockback_by_client() -> void:
	var up := Vector2i(0, -3)
	var zero := Vector2i.ZERO
	assert_eq(BodyAttack.get_knockback(up, zero, zero, zero, true), Vector2(270, -270))
	ClientRules.client = ClientRules.Client.V83
	assert_eq(BodyAttack.get_knockback(up, zero, zero, zero, true), Vector2.ZERO)
	assert_eq(BodyAttack.get_knockback(Vector2i(0, 3), zero, zero, zero, true), Vector2(270, -270))
