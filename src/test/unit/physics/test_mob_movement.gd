## MobMovementController on Henesys Hunting Ground I with every generator
## seeded: walker wandering and edge turns, chasing, jumpers' jumps and drops,
## flyers, knockback pushes and chunk simulation into a MovePath.
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/physics/physics_helpers.gd")
const BLUE_SNAIL: int = 3
const SLIME: int = 7
const ORANGE_MUSHROOM: int = 9
const STIRGE: int = 17

var _space: PhysicalSpace


func before_all() -> void:
	super()
	_space = Helpers.space_of(Helpers.HUNTING_GROUND)


func _on(id: int) -> Foothold:
	return _space.get_foothold(id)


func test_move_abilities_come_from_the_animations() -> void:
	assert_eq(Assets.mob(BLUE_SNAIL).get_move_ability(), MobMovementController.MoveAbility.WALK)
	assert_eq(Assets.mob(SLIME).get_move_ability(), MobMovementController.MoveAbility.JUMP)
	assert_eq(Assets.mob(STIRGE).get_move_ability(), MobMovementController.MoveAbility.FLY)
	assert_eq(Assets.mob(910000).get_move_ability(), MobMovementController.MoveAbility.STOP)


func test_walker_wanders_on_its_ground() -> void:
	var snail: MobMovementController = Helpers.mob_at(_space, BLUE_SNAIL, 262, _on(128))
	var trace: Array = Helpers.run(snail, 300)
	var moved: bool = false
	for state: Array in trace:
		assert_eq(state[1], 215.0, "stays on the ground")
		moved = moved or state[0] != 262.0
	assert_true(moved, "it wandered")
	# Blue Snail: speed -50 -> 62.5 px/s at most.
	assert_lte(Helpers.top_speed_of(trace), 62.5 + 0.0001)
	assert_snapshot("physics/mob_walker_wander", trace)


func test_walker_thinks_every_90_ms() -> void:
	var snail: MobMovementController = Helpers.mob_at(_space, BLUE_SNAIL, 262, _on(128))
	snail.work(30)
	snail.work(30)
	assert_eq(snail.ai_elapsed_ms, 60)
	snail.work(30)
	assert_eq(snail.ai_elapsed_ms, 0)


func test_walker_turns_before_the_end_of_a_platform() -> void:
	# Foothold 152 (x 1197..1396, y 150) has no neighbors.
	var snail: MobMovementController = Helpers.mob_at(_space, BLUE_SNAIL, 1300, _on(152))
	var trace: Array = Helpers.run(snail, 900)
	var low: float = INF
	var high: float = -INF
	for state: Array in trace:
		assert_eq(state[4], 152, "never walks off")
		low = minf(low, state[0])
		high = maxf(high, state[0])
	assert_gte(low, 1197.0 + MobMovementController.EDGE_MARGIN - 0.0001)
	assert_lte(high, 1396.0 - MobMovementController.EDGE_MARGIN + 0.0001)
	assert_snapshot("physics/mob_walker_platform_range", [low, high])


func test_chase_time_is_180_to_240_seconds() -> void:
	var snail: MobMovementController = Helpers.mob_at(_space, BLUE_SNAIL, 262, _on(128))
	var player: PlayerMovementController = Helpers.player_at(_space, 900, _on(129))
	snail.set_target(player)
	assert_eq(snail.target, player)
	assert_between(snail.chase_ms, 180000, 239999)
	assert_snapshot("physics/mob_chase_ms", snail.chase_ms)
	snail.set_target(null)
	assert_null(snail.target)


func test_walker_chases_its_target() -> void:
	var snail: MobMovementController = Helpers.mob_at(_space, BLUE_SNAIL, 262, _on(128))
	var player: PlayerMovementController = Helpers.player_at(_space, 900, _on(129))
	snail.set_target(player)
	var trace: Array = Helpers.run(snail, 150)
	assert_eq(snail.direction, 1, "heads right, toward the target")
	assert_gt(snail.x, 400.0)
	assert_snapshot("physics/mob_walker_chase", trace)


func test_chase_runs_out() -> void:
	var snail: MobMovementController = Helpers.mob_at(_space, BLUE_SNAIL, 262, _on(128))
	var player: PlayerMovementController = Helpers.player_at(_space, 900, _on(129))
	snail.set_target(player)
	snail.chase_ms = 100
	Helpers.run(snail, 6)
	assert_null(snail.target)


func test_stunned_mob_stands_still() -> void:
	var snail: MobMovementController = Helpers.mob_at(_space, BLUE_SNAIL, 262, _on(128))
	snail.stunned = true
	Helpers.run(snail, 60)
	assert_eq(snail.x, 262.0)
	assert_eq(MoveAction.get_action(snail.move_action), MoveAction.STAND)


func test_jumper_wanders_and_jumps() -> void:
	var slime: MobMovementController = Helpers.mob_at(_space, SLIME, 217, _on(15))
	var trace: Array = Helpers.run(slime, 400)
	var airborne: int = 0
	for state: Array in trace:
		if state[4] == 0:
			airborne += 1
	assert_gt(airborne, 0, "jumped at least once")
	assert_snapshot("physics/mob_jumper_wander", trace)


func test_jumper_can_jump_and_drop_table() -> void:
	# Can a slime on group 15 (y -85) jump toward each side or drop down, at
	# several x along the platform, with and without a home?
	var table: Array = []
	for x: int in [-120, -60, 0, 217, 600, 1000, 1380]:
		var on: Foothold = _space.find_foothold_below(x, -90)[0]
		var homed: MobMovementController = Helpers.mob_at(_space, SLIME, x, on)
		var homeless: MobMovementController = Helpers.mob_at(_space, SLIME, x, on, true)
		table.append(
			[
				x,
				on.id,
				homed.can_jump_toward(-1),
				homed.can_jump_toward(1),
				homed.can_drop_down(),
				homeless.can_jump_toward(-1),
				homeless.can_jump_toward(1),
				homeless.can_drop_down(),
			]
		)
	assert_snapshot("physics/mob_jumper_probe_table", table)


func test_homeless_jumper_never_drops() -> void:
	var slime: MobMovementController = Helpers.mob_at(_space, SLIME, 217, _on(15), true)
	assert_false(slime.can_drop_down())
	assert_true(slime.can_jump_toward(0), "no direction can always jump")


func test_homed_jumper_drops_to_ground_within_reach() -> void:
	# A home low on the ground (y 215) lets the slime at y -85 search down to
	# it... but at most 200 px below itself, so the ground 300 px down is out.
	var slime: MobMovementController = Helpers.mob_at(_space, SLIME, 217, _on(15), true)
	slime.set_home(Vector2i(217, 215), _on(128))
	assert_false(slime.can_drop_down())


func test_jumper_chases_and_records() -> void:
	var mushroom: MobMovementController = Helpers.mob_at(_space, ORANGE_MUSHROOM, 176, _on(50))
	var player: PlayerMovementController = Helpers.player_at(_space, 500, _on(40))
	mushroom.set_target(player)
	var trace: Array = Helpers.run(mushroom, 200)
	assert_gt(mushroom.x, 176.0)
	assert_snapshot("physics/mob_jumper_chase", trace)


func test_flyer_roams_inside_the_map() -> void:
	var stirge := MobMovementController.new(_space)
	Helpers.seed_mob(stirge)
	var data: MobData = Assets.mob(STIRGE)
	stirge.setup(data.get_move_ability(), 0, data.create_movement_attributes())
	stirge.place(500, 0, 0.0, 0.0, 1)
	var trace: Array = Helpers.run(stirge, 400)
	for state: Array in trace:
		assert_eq(state[4], 0, "never stands on a foothold")
		assert_between(state[0], float(_space.left), float(_space.right))
	assert_eq(MoveAction.get_action(stirge.move_action), MoveAction.FLY)
	assert_snapshot("physics/mob_flyer_roam", trace)
	assert_snapshot(
		"physics/mob_flyer_state",
		[stirge.fly_destination, stirge.fly_group, stirge.fly_counter],
	)


func test_flyer_chases_near_its_target() -> void:
	var stirge := MobMovementController.new(_space)
	Helpers.seed_mob(stirge)
	var data: MobData = Assets.mob(STIRGE)
	stirge.setup(data.get_move_ability(), 0, data.create_movement_attributes())
	stirge.place(500, 0, 0.0, 0.0, 1)
	var player: PlayerMovementController = Helpers.player_at(_space, 900, _on(129))
	stirge.set_target(player)
	var trace: Array = Helpers.run(stirge, 300)
	assert_eq(stirge.fly_group, -1, "chasing roams no group")
	assert_lt(absf(stirge.x - 900.0), 250.0)
	assert_snapshot("physics/mob_flyer_chase", trace)


func test_flyer_leaves_a_foothold_it_was_placed_on() -> void:
	# A flyer spawns on its spawn foothold; it has to take off even when its point is straight below it, where
	# the AI gives it no input at all (mobs.md 43: flyers pass through footholds).
	var stirge: MobMovementController = Helpers.mob_at(_space, STIRGE, 262, _on(128))
	stirge.fly_destination = Vector2i(262, 415)
	stirge.fly_heading = true
	var trace: Array = Helpers.run(stirge, 100)
	assert_null(stirge.foothold, "took off")
	for state: Array in trace.slice(10):
		assert_eq(state[4], 0, "no longer stands on a foothold")
	assert_gt(stirge.y, 215.0, "sank toward the point below")


func test_hit_knockback_slides_and_stops() -> void:
	var snail: MobMovementController = Helpers.mob_at(_space, BLUE_SNAIL, 262, _on(128))
	snail.path = MovePath.new()
	snail.path.begin(262, 215, 0, 0)
	var push: Array = MobMovementController.HIT_KNOCKBACKS[2]
	snail.knock_back(600, -float(push[0]), float(push[1]))
	# 300 px/s slowed by 20000 / mass 100 = 200 px/s^2 for 0.6 s.
	assert_almost_eq(snail.foothold_speed, -180.0, 0.0001)
	assert_lt(snail.x, 262.0)
	assert_eq(snail.y, 215.0)
	var elements: Array = []
	for element: MovePath.Element in snail.path.elements:
		elements.append(element.to_array())
	assert_eq(elements[0][0], MovePath.KIND_IMPACT)
	assert_snapshot("physics/mob_knockback_path", elements)


func test_push_toward_a_goal_stops_near_it() -> void:
	var snail: MobMovementController = Helpers.mob_at(_space, BLUE_SNAIL, 262, _on(128))
	var push: Array = MobMovementController.HIT_KNOCKBACKS[5]
	snail.knock_back(900, float(push[0]), float(push[1]), 320.0)
	assert_between(snail.x, 300.0, 330.0)
	assert_eq(snail.foothold_speed, 0.0)
	var behind: MobMovementController = Helpers.mob_at(_space, BLUE_SNAIL, 262, _on(128))
	behind.knock_back(300, float(push[0]), float(push[1]), 200.0)
	assert_eq(behind.x, 262.0, "already past the goal: no push")


func test_knockback_stops_at_a_platform_end() -> void:
	var snail: MobMovementController = Helpers.mob_at(_space, BLUE_SNAIL, 1210, _on(152))
	snail.knock_back(900, -600.0, 20000.0)
	assert_eq(snail.x, 1197.0)
	assert_eq(snail.foothold, _on(152))


func test_hold_still_stops_the_mob() -> void:
	var snail: MobMovementController = Helpers.mob_at(_space, BLUE_SNAIL, 262, _on(128))
	snail.foothold_speed = 40.0
	snail.path = MovePath.new()
	snail.path.begin(262, 215, 40, 0)
	snail.hold_still(90)
	assert_eq(snail.foothold_speed, 0.0)
	assert_eq(snail.x, 262.0)
	assert_eq(snail.path.time_ms, 90)


func test_simulated_chunk_is_ready_to_send() -> void:
	var snail: MobMovementController = Helpers.mob_at(_space, BLUE_SNAIL, 262, _on(128))
	snail.begin_chunk(262, 215, 0, 0, MoveAction.make(MoveAction.STAND, false), _on(128))
	snail.simulate_chunk()
	assert_true(snail.path.is_ready_to_send(false))
	assert_eq(snail.path.time_ms, 1080, "12 AI steps of 90 ms reach 1000 ms")
	var elements: Array = []
	for element: MovePath.Element in snail.path.elements:
		elements.append(element.to_array())
	assert_snapshot("physics/mob_walker_chunk", elements)


func test_begin_chunk_resets_the_decisions() -> void:
	var snail: MobMovementController = Helpers.mob_at(_space, BLUE_SNAIL, 262, _on(128))
	var player: PlayerMovementController = Helpers.player_at(_space, 900, _on(129))
	snail.set_target(player)
	Helpers.run(snail, 10)
	snail.begin_chunk(300, 215, 10, 0, MoveAction.make(MoveAction.WALK, false), _on(126))
	assert_null(snail.target)
	assert_eq(snail.direction, 0)
	assert_eq(snail.decision_ticks, 0)
	assert_eq(snail.fly_group, 0)
	assert_eq(snail.path.start_x, 300)
	assert_eq(snail.path.start_vx, 10)


func test_stop_mob_keeps_standing() -> void:
	var dummy: MobMovementController = Helpers.mob_at(_space, 910000, 262, _on(128))
	assert_eq(dummy.move_ability, MobMovementController.MoveAbility.STOP)
	Helpers.run(dummy, 60)
	assert_eq(dummy.x, 262.0)
	assert_eq(MoveAction.get_action(dummy.move_action), MoveAction.STAND)


## The Rush slide's slow-down (combat.md 18): within the stop distance + 100 px of the goal the speed is
## min(max(|v| / 3, distance × 1000 / 30), |v|) with v's sign.
func test_push_speed_eases_near_its_goal() -> void:
	assert_eq(MovementController.PUSH_STOP_MARGIN + MovementController.PUSH_SLOW_ZONE, 110.0)
	assert_eq(MovementController.PUSH_SLOW_STEP_MS, 30.0)
	assert_eq(MovementController.get_push_speed_near_goal(600.0, 110.0), 600.0, "outside the zone")
	assert_eq(MovementController.get_push_speed_near_goal(600.0, 109.0), 600.0, "capped at its own speed")
	assert_almost_eq(MovementController.get_push_speed_near_goal(600.0, 12.0), 400.0, 0.0001)
	assert_almost_eq(MovementController.get_push_speed_near_goal(-600.0, 12.0), -400.0, 0.0001)
	assert_almost_eq(MovementController.get_push_speed_near_goal(-600.0, 3.0), -200.0, 0.0001, "the floor: a third")
	assert_almost_eq(MovementController.get_push_speed_near_goal(90.0, 1.5), 50.0, 0.0001)
	assert_eq(MovementController.get_push_speed_near_goal(0.0, 5.0), 0.0, "a stopped mob stays stopped")


## A full-speed step (about 18 px at 600 px/s) would carry the snail past a goal 50 px away; eased, the step that
## starts inside the zone's inner part is cut to the distance left, so it stops at the goal instead of beyond it.
func test_goal_push_eases_into_the_goal() -> void:
	var snail: MobMovementController = Helpers.mob_at(_space, BLUE_SNAIL, 262, _on(128))
	var push: Array = MobMovementController.HIT_KNOCKBACKS[5]
	snail.knock_back(900, float(push[0]), float(push[1]), 312.0)
	assert_eq(snail.foothold_speed, 0.0)
	assert_between(snail.x, 302.0, 312.0)
