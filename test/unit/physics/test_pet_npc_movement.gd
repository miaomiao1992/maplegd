## PetMovementController following its owner on Henesys (behind distance,
## warps, ladders) and NpcMovementController's update rate, stance and range.
## The NPC's wandering generator is private and unseeded, so only rules that
## hold for any roll are pinned for walking NPCs.
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/physics/physics_helpers.gd")

var _henesys: PhysicalSpace


func before_all() -> void:
	super()
	_henesys = Helpers.space_of(Helpers.HENESYS)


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


func test_pet_walks_to_60_px_behind_its_owner() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	var pet: PetMovementController = _pet_for(pet_owner)
	var trace: Array = _run_both(pet_owner, pet, 60)
	# The owner faces right, so "behind" is to the left.
	assert_lt(pet.x, 400.0)
	# It stops steering within NEAR of the spot, then brakes a little past.
	assert_between(pet_owner.x - pet.x, 60.0 - PetMovementController.NEAR, 70.0)
	assert_eq(MoveAction.get_action(pet.move_action), MoveAction.STAND)
	assert_snapshot("physics/pet_settle_behind", trace)


func test_pet_follows_a_walking_owner() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	var pet: PetMovementController = _pet_for(pet_owner)
	var trace: Array = _run_both(pet_owner, pet, 120, 1)
	assert_gt(pet.x, 600.0)
	assert_lt(pet.x, pet_owner.x)
	assert_snapshot("physics/pet_follow_walk", trace)


func test_pet_speeds_up_by_distance_up_to_double() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	var pet: PetMovementController = _pet_for(pet_owner)
	pet_owner.place(700, 274, 0.0, 0.0, 0, _henesys.find_foothold_below(700, 270)[0])
	pet.work(Helpers.TICK_MS)
	assert_almost_eq(
		pet.attributes.walk_speed,
		pet_owner.attributes.walk_speed * PetMovementController.MAX_SPEED_RATIO,
		0.000001,
	)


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


func test_pet_climbs_with_its_owner_then_hops_off() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 3398, _ground(173))
	var pet: PetMovementController = _pet_for(pet_owner)
	_run_both(pet_owner, pet, 10, 0, -1)
	assert_eq(pet.ladder_rope, pet_owner.ladder_rope)
	assert_eq(pet.y, pet_owner.y)
	assert_eq(MoveAction.get_action(pet.move_action), MoveAction.LADDER)
	var trace: Array = _run_both(pet_owner, pet, 60, 0, -1)
	assert_null(pet.ladder_rope)
	assert_snapshot("physics/pet_ladder", trace)


func test_pet_walks_to_a_drop_with_auto_move() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	var pet: PetMovementController = _pet_for(pet_owner)
	pet.drop_x = 300.0
	_run_both(pet_owner, pet, 60)
	assert_between(pet.x, 300.0 - PetMovementController.NEAR, 300.0 + PetMovementController.NEAR)


## A pet never walks off a ledge, its braking slide included (pets.md
## "Movement" 1; code review B15): the slide stops at the end of the
## foothold chain.
func test_pet_braking_stops_at_a_ledge() -> void:
	# Owner on the ground right of platform 244's end; the pet on the platform.
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 100, _ground(137))
	var pet := PetMovementController.new(_henesys, pet_owner)
	pet.place(0, 218, 0.0, 0.0, 0, _ground(244))
	var trace: Array = _run_both(pet_owner, pet, 60)
	assert_eq(trace[5][4], 244)
	assert_eq(pet.foothold, _ground(244), "stayed on its platform")
	var platform: Foothold = _ground(244)
	assert_between(
		pet.x,
		float(mini(platform.x1, platform.x2)),
		float(maxi(platform.x1, platform.x2)),
	)
	assert_snapshot("physics/pet_ledge_stop", trace)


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
