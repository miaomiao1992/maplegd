## PhysicalSpace queries on Henesys (bounds, groups, foothold and ladder
## searches, line blocks) plus the pure helpers: Foothold geometry,
## MovementController.round_half_up / to_seconds, MoveAction packing,
## MovementAttributes shoes, FieldAttributes and the physics constants.
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/physics/physics_helpers.gd")

var _henesys: PhysicalSpace


func before_all() -> void:
	super()
	_henesys = Helpers.space_of(Helpers.HENESYS)


func after_each() -> void:
	ClientRules.client = ClientRules.Client.CLASSIC_WORLD


func test_henesys_bounds_come_from_its_footholds() -> void:
	assert_eq(_henesys.footholds.size(), 302)
	assert_eq(_henesys.ladder_ropes.size(), 2)
	assert_eq(
		[_henesys.left, _henesys.top, _henesys.right, _henesys.bottom],
		[-548, -485, 6308, 730],
	)
	assert_eq(_henesys.base_group, 0)
	assert_eq(_henesys.field_limit, 0)


func test_group_order_and_ranges() -> void:
	assert_eq(_henesys.group_order[0], 4, "first stored foothold's group")
	assert_eq(_henesys.get_group_range(17), Vector2i(195, 611))
	assert_eq(_henesys.get_group_range(999), Vector2i(0x7FFFFFFF, -0x80000000), "unknown group")
	var ranges: Dictionary = { }
	for group: int in _henesys.group_order:
		ranges[group] = [_henesys.get_group_range(group), _henesys.group_footholds[group].size()]
	assert_snapshot("physics/henesys_group_ranges", ranges)


func test_footholds_link_prev_and_next() -> void:
	var middle: Foothold = _henesys.get_foothold(142)
	assert_eq(middle.prev.id, 137)
	assert_eq(middle.next.id, 149)
	assert_null(_henesys.get_foothold(244).prev)
	assert_null(_henesys.get_foothold(0))


func test_ladders_are_sorted_by_id() -> void:
	assert_eq(_henesys.ladder_ropes[0].id, 1)
	var ladder: LadderRopeData = _henesys.get_ladder_rope(2)
	assert_eq([ladder.x, ladder.y1, ladder.y2], [3398, 126, 332])
	assert_true(ladder.is_ladder)
	assert_true(ladder.has_upper_foothold)
	assert_null(_henesys.get_ladder_rope(3))


func test_find_foothold_below_takes_the_nearest_floor() -> void:
	var found: Array = _henesys.find_foothold_below(112, 197)
	assert_eq((found[0] as Foothold).id, 142)
	assert_eq(found[1], 274)
	# Platform 244 (y 218) is nearer than the ground under it.
	assert_eq((_henesys.find_foothold_below(-20, 200)[0] as Foothold).id, 244)
	assert_eq((_henesys.find_foothold_below(-20, 219)[0] as Foothold).id, 165)
	# On the floor counts as below.
	assert_eq((_henesys.find_foothold_below(112, 274)[0] as Foothold).id, 142)


func test_find_foothold_below_respects_the_depth_limit() -> void:
	var found: Array = _henesys.find_foothold_below(112, 197, 270)
	assert_null(found[0])
	assert_eq(found[1], 270, "the limit comes back with no foothold")


func test_find_foothold_below_ignores_walls() -> void:
	# x 4403 is wall 6/9's x; the nearest floor there is 8 (ends at 4403).
	var found: Array = _henesys.find_foothold_below(4403, 150)
	assert_eq((found[0] as Foothold).id, 8)


## floor_below / floor_at_or_above give the Foothold alone; the find_*
## versions add its height (or the limit when there is none).
func test_floor_queries_return_the_foothold() -> void:
	assert_eq(_henesys.floor_below(112, 197).id, 142)
	assert_eq(_henesys.floor_below(-20, 200).id, 244)
	assert_eq(_henesys.floor_below(-20, 219).id, 165)
	assert_null(_henesys.floor_below(112, 197, 270))
	assert_eq(_henesys.floor_at_or_above(-20, 274).id, 165, "at counts")
	assert_eq(_henesys.floor_at_or_above(-20, 273).id, 244)
	assert_null(_henesys.floor_at_or_above(-20, 273, 218))
	for x: int in range(-400, 4400, 97):
		for y: int in range(-300, 400, 83):
			assert_same(_henesys.floor_below(x, y), _henesys.find_foothold_below(x, y)[0])
			assert_same(_henesys.floor_at_or_above(x, y), _henesys.find_floor_at_or_above(x, y)[0])


func test_find_floor_at_or_above() -> void:
	var found: Array = _henesys.find_floor_at_or_above(-20, 274)
	assert_eq((found[0] as Foothold).id, 165, "at counts")
	found = _henesys.find_floor_at_or_above(-20, 273)
	assert_eq((found[0] as Foothold).id, 244)
	assert_eq(found[1], 218)
	found = _henesys.find_floor_at_or_above(-20, 273, 218)
	assert_null(found[0], "only floors lower than min_y count")
	found = _henesys.find_floor_at_or_above(-20, 217)
	assert_eq((found[0] as Foothold).id, 245)
	found = _henesys.find_floor_at_or_above(-20, 100)
	assert_eq((found[0] as Foothold).id, 212)
	found = _henesys.find_floor_at_or_above(-20, 90)
	assert_null(found[0], "nothing above the top floor")


func test_find_footholds_returns_id_order() -> void:
	var ids: Array[int] = []
	for foothold: Foothold in _henesys.find_footholds(80, 270, 200, 280):
		ids.append(foothold.id)
	assert_eq(ids, [137, 142, 149] as Array[int])


func test_find_ladder_rope_reaches_20_px_in_cw() -> void:
	assert_eq(_henesys.find_ladder_rope(3378, 200, 3378, 210).id, 2)
	assert_null(_henesys.find_ladder_rope(3377, 200, 3377, 210))
	assert_null(_henesys.find_ladder_rope(3398, 100, 3398, 120), "above the top")
	ClientRules.client = ClientRules.Client.V83
	assert_null(_henesys.find_ladder_rope(3378, 200, 3378, 210), "v83 reaches 10 px")
	assert_eq(_henesys.find_ladder_rope(3388, 200, 3388, 210).id, 2)


func test_find_line_block() -> void:
	# Straight down through the ground at x 112.
	assert_eq(_henesys.find_line_block(112, 200, 112, 300, 0), [Vector2i(112, 274)])
	# From below the floor up through it: floors block only from above.
	assert_eq(_henesys.find_line_block(112, 300, 112, 200, 0), [])
	assert_eq(_henesys.find_line_block(112, 200, 112, 200, 0), [], "no length")
	# Along the open air above the ground.
	assert_eq(_henesys.find_line_block(100, 250, 170, 250, 0), [])


func test_find_line_block_walls_only_for_own_group() -> void:
	# Wall 6 (x 4403, y 210..244, group 4) blocks a shot of group 4 moving
	# left only.
	var other: Array = _henesys.find_line_block(4410, 230, 4390, 230, 7)
	var own: Array = _henesys.find_line_block(4410, 230, 4390, 230, 4)
	assert_snapshot("physics/henesys_wall_line_block", [other, own])


func test_field_attributes_default() -> void:
	var attributes: FieldAttributes = _henesys.get_field_attributes(0, 0)
	assert_eq(attributes, _henesys.default_field_attributes)
	assert_eq(
		[attributes.walk, attributes.drag, attributes.fly, attributes.gravity],
		[1.0, 1.0, 1.0, 1.0],
	)
	assert_false(attributes.is_water())
	attributes = FieldAttributes.new()
	attributes.fly = -1.0
	assert_true(attributes.is_water())


func test_foothold_geometry() -> void:
	var slope: Foothold = _henesys.get_foothold(56)
	assert_true(slope.is_floor())
	assert_false(slope.is_wall())
	assert_almost_eq(slope.length, sqrt(90.0 * 90.0 + 60.0 * 60.0), 0.000001)
	assert_almost_eq(slope.direction_x, 90.0 / slope.length, 0.000001)
	assert_almost_eq(slope.direction_y, -60.0 / slope.length, 0.000001)
	assert_eq(slope.height_at(5490), -146)
	assert_eq(slope.height_at(5446), -116, "integer division truncates toward 0")
	assert_almost_eq(slope.x_at(slope.length), 5535.0, 0.000001)
	assert_almost_eq(slope.y_at(slope.length), -176.0, 0.000001)
	assert_almost_eq(slope.distance_of(5535.0, -176.0), slope.length, 0.000001)
	assert_almost_eq(slope.project(150.0, 0.0), 150.0 * slope.direction_x, 0.000001)
	assert_lt(slope.side_of(5490, -200), 0, "above is negative")
	assert_gt(slope.side_of(5490, -100), 0, "below is positive")
	assert_eq(slope.side_of(5445, -116), 0)


func test_foothold_walls() -> void:
	var wall: Foothold = _henesys.get_foothold(6)
	assert_true(wall.is_wall())
	assert_false(wall.is_floor())
	# Distance along a steep segment is measured along y.
	assert_almost_eq(wall.distance_of(4403.0, 227.0), 17.0, 0.000001)


func test_passes_corner() -> void:
	var first: Foothold = _henesys.get_foothold(57)
	var second: Foothold = _henesys.get_foothold(56)
	assert_true(Foothold.passes_corner(first, second, 5445, -100))
	assert_false(Foothold.passes_corner(first, second, 5445, -130))


func test_round_half_up() -> void:
	var cases: Array = [0.5, 1.5, 2.4999, -0.5, -1.5, -0.4999999, -0.50000001, -2.6, 0.0, 7.0]
	var results: Array[int] = []
	for value: float in cases:
		results.append(MovementController.round_half_up(value))
	assert_eq(results, [1, 2, 2, 0, -1, 0, -1, -3, 0, 7] as Array[int])


func test_to_seconds_cw_divides_by_1000() -> void:
	assert_eq(MovementController.to_seconds(30), 0.03)
	assert_eq(MovementController.to_seconds(9), 9 / 1000.0)
	ClientRules.client = ClientRules.Client.V83
	assert_eq(MovementController.to_seconds(9), 9 * 0.001)


func test_move_action_packing() -> void:
	var code: int = MoveAction.make(MoveAction.WALK, true)
	assert_eq(code, 3)
	assert_eq(MoveAction.get_action(code), MoveAction.WALK)
	assert_true(MoveAction.is_facing_left(code))
	assert_eq(MoveAction.face(code, 0), code)
	assert_eq(MoveAction.face(code, 1), MoveAction.make(MoveAction.WALK, false))
	assert_eq(MoveAction.make(MoveAction.DEAD, false), 18)


func test_character_shoe_clamps_speed_and_adds_20() -> void:
	var table: Array = []
	for speed: int in [0, 30, 100, 140, 200]:
		var shoe: MovementAttributes = MovementAttributes.for_character(speed, 123)
		table.append([speed, snappedf(shoe.walk_speed, 0.0001), snappedf(shoe.walk_jump, 0.0001)])
	assert_eq(table[0][1], 0.5, "clamped to 30, +20")
	assert_eq(table[4][1], 1.6, "clamped to 140, +20")
	var limited: MovementAttributes = MovementAttributes.for_character(140, 123, 1)
	assert_eq([limited.walk_speed, limited.walk_jump], [1.0, 1.0], "field level 1 ignores stats")
	var fast: MovementAttributes = MovementAttributes.for_character(30, 50, 2)
	assert_eq([fast.walk_speed, fast.walk_jump], [1.5, 1.2])
	var penalty: MovementAttributes = MovementAttributes.for_character(100, 100, 0, 150)
	assert_almost_eq(penalty.walk_speed, 0.2, 0.000001, "penalty floors at 0, bonus stays")
	assert_snapshot("physics/character_shoes", table)


func test_mob_shoe_scales_force_by_ten() -> void:
	var snail: MovementAttributes = Assets.mob(3).create_movement_attributes()
	assert_almost_eq(snail.walk_speed, 0.5, 0.000001, "speed -50")
	assert_eq(snail.walk_acceleration, 10.0)
	assert_eq(snail.walk_drag, 10.0)
	assert_false(snail.can_fly())
	var stirge: MovementAttributes = Assets.mob(17).create_movement_attributes()
	assert_true(stirge.can_fly())
	assert_almost_eq(stirge.fly_speed, 0.8, 0.000001, "flySpeed -20")
	var slowed: MovementAttributes = Assets.mob(3).create_movement_attributes(-200)
	assert_almost_eq(slowed.walk_speed, 0.1, 0.000001, "never below 10 %")


func test_physics_constants_are_the_client_defaults() -> void:
	var constants: PhysicsConstants = Assets.physics_constants()
	assert_eq(constants.walk_force, 140000.0)
	assert_eq(constants.walk_speed, 125.0)
	assert_eq(constants.gravity_acc, 2000.0)
	assert_eq(constants.fall_speed, 670.0)
	assert_eq(constants.jump_speed, 555.0)
	var defaults := PhysicsConstants.new()
	for property: String in [
		"walk_drag",
		"slip_force",
		"slip_speed",
		"float_drag1",
		"float_drag2",
		"swim_speed",
	]:
		assert_eq(constants.get(property), defaults.get(property), property)


func test_speed_jump_limit_and_view_range_parse() -> void:
	var hunting: PhysicalSpace = Helpers.space_of(Helpers.HUNTING_GROUND)
	assert_eq(
		[hunting.left, hunting.top, hunting.right, hunting.bottom, hunting.speed_jump_limit],
		[-459, -1405, 1719, 550, 0],
	)
