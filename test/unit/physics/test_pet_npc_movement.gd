## PetMovementController following its owner on Henesys (the side the owner
## faces, the 3 s cross-over, jumps, warps, ladders) and NpcMovementController's update rate, stance and range.
## The NPC's wandering generator is private and unseeded, so only rules that
## hold for any roll are pinned for walking NPCs.
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/physics/physics_helpers.gd")

var _henesys: PhysicalSpace
## A house (88001000): shelves, two ladders, gaps (Roam Freely).
var _house: PhysicalSpace
var _house_graph: PetRoamGraph


func before_all() -> void:
	super()
	_henesys = Helpers.space_of(Helpers.HENESYS)
	_house = Helpers.space_of(88001000)
	_house_graph = PetRoamGraph.new(_house)


func _ground(id: int) -> Foothold:
	return _henesys.get_foothold(id)


func _pet_for(pet_owner: PlayerMovementController) -> PetMovementController:
	var pet := PetMovementController.new(_henesys, pet_owner)
	pet.place_by_owner()
	return pet


## Runs owner and pet together; returns the pet's states.
func _run_both(
	pet_owner: PlayerMovementController,
	pet: PetMovementController,
	ticks: int,
	horizontal: int = 0,
	vertical: int = 0,
) -> Array:
	var trace: Array = []
	for tick: int in ticks:
		pet_owner.set_input(horizontal, vertical)
		pet_owner.work(Helpers.TICK_MS)
		pet.work(Helpers.TICK_MS)
		trace.append(Helpers.state_of(pet))
	return trace


func test_pet_starts_on_its_owner() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	var pet: PetMovementController = _pet_for(pet_owner)
	assert_eq(pet.x, 400.0)
	assert_eq(pet.foothold, _ground(150))
	assert_eq(MoveAction.get_action(pet.move_action), MoveAction.STAND)


## The target is 60 px to the side the owner faces; 60 px is inside the start distance, so the pet stays put until
## the target has been still for 3 s, then creeps to within 10 px (pets.md "Movement" 1).
func test_pet_creeps_to_the_side_its_owner_faces_after_3_s() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	var pet: PetMovementController = _pet_for(pet_owner)
	_run_both(pet_owner, pet, 90)
	assert_eq(pet.x, 400.0, "60 px away: no walk yet")
	var trace: Array = _run_both(pet_owner, pet, 90)
	# The owner faces right, so the target is to the right; it creeps to within 10 px and brakes a little past.
	assert_between(pet.x - pet_owner.x, 60.0 - PetMovementController.CREEP_DISTANCE, 70.0)
	assert_eq(MoveAction.get_action(pet.move_action), MoveAction.STAND)
	assert_snapshot("physics/pet_settle_ahead", trace)


## Turning in place moves the target 120 px: the pet walks only until it's within the 100 px stop distance, and
## crosses to the new side after 3 s (the user, live 2026-10-28).
func test_pet_crosses_over_only_after_3_s_when_the_owner_turns() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	var pet: PetMovementController = _pet_for(pet_owner)
	_run_both(pet_owner, pet, 180)
	var settled: float = pet.x
	assert_gt(settled, 440.0)
	# Turn left for a moment (a tap), then stand.
	_run_both(pet_owner, pet, 1, -1)
	var turned_x: float = pet_owner.x
	_run_both(pet_owner, pet, 60)
	assert_gt(pet.x, turned_x, "still on the old side after 1.8 s")
	assert_lt(pet.x, settled, "it closed in to the stop distance")
	_run_both(pet_owner, pet, 150)
	assert_lt(pet.x, turned_x, "crossed to the side the owner faces")


func test_pet_follows_a_walking_owner() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	var pet: PetMovementController = _pet_for(pet_owner)
	var trace: Array = _run_both(pet_owner, pet, 120, 1)
	assert_gt(pet.x, 600.0)
	assert_snapshot("physics/pet_follow_walk", trace)


## Steady speed = the owner's walk × (1 + r) / 2, r = max(1, d / stop distance), uncapped (pets.md "Movement" 1,
## Speed: d 360, stop 100 → r 3.6).
func test_pet_speeds_up_by_distance() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	var pet: PetMovementController = _pet_for(pet_owner)
	pet_owner.place(700, 274, 0.0, 0.0, 0, _henesys.find_foothold_below(700, 270)[0])
	pet.work(Helpers.TICK_MS)
	assert_almost_eq(pet.attributes.walk_speed, pet_owner.attributes.walk_speed * (1.0 + 3.6) / 2.0, 0.000001)


## When the owner stops, the pet stops once and stays stopped: a standing pet restarts only once it's still, so it
## doesn't flicker between walk and stand while it slides (the user, 2026-10-28).
func test_pet_stops_without_flickering() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	var pet: PetMovementController = _pet_for(pet_owner)
	_run_both(pet_owner, pet, 60, 1)
	var trace: Array = _run_both(pet_owner, pet, 40)
	var changes: int = 0
	for index: int in range(1, trace.size()):
		if MoveAction.get_action(trace[index][5]) != MoveAction.get_action(trace[index - 1][5]):
			changes += 1
	assert_lte(changes, 1, "one walk → stand change at most")


func test_pet_warps_when_the_owner_is_far() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	var pet: PetMovementController = _pet_for(pet_owner)
	var warps: Array = [0]
	pet.warped.connect(
		func() -> void:
			warps[0] += 1,
	)
	var far: Foothold = _henesys.find_foothold_below(1500, 300)[0]
	pet_owner.place(1500, far.height_at(1500), 0.0, 0.0, 0, far)
	pet.work(Helpers.TICK_MS)
	assert_eq(warps[0], 1)
	assert_eq(pet.x, 1500.0)
	assert_eq(pet.foothold, far)


## RE 2026-10-28 (pets.md "Movement", Ladders): the grab warps once to the owner's spot, the pet copies the owner,
## and after the owner leaves it shows the jump action on the ladder for 210 ms before it hops off.
func test_pet_climbs_with_its_owner_then_hops_off() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 3398, _ground(173))
	var pet: PetMovementController = _pet_for(pet_owner)
	var warps: Array = [0]
	pet.warped.connect(
		func() -> void:
			warps[0] += 1,
	)
	_run_both(pet_owner, pet, 10, 0, -1)
	assert_eq(warps[0], 1, "one warp on the grab")
	assert_eq(pet.ladder_rope, pet_owner.ladder_rope)
	assert_eq(Vector2(pet.x, pet.y), Vector2(pet_owner.x, pet_owner.y), "on the owner's spot")
	assert_eq(MoveAction.get_action(pet.move_action), MoveAction.LADDER)
	assert_eq(pet.layer, pet_owner.layer, "in the owner's layer, drawn with it")
	var trace: Array = _run_both(pet_owner, pet, 60, 0, -1)
	assert_null(pet.ladder_rope)
	assert_snapshot("physics/pet_ladder", trace)


func test_pet_walks_to_a_drop_with_auto_move() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	var pet: PetMovementController = _pet_for(pet_owner)
	pet.drop_x = 300.0
	_run_both(pet_owner, pet, 60)
	assert_between(pet.x, 300.0 - 20.0, 300.0 + 20.0)


## An owner level or below on another platform: inside that platform's x-range the pet down-jumps to it.
func test_pet_down_jumps_to_an_owner_below() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 100, _ground(137))
	var pet := PetMovementController.new(_henesys, pet_owner)
	pet.place(0, 218, 0.0, 0.0, 0, _ground(244))
	var trace: Array = _run_both(pet_owner, pet, 60)
	assert_not_null(pet.foothold)
	assert_eq(pet.foothold.group, pet_owner.foothold.group, "on the owner's platform")
	assert_snapshot("physics/pet_down_jump", trace)


## An owner above on another platform: the pet jumps up (on its owner's jump).
func test_pet_jumps_toward_an_owner_above() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 0, _ground(244))
	var pet := PetMovementController.new(_henesys, pet_owner)
	pet.place(100, 274, 0.0, 0.0, 0, _henesys.find_foothold_below(100, 270)[0])
	var trace: Array = _run_both(pet_owner, pet, 60)
	var lowest_y: float = trace.map(
		func(state: Array) -> float:
			return state[1],
	).min()
	assert_lt(lowest_y, 274.0 - 20.0, "it jumped")
	assert_snapshot("physics/pet_jump_up", trace)


func test_still_npc_never_updates() -> void:
	var npc := NpcMovementController.new(_henesys)
	npc.setup(false, 0, 400)
	npc.place(112, 274, 0.0, 0.0, 0, _ground(142))
	assert_eq(npc.prepare_update(30), 0)
	Helpers.run(npc, 200)
	assert_eq(npc.x, 112.0)
	assert_eq(MoveAction.get_action(npc.move_action), MoveAction.STAND)


func test_walking_npc_updates_every_third_tick() -> void:
	var npc := NpcMovementController.new(_henesys)
	npc.setup(true, 0, 400)
	var updates: Array[int] = []
	for tick: int in 9:
		updates.append(npc.prepare_update(30))
	assert_eq(updates, [0, 0, 90, 0, 0, 90, 0, 0, 90] as Array[int])


func test_walking_npc_stays_in_its_range() -> void:
	var npc := NpcMovementController.new(_henesys)
	npc.setup(true, 50, 250)
	npc.place(112, 274, 0.0, 0.0, 0, _ground(142))
	assert_eq([npc.left, npc.right], [50, 250])
	for tick: int in 2000:
		npc.work(Helpers.TICK_MS)
		assert_between(npc.x, 50.0, 250.0)
		if tick % 97 == 0:
			var action: int = MoveAction.get_action(npc.move_action)
			assert_true(action == MoveAction.WALK or action == MoveAction.STAND)


## With its generator seeded (NpcMovementController.random, 62f6be3) the idle
## and stroll decisions are repeatable: the trace is pinned. Seed 5 strolls to
## both ends of its 50..250 range within 12 s.
func test_seeded_npc_stroll_trace() -> void:
	var traces: Array = []
	for run: int in 2:
		var npc := NpcMovementController.new(_henesys)
		npc.random.seed = 5
		npc.setup(true, 50, 250)
		npc.place(112, 274, 0.0, 0.0, 0, _ground(142))
		traces.append(Helpers.run(npc, 400))
	assert_eq(traces[1], traces[0], "the same seed gives the same stroll")
	var xs: Array = traces[0].map(
		func(state: Array) -> float:
			return state[0],
	)
	assert_eq([xs.min(), xs.max()], [50.0, 250.0], "it reaches both ends of its range")
	assert_snapshot("physics/npc_stroll_seed_5", traces[0])


func test_walking_npc_chunk_runs_until_ready() -> void:
	var npc := NpcMovementController.new(_henesys)
	npc.setup(true, 50, 250)
	npc.place(112, 274, 0.0, 0.0, 0, _ground(142))
	npc.path = MovePath.new()
	npc.path.begin(112, 274, 0, 0)
	npc.simulate_chunk()
	assert_lte(npc.path.time_ms, NpcMovementController.MAX_CHUNK_TICKS * 30)
	assert_true(npc.path.time_ms >= MovePath.FLUSH_MS or npc.path.time_ms == 0)


## The house's platform (by one of its footholds' ids; 88001000: 1 the ground, 29 the low shelf, 30 the ladder's
## top, 32 the right shelf, 27 the top of the second ladder).
func _house_platform(foothold_id: int) -> int:
	return _house_graph.get_platform_index(_house.get_foothold(foothold_id))


## A roaming pet in the house with its owner on the ground at [param owner_x], one tick run (the graph built).
func _house_pet(owner_x: int = 0, seed_value: int = 7) -> PetMovementController:
	var ground: Foothold = _house.find_foothold_below(owner_x, 100)[0]
	var pet_owner: PlayerMovementController = Helpers.player_at(_house, owner_x, ground)
	var pet := PetMovementController.new(_house, pet_owner)
	pet.place_by_owner()
	pet.random.seed = seed_value
	pet.roaming = true
	pet.work(Helpers.TICK_MS)
	return pet


## Sends the roaming pet to [param at] on platform [param platform] (step 2, as if just picked).
func _roam_to(pet: PetMovementController, platform: int, at: int) -> void:
	pet.reset_roam()
	pet.roam_step = PetMovementController.RoamStep.MOVE
	pet.roam_target_platform = platform
	pet.roam_target_x = at


## Runs the pet until it reaches its target's rest (or [param ticks] run out); returns whether it climbed a ladder.
func _run_to_rest(pet: PetMovementController, ticks: int) -> bool:
	var climbed: bool = false
	for tick: int in ticks:
		pet.work(Helpers.TICK_MS)
		climbed = climbed or pet.ladder_rope != null
		if pet.roam_step == PetMovementController.RoamStep.REST:
			break
	return climbed


## Platforms are joined by jumps up (≤ 60 px), down-jumps, walk-offs, side jumps over gaps (≤ 60 px) and ladders with
## an upper foothold (pets.md "House roaming" 3–4); the route takes the first link of the fewest-links path.
func test_the_house_graph_links_its_platforms() -> void:
	var ground: int = _house_platform(1)
	var shelf: int = _house_platform(29)
	var upper: int = _house_platform(30)
	var right: int = _house_platform(32)
	var top: int = _house_platform(27)
	var types: Dictionary = { }
	for platform: PetRoamGraph.Platform in _house_graph.platforms:
		for link: PetRoamGraph.Link in platform.links:
			types[link.type] = true
	assert_eq(types.size(), 6, "every link type occurs")
	var first: PetRoamGraph.Link = _house_graph.find_first_link(ground, shelf)
	assert_eq(first.type, PetRoamGraph.LinkType.JUMP, "the ground jumps 20 px up to the shelf")
	assert_eq(_house_graph.find_first_link(shelf, upper).type, PetRoamGraph.LinkType.LADDER_UP)
	assert_eq(_house_graph.find_first_link(upper, shelf).type, PetRoamGraph.LinkType.FALL_DOWN)
	assert_eq(_house_graph.find_first_link(upper, right).type, PetRoamGraph.LinkType.JUMP_ACROSS)
	assert_eq(_house_graph.find_first_link(right, top).type, PetRoamGraph.LinkType.LADDER_UP)
	assert_eq(_house_graph.find_first_link(ground, top), first, "the route's first link")
	assert_null(_house_graph.find_first_link(ground, ground))
	assert_eq(_house_graph.get_reachable(ground).size(), _house_graph.platforms.size(), "the whole house is reachable")


## The pet crosses platforms by the links: a jump up, the ladder, a side jump across the gap and the second ladder
## to the top shelf, arriving within 4 px.
func test_a_roaming_pet_paths_across_platforms() -> void:
	var pet: PetMovementController = _house_pet(0)
	var top: int = _house_platform(27)
	_roam_to(pet, top, 330)
	var climbed: bool = _run_to_rest(pet, 600)
	assert_eq(pet.roam_step, PetMovementController.RoamStep.REST, "arrived")
	assert_true(climbed, "it took the ladders")
	assert_eq(_house_graph.get_platform_index(pet.foothold), top)
	assert_lte(absf(pet.x - 330.0), PetMovementController.ROAM_ARRIVE_DIST + 1.0)


## Down again: off the top shelf to the ground.
func test_a_roaming_pet_comes_down_by_its_links() -> void:
	var pet: PetMovementController = _house_pet(0)
	var top: int = _house_platform(27)
	_roam_to(pet, top, 330)
	_run_to_rest(pet, 600)
	var ground: int = _house_platform(1)
	_roam_to(pet, ground, -500)
	_run_to_rest(pet, 600)
	assert_eq(pet.roam_step, PetMovementController.RoamStep.REST, "arrived")
	assert_eq(_house_graph.get_platform_index(pet.foothold), ground)


## A target that can't be reached in 20 s is given up (the move step's timeout): the tree starts again.
func test_a_roam_move_times_out() -> void:
	var pet: PetMovementController = _house_pet(0)
	_roam_to(pet, _house_platform(1), 2000)
	var ticks: int = ceili(float(PetMovementController.ROAM_MOVE_TIMEOUT_MS) / Helpers.TICK_MS)
	for tick: int in ticks - 1:
		pet.work(Helpers.TICK_MS)
	assert_eq(pet.roam_step, PetMovementController.RoamStep.MOVE, "still trying")
	pet.work(Helpers.TICK_MS)
	assert_eq(pet.roam_step, PetMovementController.RoamStep.PICK, "gave up")


## The owner target is 10 % (hungry 60 %): x within the owner's ± 80 on the owner's platform, inside its edge
## margins. A random target is a reachable platform's x inside its margins, never within 40 px on the pet's own
## platform; hungry, within 150 px in a straight line.
func test_roam_targets_follow_the_rules() -> void:
	for hungry: bool in [false, true]:
		var pet: PetMovementController = _house_pet(0, 11)
		pet.hungry = hungry
		var own: int = _house_graph.get_platform_index(pet.foothold)
		var owner_picks: int = 0
		var platforms: Dictionary = { }
		for pick: int in 1000:
			pet.reset_roam()
			assert_eq(pet._roam_pick(), PetMovementController.RoamResult.SUCCESS)
			var platform: PetRoamGraph.Platform = _house_graph.platforms[pet.roam_target_platform]
			assert_between(
				pet.roam_target_x,
				platform.min_x + PetMovementController.ROAM_EDGE_MARGIN,
				platform.max_x - PetMovementController.ROAM_EDGE_MARGIN,
			)
			if pet.roam_to_owner:
				owner_picks += 1
				assert_eq(pet.roam_target_platform, own, "the owner's platform")
				assert_lte(
					absf(pet.roam_target_x - pet.followed.x),
					float(PetMovementController.ROAM_OWNER_TARGET_RANGE),
				)
				continue
			platforms[pet.roam_target_platform] = true
			if pet.roam_target_platform == own and not hungry:
				assert_gte(absf(pet.roam_target_x - pet.x), float(PetMovementController.ROAM_MIN_TARGET_DIST))
			if hungry:
				var spot := Vector2(pet.roam_target_x, platform.height_at(pet.roam_target_x))
				# (+ 1: the fallback spot is measured from the pet's whole-pixel x.)
				var reach: float = PetMovementController.ROAM_HUNGRY_MAX_TARGET_DIST + 1.0
				assert_lte(spot.distance_to(Vector2(pet.x, pet.y)), reach)
		if hungry:
			assert_between(owner_picks, 540, 660, "60 % hungry")
		else:
			assert_between(owner_picks, 70, 130, "10 %")
			assert_gt(platforms.size(), 5, "targets all over the house")


## An owner on a platform the pet can't reach is never the target (88000000's top shelf has no way up).
func test_an_unreachable_owner_is_not_a_target() -> void:
	var room: PhysicalSpace = Helpers.space_of(88000000)
	var graph := PetRoamGraph.new(room)
	var floor_fh: Foothold = room.find_foothold_below(0, 200)[0]
	var shelf: Foothold = room.find_foothold_below(0, -200)[0]
	var pet_owner: PlayerMovementController = Helpers.player_at(room, 0, shelf)
	var pet := PetMovementController.new(room, pet_owner)
	pet.place(0, floor_fh.height_at(0), 0.0, 0.0, 0, floor_fh)
	pet.random.seed = 3
	pet.roaming = true
	pet.hungry = true
	pet.work(Helpers.TICK_MS)
	assert_false(graph.get_platform_index(shelf) in graph.get_reachable(graph.get_platform_index(floor_fh)))
	for pick: int in 200:
		pet.reset_roam()
		pet._roam_pick()
		assert_false(pet.roam_to_owner)
		assert_ne(pet.roam_target_platform, graph.get_platform_index(shelf))


## The rest: idle 1–3 s (weight 70) or 2–4 hops (weight 30; hungry 3), each next hop 300 ms after the landing.
func test_roam_rest_choices() -> void:
	for hungry: bool in [false, true]:
		var pet: PetMovementController = _house_pet(0, 5)
		pet.hungry = hungry
		var hops: int = 0
		for rest: int in 1000:
			pet.roam_rest = PetMovementController.RoamRest.NONE
			pet._roam_rest(0)
			if pet.roam_rest == PetMovementController.RoamRest.HOP:
				hops += 1
				assert_between(pet._roam_hops, PetMovementController.ROAM_HOP_MIN_COUNT - 1, 3, "the first hop at once")
			else:
				assert_between(
					pet._roam_wait_ms,
					PetMovementController.ROAM_IDLE_MIN_MS,
					PetMovementController.ROAM_IDLE_MAX_MS,
				)
		if hungry:
			assert_between(hops, 15, 70, "3 / 73")
		else:
			assert_between(hops, 250, 350, "30 / 100")


## Hopping in place: the hops land where they started, each next one at least 300 ms after the landing.
func test_roam_hops_wait_after_each_landing() -> void:
	var pet: PetMovementController = _house_pet(0, 5)
	var ground: Foothold = pet.followed.foothold
	pet.place(0, ground.height_at(0), 0.0, 0.0, 0, ground)
	pet.reset_roam()
	pet.roam_step = PetMovementController.RoamStep.REST
	pet.roam_rest = PetMovementController.RoamRest.HOP
	pet.set(&"_roam_hops", 3)
	pet.set(&"_roam_wait_ms", 0)
	var start_x: float = pet.x
	var jumps: Array[int] = []
	var landings: Array[int] = []
	var airborne: bool = false
	for tick: int in 200:
		pet.work(Helpers.TICK_MS)
		if pet.foothold == null and not airborne:
			jumps.append(tick)
		elif pet.foothold != null and airborne:
			landings.append(tick)
		airborne = pet.foothold == null
		if pet.roam_step != PetMovementController.RoamStep.REST:
			break
	assert_eq(jumps.size(), 3)
	assert_eq(pet.roam_step, PetMovementController.RoamStep.PICK, "done after the last landing")
	for index: int in range(1, jumps.size()):
		assert_gte((jumps[index] - landings[index - 1]) * Helpers.TICK_MS, PetMovementController.ROAM_HOP_INTERVAL_MS)
	assert_almost_eq(pet.x, start_x, 1.0, "in place")


## No owner-distance warp while roaming: only 5 s in the air (no foothold, no ladder) puts the pet back at its owner,
## and not while the owner is on a ladder.
func test_a_roaming_pet_warps_only_after_5_s_in_the_air() -> void:
	var pet: PetMovementController = _house_pet(700)
	var warps: Array = [0]
	pet.warped.connect(
		func() -> void:
			warps[0] += 1,
	)
	var far: Foothold = _house.find_foothold_below(-600, 100)[0]
	pet.place(-600, far.height_at(-600), 0.0, 0.0, 0, far)
	for tick: int in 400:
		pet.work(Helpers.TICK_MS)
	assert_eq(warps[0], 0, "1300 px from its owner for 12 s: no warp")
	# Below every floor it falls for good.
	var owner_movement: PlayerMovementController = pet.followed
	var ladder: LadderRopeData = _house.ladder_ropes[0]
	owner_movement.call(&"_grab", ladder, ladder.y2 - 10)
	pet.place(-600, 2000, 0.0, 0.0, 0, null)
	var air_ticks: int = ceili(float(PetMovementController.AIR_WARP_MS) / Helpers.TICK_MS)
	for tick: int in air_ticks + 10:
		pet.work(Helpers.TICK_MS)
	assert_eq(warps[0], 0, "the owner is on a ladder")
	var ground: Foothold = _house.find_foothold_below(700, 100)[0]
	owner_movement.place(700, ground.height_at(700), 0.0, 0.0, 0, ground)
	pet.work(Helpers.TICK_MS)
	assert_eq(warps[0], 1, "off the ladder: put back")
	assert_eq(Vector2(pet.x, pet.y), Vector2(owner_movement.x, owner_movement.y))
	assert_eq(pet.roam_step, PetMovementController.RoamStep.PICK, "the roam starts over")


## Decoration mode pauses the roam: no input, the pet stands still.
func test_decorating_pauses_the_roam() -> void:
	var pet: PetMovementController = _house_pet(0)
	_roam_to(pet, _house_platform(1), -500)
	pet.roam_paused = true
	_run_n(pet, 40)
	var still_x: float = pet.x
	_run_n(pet, 60)
	assert_eq(pet.x, still_x)
	assert_eq(pet.input_x, 0)
	assert_eq(MoveAction.get_action(pet.move_action), MoveAction.STAND)
	pet.roam_paused = false
	_run_n(pet, 30)
	assert_lt(pet.x, still_x, "on its way again")


## Switching off (leaving the house, another pet setting) resets the roam and the pet follows its owner again;
## switching back on starts a fresh roam.
func test_switching_roaming_resets_it() -> void:
	var pet: PetMovementController = _house_pet(0)
	_roam_to(pet, _house_platform(27), 330)
	_run_n(pet, 60)
	assert_eq(pet.roam_step, PetMovementController.RoamStep.MOVE)
	pet.roaming = false
	pet.work(Helpers.TICK_MS)
	assert_eq(pet.roam_step, PetMovementController.RoamStep.PICK)
	assert_eq(pet.roam_target_platform, -1)
	var pet_owner: PlayerMovementController = pet.followed
	for tick: int in 300:
		pet_owner.work(Helpers.TICK_MS)
		pet.work(Helpers.TICK_MS)
	assert_lt(absf(pet.x - pet_owner.x), 200.0, "back by its owner")
	assert_eq(_house_graph.get_platform_index(pet.foothold), _house_graph.get_platform_index(pet_owner.foothold))
	pet.roaming = true
	pet.roam_step = PetMovementController.RoamStep.REST
	pet.work(Helpers.TICK_MS)
	assert_ne(pet.roam_step, PetMovementController.RoamStep.REST, "a fresh roam")


func _run_n(pet: PetMovementController, ticks: int) -> void:
	for tick: int in ticks:
		pet.work(Helpers.TICK_MS)
