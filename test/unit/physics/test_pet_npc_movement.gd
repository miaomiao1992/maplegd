## PetMovementController following its owner on Henesys (the side the owner
## faces, the 3 s cross-over, jumps, warps, ladders) and NpcMovementController's update rate, stance and range.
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


## Roam Freely (a house's PET BEHAVIOR): the pet leaves its standing owner and wanders its platform, resting
## (idle or jumping in place) between targets, never off its ledges.
func test_a_roaming_pet_wanders_away_from_a_still_owner() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	var pet: PetMovementController = _pet_for(pet_owner)
	pet.roaming = true
	pet.random.seed = 7
	var run: Vector2 = PetMovementController._get_run_range(_ground(150))
	var farthest: float = 0.0
	var states: Dictionary = { }
	for tick: int in 1000:
		pet_owner.work(Helpers.TICK_MS)
		pet.work(Helpers.TICK_MS)
		farthest = maxf(farthest, absf(pet.x - pet_owner.x))
		states[pet.roam_state] = true
		if pet.foothold != null:
			assert_eq(
				PetMovementController._get_run_start(pet.foothold),
				PetMovementController._get_run_start(_ground(150)),
				"stays on its platform",
			)
			assert_between(pet.x, run.x, run.y)
	assert_gt(farthest, 100.0, "it wandered off (following stops within 100 px)")
	assert_true(states.has(PetMovementController.RoamState.WALK), "walked")
	assert_true(states.has(PetMovementController.RoamState.IDLE), "idled")


## A roaming pet comes back by a warp once its owner has been over 1000 px away for 5 s (follow/maxDist, graceTime),
## not at once like a following pet.
func test_a_roaming_pet_is_called_back_after_the_grace_time() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	var pet: PetMovementController = _pet_for(pet_owner)
	pet.roaming = true
	pet.random.seed = 7
	var warps: Array = [0]
	pet.warped.connect(
		func() -> void:
			warps[0] += 1,
	)
	# Far enough that walking toward the owner can't bring the pet within 1000 px in 5 s.
	var far: Foothold = _ground(173)
	pet_owner.place(3398, far.height_at(3398), 0.0, 0.0, 0, far)
	var grace_ticks: int = ceili(float(PetMovementController.ROAM_FOLLOW_GRACE_MS) / Helpers.TICK_MS)
	for tick: int in grace_ticks - 1:
		pet.work(Helpers.TICK_MS)
	assert_eq(warps[0], 0, "still roaming")
	for tick: int in 2:
		pet.work(Helpers.TICK_MS)
	assert_eq(warps[0], 1)
	assert_eq(pet.x, 3398.0)


## Leaving a Roam Freely house (roaming off) makes it a following pet again.
func test_a_pet_follows_again_once_roaming_ends() -> void:
	var pet_owner: PlayerMovementController = Helpers.player_at(_henesys, 400, _ground(150))
	var pet: PetMovementController = _pet_for(pet_owner)
	pet.roaming = true
	pet.random.seed = 7
	_run_both(pet_owner, pet, 300)
	pet.roaming = false
	_run_both(pet_owner, pet, 120, 1)
	assert_eq(pet.roam_state, PetMovementController.RoamState.PICK)
	assert_lt(absf(pet.x - pet_owner.x), 200.0, "back by its owner")
