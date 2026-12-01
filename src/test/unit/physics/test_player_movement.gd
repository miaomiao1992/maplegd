## PlayerMovementController on real CW maps: falling, walking, jumping,
## down-jumps, ladders, knockback, bounds, walls, slopes and the move-path
## timer. Traces are pinned per 30 ms tick (state: x, y, vx, vy, foothold or
## minus ladder, move action).
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/physics/physics_helpers.gd")

var _henesys: PhysicalSpace


func before_all() -> void:
	super()
	_henesys = Helpers.space_of(Helpers.HENESYS)


func _ground(id: int) -> Foothold:
	return _henesys.get_foothold(id)


func test_cw_shoe_walks_at_150_px_per_second() -> void:
	var attributes: MovementAttributes = MovementAttributes.for_character(100, 100)
	assert_almost_eq(attributes.walk_speed, 1.2, 0.000001)
	assert_almost_eq(attributes.walk_jump, 1.0, 0.000001)


func test_falls_from_spawn_onto_the_ground() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 112, null, 197)
	var trace: Array = Helpers.run_player(player, 40)
	assert_eq(player.foothold, _ground(142), "lands on foothold 142")
	assert_eq(player.y, 274.0)
	assert_eq(player.x, 112.0)
	assert_eq(MoveAction.get_action(player.move_action), MoveAction.STAND)
	assert_snapshot("physics/player_fall_from_spawn", trace)


func test_walking_right_reaches_150_px_per_second_and_stays_on_ground() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 112, _ground(142))
	var trace: Array = Helpers.run_player(player, 100, 1)
	assert_almost_eq(Helpers.top_speed_of(trace), 150.0, 0.0001, "CW top walk speed")
	for state: Array in trace:
		assert_eq(state[1], 274.0, "flat ground keeps y")
	assert_eq(MoveAction.get_action(player.move_action), MoveAction.WALK)
	assert_false(MoveAction.is_facing_left(player.move_action))
	assert_true(player.foothold.is_floor())
	assert_snapshot("physics/player_walk_right", trace)


func test_walking_left_faces_left_and_reaches_the_same_speed() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 112, _ground(142))
	var trace: Array = Helpers.run_player(player, 60, -1)
	assert_almost_eq(Helpers.top_speed_of(trace), 150.0, 0.0001)
	assert_lt(player.x, 112.0)
	assert_true(MoveAction.is_facing_left(player.move_action))
	assert_snapshot("physics/player_walk_left", trace)


func test_releasing_the_key_brakes_to_a_stop() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 112, _ground(142))
	Helpers.run_player(player, 30, 1)
	var trace: Array = Helpers.run_player(player, 20)
	assert_eq(player.vx, 0.0, "stopped")
	assert_eq(player.foothold_speed, 0.0)
	assert_eq(MoveAction.get_action(player.move_action), MoveAction.STAND)
	assert_snapshot("physics/player_brake", trace)


func test_jump_in_place_peaks_about_77_px_up_and_lands_back() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 112, _ground(142))
	var jumps: Array = [0]
	player.jumped.connect(
		func() -> void:
			jumps[0] += 1,
	)
	player.press_jump()
	var trace: Array = Helpers.run_player(player, 40)
	assert_eq(jumps[0], 1, "one jumped signal")
	var first: Array = trace[0]
	assert_eq(MoveAction.get_action(first[5]), MoveAction.JUMP)
	var apex: float = Helpers.apex_of(trace)
	assert_between(274.0 - apex, 70.0, 80.0, "jump height ~555^2 / 4000")
	assert_eq(player.foothold, _ground(142), "lands where it took off")
	assert_eq(player.x, 112.0)
	assert_snapshot("physics/player_jump_in_place", trace)


func test_walking_jump_keeps_momentum() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 112, _ground(142))
	Helpers.run_player(player, 20, 1)
	player.press_jump()
	var trace: Array = Helpers.run_player(player, 40, 1)
	assert_gt(player.x, 200.0)
	assert_not_null(player.foothold, "landed")
	assert_eq(player.y, 274.0)
	assert_snapshot("physics/player_walking_jump", trace)


func test_jump_key_does_nothing_where_the_map_limits_jumps() -> void:
	var space: PhysicalSpace = Helpers.space_of(Helpers.HENESYS)
	space.field_limit = MapInfoData.FieldLimit.LIMIT_JUMP
	var player: PlayerMovementController = Helpers.player_at(space, 112, space.get_foothold(142))
	player.press_jump()
	Helpers.run_player(player, 5)
	assert_eq(player.foothold, space.get_foothold(142))
	assert_eq(player.y, 274.0)


func test_down_jump_drops_from_a_platform_to_the_ground() -> void:
	# Platform 244 (y 218) floats above the town ground (165, y 274).
	var player: PlayerMovementController = Helpers.player_at(_henesys, -20, _ground(244))
	var jumps: Array = [0]
	player.jumped.connect(
		func() -> void:
			jumps[0] += 1,
	)
	player.set_input(0, 1)
	player.press_jump()
	var trace: Array = Helpers.run_player(player, 30, 0, 1)
	assert_eq(jumps[0], 1)
	assert_eq(player.foothold, _ground(165), "lands on the ground below")
	assert_eq(player.y, 274.0)
	# The press arms the jump; it leaves the foothold on the second tick.
	assert_eq(trace[0][4], 244)
	assert_eq(trace[1][4], 0)
	assert_snapshot("physics/player_down_jump", trace)


func test_down_jump_is_refused_on_the_lowest_ground() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 112, _ground(142))
	player.set_input(0, 1)
	player.press_jump()
	Helpers.run_player(player, 5, 0, 1)
	assert_eq(player.foothold, _ground(142))
	assert_eq(MoveAction.get_action(player.move_action), MoveAction.PRONE)


func test_down_jump_is_refused_while_an_action_plays() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, -20, _ground(244))
	player.set_input(0, 1)
	player.press_jump(true)
	Helpers.run_player(player, 5, 0, 1)
	assert_eq(player.foothold, _ground(244))


func test_down_jump_is_refused_where_the_map_limits_fall_down() -> void:
	var space: PhysicalSpace = Helpers.space_of(Helpers.HENESYS)
	space.field_limit = MapInfoData.FieldLimit.LIMIT_FALL_DOWN
	var player: PlayerMovementController = Helpers.player_at(space, -20, space.get_foothold(244))
	player.set_input(0, 1)
	player.press_jump()
	Helpers.run_player(player, 5, 0, 1)
	assert_eq(player.foothold, space.get_foothold(244))


func test_down_jump_is_refused_on_forbid_fall_down_footholds() -> void:
	# Foothold 350 (y 35) of map 10001082 has "forbidFallDown" and ground at
	# y 215 below it.
	var space: PhysicalSpace = Helpers.space_of(Helpers.FORBID_FALL_MAP)
	var on: Foothold = space.get_foothold(350)
	assert_true(on.forbid_fall_down)
	var player: PlayerMovementController = Helpers.player_at(space, 765, on)
	player.set_input(0, 1)
	player.press_jump()
	Helpers.run_player(player, 5, 0, 1)
	assert_eq(player.foothold, on)


func test_walking_off_a_platform_falls_to_the_ground() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 20, _ground(244))
	var trace: Array = Helpers.run_player(player, 40, 1)
	assert_eq(player.y, 274.0)
	assert_eq(player.foothold.group, 0)
	assert_gt(player.x, 41.0)
	assert_snapshot("physics/player_walk_off_platform", trace)


func test_left_bound_stops_the_walk() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, -500, _ground(158))
	Helpers.run_player(player, 60, -1)
	assert_eq(_henesys.left, -548)
	assert_eq(player.x, -548.0, "clamped to the map's left bound")
	assert_eq(player.vx, 0.0)


func test_a_rising_wall_blocks_the_walk() -> void:
	# Foothold 14 (x 4403..4417) starts at the foot of wall 6.
	var player: PlayerMovementController = Helpers.player_at(_henesys, 4415, _ground(14))
	var trace: Array = Helpers.run_player(player, 20, -1)
	assert_eq(player.x, 4403.0)
	assert_eq(player.foothold, _ground(14))
	assert_eq(player.foothold_speed, 0.0)
	assert_snapshot("physics/player_wall_block", trace)


func test_walking_up_a_slope_follows_it() -> void:
	# 57 (y -116) -> slope 56 (up to y -176) -> 53 (y -176).
	var player: PlayerMovementController = Helpers.player_at(_henesys, 5400, _ground(57))
	var trace: Array = Helpers.run_player(player, 40, 1)
	assert_eq(player.foothold, _ground(53))
	assert_almost_eq(player.y, -176.0, 0.000001)
	var on_slope: bool = false
	for state: Array in trace:
		if state[4] == 56:
			on_slope = true
			var slope: Foothold = _ground(56)
			# Within a pixel: the 500 ms path send rounds x and y.
			var on_line: float = slope.y_at(slope.distance_of(state[0], state[1]))
			assert_almost_eq(state[1], on_line, 1.0)
			# Uphill at the full 150 px/s along the slope.
			var speed: float = sqrt(state[2] * state[2] + state[3] * state[3])
			assert_almost_eq(speed, 150.0, 0.1)
	assert_true(on_slope, "walked over the slope")
	assert_snapshot("physics/player_walk_up_slope", trace)


func test_walking_down_a_slope() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 5580, _ground(53))
	var trace: Array = Helpers.run_player(player, 80, -1)
	assert_eq(player.foothold.group, 34)
	assert_almost_eq(player.y, -116.0, 0.000001)
	assert_snapshot("physics/player_walk_down_slope", trace)


func test_climbs_a_ladder_and_steps_off_on_top() -> void:
	# Ladder 2: x 3398, y 126..332, foothold 173 below and 36 on top.
	var player: PlayerMovementController = Helpers.player_at(_henesys, 3398, _ground(173))
	var trace: Array = Helpers.run_player(player, 70, 0, -1)
	assert_eq(trace[0][4], -2, "grabbed ladder 2 on the first tick")
	assert_eq(trace[0][1], 332.0, "grabbed at the ladder's bottom")
	assert_eq(MoveAction.get_action(trace[1][5]), MoveAction.LADDER)
	# CW climbs 3 px per tick times the shoe's walk speed.
	assert_almost_eq(trace[2][1] - trace[1][1], -3.6, 0.000001)
	assert_eq(player.foothold, _ground(36), "stands on the top foothold")
	assert_eq(player.y, 124.0)
	assert_snapshot("physics/player_climb_ladder_up", trace)


func test_climbs_down_a_ladder_from_its_top() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 3398, _ground(36))
	var trace: Array = Helpers.run_player(player, 70, 0, 1)
	assert_eq(trace[0][4], -2)
	assert_eq(trace[0][1], 126.0, "grabbed at the ladder's top")
	assert_eq(player.foothold, _ground(173))
	assert_eq(player.y, 334.0)
	assert_snapshot("physics/player_climb_ladder_down", trace)


func test_jumps_sideways_off_a_ladder() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 3398, _ground(173))
	Helpers.run_player(player, 20, 0, -1)
	assert_true(player.is_climbing())
	player.set_input(1, 0)
	player.press_jump()
	player.set_input(1, 0)
	player.work(Helpers.TICK_MS)
	assert_false(player.is_climbing())
	# 1.2 * 125 * 1.3 sideways, half the jump speed up.
	var trace: Array = Helpers.run_player(player, 40, 1)
	assert_not_null(player.foothold)
	assert_snapshot("physics/player_ladder_jump", trace)


func test_jump_without_direction_stays_on_the_ladder() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 3398, _ground(173))
	Helpers.run_player(player, 10, 0, -1)
	player.press_jump()
	Helpers.run_player(player, 3)
	assert_true(player.is_climbing())


func test_grabs_a_ladder_while_falling_holding_up() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 3398, null, 150)
	Helpers.run_player(player, 1)
	var trace: Array = Helpers.run_player(player, 3, 0, -1)
	assert_true(player.is_climbing())
	assert_eq(player.ladder_rope.id, 2)
	assert_eq(player.vy, 0.0)
	assert_snapshot("physics/player_grab_while_falling", trace)


func test_knockback_pushes_back_and_lands() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	player.add_impact(-180.0, -350.0)
	var trace: Array = Helpers.run_player(player, 40)
	assert_eq(trace[0][4], 0, "airborne after the impact")
	# Air drag (float_drag2 * float_coefficient) brakes it a little.
	assert_almost_eq(trace[0][2], -179.97, 0.000001)
	assert_eq(trace[0][3], -350.0 + 2000.0 * 0.03)
	assert_lt(player.x, 400.0)
	assert_eq(player.y, 274.0)
	assert_snapshot("physics/player_knockback", trace)


func test_impacts_merge_like_the_client() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	player.add_impact(-100.0, -200.0)
	player.add_impact(-150.0, 50.0)
	assert_eq(player.impact_vx, -150.0, "same direction: capped at the larger")
	assert_eq(player.impact_vy, -150.0, "opposite: added")


func test_alert_stance_shows_while_time_is_left() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 112, _ground(142))
	player.start_alert()
	assert_eq(player.alert_ms, PlayerMovementController.ALERT_MS)
	player.start_alert(1000)
	assert_eq(player.alert_ms, 5000, "a shorter alert keeps the longer one")
	player.work(Helpers.TICK_MS)
	assert_eq(MoveAction.get_action(player.move_action), MoveAction.ALERT)
	player.alert_ms = 30
	player.work(Helpers.TICK_MS)
	assert_eq(MoveAction.get_action(player.move_action), MoveAction.STAND)
	player.alert_ms = 40
	player.count_down_alert()
	assert_eq(player.alert_ms, 10)
	player.count_down_alert()
	assert_eq(player.alert_ms, 0)


func test_reversed_controls_mirror_input() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 112, _ground(142))
	player.reversed_controls = true
	player.set_input(1, -1)
	assert_eq(player.input_x, -1)
	assert_eq(player.input_y, 1)


func test_move_path_goes_out_every_500_ms() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 112, _ground(142))
	var sent: Array[int] = []
	var tick: Array = [0]
	player.move_path_sent.connect(
		func() -> void:
			sent.append(tick[0]),
	)
	for index: int in 100:
		tick[0] = index + 1
		player.set_input(1, 0)
		player.work(Helpers.TICK_MS)
	assert_eq(sent, [17, 34, 51, 68, 85] as Array[int])


func test_move_path_send_rounds_the_state() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 112, _ground(142))
	for index: int in 17:
		player.set_input(1, 0)
		player.work(Helpers.TICK_MS)
	assert_eq(player.x, roundf(player.x), "x snapped to whole pixels")
	assert_eq(player.vx, roundf(player.vx))


func test_forced_flush_sends_the_path_now() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 112, _ground(142))
	var sent: Array = [0]
	player.move_path_sent.connect(
		func() -> void:
			sent[0] += 1,
	)
	player.force_flush_check = func() -> bool:
		return true
	player.work(Helpers.TICK_MS)
	assert_eq(sent[0], 1)
	assert_eq(player.move_path_elapsed_ms, 0)


func test_held_player_does_not_move_and_release_throws() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 112, _ground(142))
	player.hold_at(300.4, 100.6)
	assert_true(player.held)
	Helpers.run_player(player, 5)
	assert_eq(player.x, 300.0)
	assert_eq(player.y, 101.0)
	player.release(PlayerMovementController.MAX_THROW_SPEED * 2.0, 0.0)
	assert_false(player.held)
	assert_almost_eq(player.vx, PlayerMovementController.MAX_THROW_SPEED, 0.001)
	assert_null(player.foothold)


func test_dead_player_ignores_input_but_falls() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 112, null, 197)
	player.dead = true
	player.press_jump()
	Helpers.run_player(player, 40, 1)
	assert_eq(player.x, 112.0)
	assert_eq(player.foothold, _ground(142))
	assert_eq(MoveAction.get_action(player.move_action), MoveAction.DEAD)


func test_long_fall_reports_a_hard_landing() -> void:
	# Hunting Ground I: from the top bound at x -300 down to the ground
	# (foothold 113, y 215) is about 1600 px.
	var space: PhysicalSpace = Helpers.space_of(Helpers.HUNTING_GROUND)
	var player: PlayerMovementController = Helpers.player_at(space, -300, null, -1400)
	var landings: Array[int] = []
	player.landed_hard.connect(
		func(updates: int) -> void:
			landings.append(updates),
	)
	Helpers.run_player(player, 120)
	assert_eq(player.foothold, space.get_foothold(113))
	assert_eq(landings.size(), 1)
	assert_gt(landings[0], PlayerMovementController.FALL_DAMAGE_UPDATES)
	assert_snapshot("physics/player_hard_landing_updates", landings)


func test_short_fall_does_not_hurt() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 112, null, 197)
	var landings: Array[int] = []
	player.landed_hard.connect(
		func(updates: int) -> void:
			landings.append(updates),
	)
	Helpers.run_player(player, 40)
	assert_eq(landings.size(), 0)


func test_climbs_a_rope_in_the_hunting_ground() -> void:
	# Rope 4: x 675, y -83..143 (ground y 215 below, foothold 9 at y -85 on top).
	var space: PhysicalSpace = Helpers.space_of(Helpers.HUNTING_GROUND)
	var rope: LadderRopeData = space.get_ladder_rope(4)
	assert_false(rope.is_ladder)
	var player: PlayerMovementController = Helpers.player_at(space, 675, null, 130)
	Helpers.run_player(player, 1)
	var trace: Array = Helpers.run_player(player, 80, 0, -1)
	assert_eq(MoveAction.get_action(trace[1][5]), MoveAction.ROPE)
	assert_eq(player.foothold, space.get_foothold(9))
	assert_eq(player.y, -85.0)
	assert_snapshot("physics/player_climb_rope", trace)


func test_steep_floor_slides_the_player_down() -> void:
	# Foothold 294 of map 10000000 is steeper than the 0.9 walk slant.
	var space: PhysicalSpace = Helpers.space_of(Helpers.STEEP_MAP)
	var steep: Foothold = space.get_foothold(294)
	assert_gt(absf(steep.direction_y), 0.9)
	var player: PlayerMovementController = Helpers.player_at(space, 2952, steep)
	var trace: Array = Helpers.run_player(player, 10)
	assert_gt(player.y, trace[0][1] - 0.0001)
	assert_ne(player.get_path_foothold(), 294, "slid off the steep floor")
	assert_snapshot("physics/player_steep_slide", trace)


func test_get_snapshot_blends_previous_and_current() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 112, _ground(142))
	player.previous_x = 100.0
	player.previous_y = 270.0
	player.x = 110.0
	player.y = 274.0
	assert_eq(player.get_snapshot(0.0), Vector2i(110, 274))
	assert_eq(player.get_snapshot(1.0), Vector2i(100, 270))
	assert_eq(player.get_snapshot(0.5), Vector2i(105, 272))
	assert_eq(player.get_position(), Vector2i(110, 274))


func test_move_to_lets_go_and_falls() -> void:
	var player: PlayerMovementController = Helpers.player_at(_henesys, 3398, _ground(173))
	Helpers.run_player(player, 5, 0, -1)
	player.move_to(112, 197)
	assert_false(player.is_climbing())
	assert_false(player.is_on_foothold())
	Helpers.run_player(player, 40)
	assert_eq(player.foothold, _ground(142))
