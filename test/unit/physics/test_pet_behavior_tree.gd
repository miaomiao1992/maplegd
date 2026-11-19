## The house pets' behavior tree (decomp/spec/pets.md "House roaming" 10–14): the build's clamps and limits, each
## node type and condition variable on small trees, the target picks' limits, and the converted live tree's values
## and a seeded run of it.
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/physics/physics_helpers.gd")
const HOUSE: int = 88001000
const RUNNING: int = PetBehaviorTree.Result.RUNNING
const SUCCESS: int = PetBehaviorTree.Result.SUCCESS
const FAILURE: int = PetBehaviorTree.Result.FAILURE
## An idle that never ends within a test.
const LONG_MS: int = 600000

var _house: PhysicalSpace
var _house_graph: PetRoamGraph


func before_all() -> void:
	super()
	_house = Helpers.space_of(HOUSE)
	_house_graph = PetRoamGraph.new(_house)


## A node in [member PetBehaviorData.root]'s format.
func _node(type: int, args: Array = [], children: Array = [], weight: int = -1) -> Dictionary:
	var node: Dictionary = { "type": type }
	if not args.is_empty():
		var given: Dictionary = { }
		for index: int in args.size():
			given[index] = args[index]
		node["args"] = given
	if not children.is_empty():
		node["children"] = children
	if weight >= 0:
		node["weight"] = weight
	return node


func _sequence(children: Array) -> Dictionary:
	return _node(PetBehaviorTree.Type.SEQUENCE, [], children)


func _selector(children: Array, weight: int = -1) -> Dictionary:
	return _node(PetBehaviorTree.Type.SELECTOR, [], children, weight)


func _idle(min_ms: int, max_ms: int, weight: int = -1) -> Dictionary:
	return _node(PetBehaviorTree.Type.IDLE, [min_ms, max_ms], [], weight)


## A leaf that succeeds at once.
func _done() -> Dictionary:
	return _idle(0, 0)


## A leaf that keeps running.
func _busy(weight: int = -1) -> Dictionary:
	return _idle(LONG_MS, LONG_MS, weight)


## A node that fails at once (no pet has a fullness under 0).
func _failing() -> Dictionary:
	return _condition(PetBehaviorTree.Variable.FULLNESS, PetBehaviorTree.Operator.LESS, 0, 0, _done())


func _condition(variable: int, operator: int, value: int, recheck: int, child: Dictionary) -> Dictionary:
	return _node(PetBehaviorTree.Type.CONDITION, [variable, operator, value, recheck], [child])


func _build(root: Dictionary) -> PetBehaviorTree:
	return PetBehaviorTree.build_root(root)


## A pet standing in the house on the ground at [param at], its owner at [param owner_x].
func _pet(at: int = 0, owner_x: int = 0, seed_value: int = 7) -> PetMovementController:
	var owner_ground: Foothold = _house.find_foothold_below(owner_x, 100)[0]
	var pet_owner: PlayerMovementController = Helpers.player_at(_house, owner_x, owner_ground)
	var pet := PetMovementController.new(_house, pet_owner)
	var ground: Foothold = _house.find_foothold_below(at, 100)[0]
	pet.place(at, ground.height_at(at), 0.0, 0.0, 0, ground)
	pet.random.seed = seed_value
	pet.roam_graph = _house_graph
	return pet


## A roaming pet running the tree of [param root].
func _roaming_pet(root: Dictionary, seed_value: int = 7) -> PetMovementController:
	var pet: PetMovementController = _pet(0, 0, seed_value)
	pet.roam_tree = _build(root)
	pet.roaming = true
	return pet


func _platform(foothold_id: int) -> int:
	return _house_graph.get_platform_index(_house.get_foothold(foothold_id))


func test_the_build_clamps_arguments_and_weights() -> void:
	var types := PetBehaviorTree.Type
	var tree: PetBehaviorTree = _build(
		_node(
			types.WEIGHTED_RANDOM,
			[],
			[
				_node(types.TIMEOUT, [5], [_node(types.MOVE_TO_TARGET, [0])], 20000),
				_node(types.CHANCE, [250], [_node(types.SWAY_HOP, [-3, 500, 700000, 1])], -5),
				_node(types.IDLE),
			],
		),
	)
	assert_not_null(tree)
	assert_false(tree.is_default)
	var timeout: PetBehaviorTree.BehaviorNode = tree.root.children[0]
	assert_eq(timeout.args[0], 1000, "a timeout is at least 1000 ms")
	assert_eq(timeout.weight, PetBehaviorTree.MAX_WEIGHT)
	assert_eq(timeout.children[0].args[0], 1, "an arrive distance is at least 1")
	var chance: PetBehaviorTree.BehaviorNode = tree.root.children[1]
	assert_eq(chance.args[0], 100)
	assert_eq(chance.weight, 0)
	assert_eq(chance.children[0].args, [0, 100, 600000, 16] as Array[int])
	assert_eq(tree.root.children[2].args, [0, 0, 0, 0] as Array[int], "missing arguments read 0")
	assert_eq(tree.root.children[2].weight, 0, "a missing weight is 0")


func test_an_invalid_tree_fails_to_build() -> void:
	var types := PetBehaviorTree.Type
	assert_null(_build({ }), "no type")
	assert_null(_build(_node(12)), "an unknown type")
	assert_null(_build(_sequence([])), "a sequence needs a child")
	assert_null(_build(_node(types.TIMEOUT, [1000], [_done(), _done()])), "a timeout takes one child")
	assert_null(_build(_node(types.IDLE, [0, 0], [_done()])), "a leaf takes none")
	assert_null(_build(_sequence([_done(), _node(types.CHANCE, [50])])), "one bad node drops the whole tree")
	var many: Array = []
	for index: int in PetBehaviorTree.MAX_CHILDREN:
		many.append(_done())
	assert_not_null(_build(_sequence(many)), "32 children are fine")
	many.append(_done())
	assert_null(_build(_sequence(many)), "33 are not")
	var deep: Dictionary = _done()
	for level: int in PetBehaviorTree.MAX_DEPTH - 1:
		deep = _sequence([deep])
	assert_not_null(_build(deep), "16 levels are fine")
	assert_null(_build(_sequence([deep])), "17 are not")
	var wide: Array = []
	for group: int in 8:
		wide.append(_sequence(many.slice(0, 31)))
	assert_not_null(_build(_sequence(wide.slice(0, 7))), "225 nodes are fine")
	assert_null(_build(_sequence(wide)), "257 nodes are not")


## Missing or invalid data runs the client's built-in tree: Sequence[ PickRandom(15, 40, 150, 0),
## Timeout 20000 [ Move 4 ], Idle(3000, 8000) ].
func test_bad_data_runs_the_default_tree() -> void:
	var types := PetBehaviorTree.Type
	var data := PetBehaviorData.new()
	data.root = _node(99)
	for tree: PetBehaviorTree in [PetBehaviorTree.build(null), PetBehaviorTree.build(data)]:
		assert_true(tree.is_default)
		assert_eq(tree.root.type, types.SEQUENCE)
		assert_eq(tree.root.children.size(), 3)
		assert_eq(tree.root.children[0].type, types.PICK_RANDOM_TARGET)
		assert_eq(tree.root.children[0].args, [15, 40, 150, 0] as Array[int])
		assert_eq(tree.root.children[1].type, types.TIMEOUT)
		assert_eq(tree.root.children[1].args[0], 20000)
		assert_eq(tree.root.children[1].children[0].type, types.MOVE_TO_TARGET)
		assert_eq(tree.root.children[1].children[0].args[0], 4)
		assert_eq(tree.root.children[2].args, [3000, 8000, 0, 0] as Array[int])


## A sequence moves on through successes in one tick, stays on a running child, and a failure starts it over.
func test_sequence() -> void:
	var pet: PetMovementController = _pet()
	assert_eq(_build(_sequence([_done(), _done()])).tick(pet, 0), SUCCESS)
	assert_eq(_build(_sequence([_done(), _failing(), _busy()])).tick(pet, 0), FAILURE)
	var tree: PetBehaviorTree = _build(_sequence([_done(), _idle(100, 100), _busy()]))
	assert_eq(tree.tick(pet, 0), RUNNING)
	assert_eq(tree.root.current, 1, "past the first child, on the idle")
	assert_eq(tree.tick(pet, 99), RUNNING)
	assert_eq(tree.root.current, 1)
	assert_eq(tree.tick(pet, 100), RUNNING)
	assert_eq(tree.root.current, 2, "the idle ended: on to the next in the same tick")
	assert_eq(tree.last_leaf, tree.root.children[2])
	# A failing child resets it: the next tick starts at child 0.
	var restarting: PetBehaviorTree = _build(
		_sequence(
			[
				_idle(50, 50),
				_condition(PetBehaviorTree.Variable.FULLNESS, PetBehaviorTree.Operator.GREATER, 50, 1, _busy()),
			],
		),
	)
	assert_eq(restarting.tick(pet, 0), RUNNING)
	assert_eq(restarting.tick(pet, 50), RUNNING)
	assert_eq(restarting.root.current, 1)
	pet.fullness = 10
	assert_eq(restarting.tick(pet, 60), FAILURE)
	assert_eq(restarting.root.current, -1, "reset")
	assert_eq(restarting.tick(pet, 70), RUNNING)
	assert_eq(restarting.last_leaf, restarting.root.children[0], "at the first child again")


## A selector uses the first child that doesn't fail, starting at child 0 on every tick: an earlier child that stops
## failing takes over and the child that was running is reset.
func test_selector() -> void:
	var pet: PetMovementController = _pet()
	assert_eq(_build(_selector([_failing(), _done()])).tick(pet, 0), SUCCESS)
	assert_eq(_build(_selector([_failing(), _failing()])).tick(pet, 0), FAILURE)
	var hungry: Dictionary = _condition(
		PetBehaviorTree.Variable.FULLNESS,
		PetBehaviorTree.Operator.LESS_OR_EQUAL,
		30,
		0,
		_busy(),
	)
	var tree: PetBehaviorTree = _build(_selector([hungry, _idle(1000, 1000)]))
	var rest: PetBehaviorTree.BehaviorNode = tree.root.children[1]
	assert_eq(tree.tick(pet, 0), RUNNING)
	assert_eq(tree.root.current, 1, "not hungry: the second child")
	assert_eq(rest.stamp_ms, 1000)
	pet.fullness = 30
	assert_eq(tree.tick(pet, 500), RUNNING)
	assert_eq(tree.root.current, 0, "hungry now: the first child takes over")
	assert_eq(rest.stamp_ms, -1, "the rest that was running is reset")
	assert_eq(tree.last_leaf, tree.root.children[0].children[0])


## A weighted random picks by weight once and stays with its pick until it ends; no weight at all is a success.
func test_weighted_random() -> void:
	var types := PetBehaviorTree.Type
	var pet: PetMovementController = _pet()
	assert_eq(_build(_node(types.WEIGHTED_RANDOM, [], [_busy(0), _busy()])).tick(pet, 0), SUCCESS, "total weight 0")
	var tree: PetBehaviorTree = _build(_node(types.WEIGHTED_RANDOM, [], [_busy(30), _busy(10), _busy(0)]))
	var picks: Array[int] = [0, 0, 0]
	for round_index: int in 2000:
		tree.reset()
		assert_eq(tree.tick(pet, 0), RUNNING)
		var picked: int = tree.root.current
		picks[picked] += 1
		for again: int in 3:
			tree.tick(pet, 30 * (again + 1))
			assert_eq(tree.root.current, picked, "the pick is kept")
	assert_between(picks[0], 1400, 1600, "30 of 40")
	assert_between(picks[1], 400, 600, "10 of 40")
	assert_eq(picks[2], 0, "weight 0 is never picked")
	# The child's result is the node's, and the next tick picks again.
	var ending: PetBehaviorTree = _build(_node(types.WEIGHTED_RANDOM, [], [_idle(100, 100, 1)]))
	assert_eq(ending.tick(pet, 0), RUNNING)
	assert_eq(ending.tick(pet, 100), SUCCESS)
	assert_eq(ending.root.current, -1)


## A timeout fails once more than its limit has passed since its first tick; the timing ends with the child.
func test_timeout() -> void:
	var types := PetBehaviorTree.Type
	var pet: PetMovementController = _pet()
	var tree: PetBehaviorTree = _build(_node(types.TIMEOUT, [12000], [_busy()]))
	assert_eq(tree.tick(pet, 500), RUNNING)
	assert_eq(tree.tick(pet, 12500), RUNNING, "exactly 12 s: not yet")
	assert_eq(tree.tick(pet, 12501), FAILURE)
	assert_eq(tree.tick(pet, 12600), RUNNING, "timing afresh")
	assert_eq(tree.tick(pet, 24600), RUNNING)
	assert_eq(tree.tick(pet, 24601), FAILURE)
	var ending: PetBehaviorTree = _build(_node(types.TIMEOUT, [1000], [_idle(400, 400)]))
	assert_eq(ending.tick(pet, 0), RUNNING)
	assert_eq(ending.tick(pet, 400), SUCCESS, "the child's result")
	assert_eq(ending.tick(pet, 900), RUNNING)
	assert_eq(ending.tick(pet, 1200), RUNNING, "timed from 900, not from 0")
	assert_eq(ending.tick(pet, 1300), SUCCESS)


## A chance rolls once and keeps its roll until it is reset.
func test_chance() -> void:
	var types := PetBehaviorTree.Type
	var pet: PetMovementController = _pet()
	assert_eq(_build(_node(types.CHANCE, [0], [_done()])).tick(pet, 0), FAILURE)
	assert_eq(_build(_node(types.CHANCE, [100], [_done()])).tick(pet, 0), SUCCESS)
	var tree: PetBehaviorTree = _build(_node(types.CHANCE, [60], [_busy()]))
	var won: int = 0
	for round_index: int in 2000:
		tree.reset()
		var first: int = tree.tick(pet, 0)
		won += int(first == RUNNING)
		for again: int in 3:
			assert_eq(tree.tick(pet, 30), first, "the roll is kept")
	assert_between(won, 1100, 1300, "60 %")
	# The roll outlives the child's end: only a reset (the parent's) rolls again.
	var kept: PetBehaviorTree = _build(_node(types.CHANCE, [50], [_done()]))
	var result: int = kept.tick(pet, 0)
	for again: int in 50:
		assert_eq(kept.tick(pet, 0), result)


func test_condition_operators() -> void:
	var operators := PetBehaviorTree.Operator
	var expected: Dictionary = {
		operators.LESS: [true, false, false],
		operators.LESS_OR_EQUAL: [true, true, false],
		operators.EQUAL: [false, true, false],
		operators.NOT_EQUAL: [true, false, true],
		operators.GREATER_OR_EQUAL: [false, true, true],
		operators.GREATER: [false, false, true],
	}
	for operator: int in expected:
		var results: Array = []
		for value: int in [29, 30, 31]:
			results.append(PetBehaviorTree.compare(value, operator, 30))
		assert_eq(results, expected[operator], "operator %d" % operator)
	assert_false(PetBehaviorTree.compare(1, 6, 1), "an unknown operator")


## The five variables: fullness, on a ladder, in the air, the distance to the owner, the owner on a foothold.
func test_condition_variables() -> void:
	var variables := PetBehaviorTree.Variable
	var pet: PetMovementController = _pet(100, 0)
	pet.fullness = 42
	assert_eq(pet.get_roam_variable(variables.FULLNESS), 42)
	assert_eq(pet.get_roam_variable(variables.ON_LADDER), 0)
	assert_eq(pet.get_roam_variable(variables.IN_AIR), 0)
	assert_eq(pet.get_roam_variable(variables.OWNER_DISTANCE), 100)
	assert_eq(pet.get_roam_variable(variables.OWNER_ON_FOOTHOLD), 1)
	pet.place(30, int(pet.y) - 40, 0.0, 0.0, 0, null)
	assert_eq(pet.get_roam_variable(variables.IN_AIR), 1)
	assert_eq(pet.get_roam_variable(variables.OWNER_DISTANCE), 50, "a straight line: 30 across, 40 up")
	pet.ladder_rope = _house.ladder_ropes[0]
	assert_eq(pet.get_roam_variable(variables.ON_LADDER), 1)
	assert_eq(pet.get_roam_variable(variables.IN_AIR), 0, "a ladder isn't the air")
	pet.followed.place(0, int(pet.followed.y) - 100, 0.0, 0.0, 0, null)
	assert_eq(pet.get_roam_variable(variables.OWNER_ON_FOOTHOLD), 0)
	# Each one drives a condition node.
	for variable: int in [variables.ON_LADDER, variables.OWNER_DISTANCE]:
		var tree: PetBehaviorTree = _build(
			_condition(variable, PetBehaviorTree.Operator.GREATER_OR_EQUAL, 1, 1, _busy())
		)
		assert_eq(tree.tick(pet, 0), RUNNING)
	var grounded: PetBehaviorTree = _build(
		_condition(variables.OWNER_ON_FOOTHOLD, PetBehaviorTree.Operator.EQUAL, 1, 1, _busy()),
	)
	assert_eq(grounded.tick(pet, 0), FAILURE)


## With recheck 0 the test is skipped while the child runs; with recheck 1 it is made every tick.
func test_condition_latch() -> void:
	var pet: PetMovementController = _pet()
	for recheck: int in [0, 1]:
		pet.fullness = 20
		var tree: PetBehaviorTree = _build(
			_sequence(
				[
					_condition(
						PetBehaviorTree.Variable.FULLNESS,
						PetBehaviorTree.Operator.LESS_OR_EQUAL,
						30,
						recheck,
						_idle(100, 100),
					),
				],
			),
		)
		assert_eq(tree.tick(pet, 0), RUNNING)
		pet.fullness = 80
		if recheck == 1:
			assert_eq(tree.tick(pet, 30), FAILURE, "rechecked")
			continue
		assert_eq(tree.tick(pet, 30), RUNNING, "latched while the child runs")
		assert_eq(tree.tick(pet, 100), SUCCESS, "the child's result")
		assert_eq(tree.tick(pet, 130), FAILURE, "tested again once the child has ended")


## An idle stands rand[min, max] ms; a maximum under the minimum counts as the minimum.
func test_idle() -> void:
	var pet: PetMovementController = _pet()
	var tree: PetBehaviorTree = _build(_idle(7000, 9000))
	var shortest: int = 1 << 30
	var longest: int = 0
	for round_index: int in 300:
		tree.reset()
		assert_eq(tree.tick(pet, 1000), RUNNING)
		var rest_ms: int = tree.root.stamp_ms - 1000
		shortest = mini(shortest, rest_ms)
		longest = maxi(longest, rest_ms)
		assert_eq(tree.tick(pet, 1000 + rest_ms - 1), RUNNING)
		assert_eq(tree.tick(pet, 1000 + rest_ms), SUCCESS)
	assert_between(shortest, 7000, 7100)
	assert_between(longest, 8900, 9000)
	var inverted: PetBehaviorTree = _build(_idle(500, 100))
	assert_eq(inverted.tick(pet, 0), RUNNING)
	assert_eq(inverted.root.stamp_ms, 500)


## Runs [param pet] until its tree ends or [param ticks] pass; returns per hop [takeoff tick, landing tick] and the
## air ticks' inputs.
func _run_hops(pet: PetMovementController, ticks: int) -> Dictionary:
	var hops: Array = []
	var inputs: Array = []
	var airborne: bool = false
	var ended_at: int = -1
	for tick: int in ticks:
		pet.work(Helpers.TICK_MS)
		if pet.foothold == null and not airborne:
			hops.append([tick, -1])
			inputs.append([])
		elif pet.foothold != null and airborne:
			hops[hops.size() - 1][1] = tick
		airborne = pet.foothold == null
		if airborne and tick > hops[hops.size() - 1][0]:
			inputs[inputs.size() - 1].append(pet.input_x)
		if pet.roam_tree.last_leaf.type == PetBehaviorTree.Type.IDLE:
			ended_at = tick
			break
	return { "hops": hops, "inputs": inputs, "ended_at": ended_at }


## Jump in place: rand[min, max] hops, the first at once, each next one at least the interval after the landing, in
## place; it fails on a ladder.
func test_jump_in_place() -> void:
	var types := PetBehaviorTree.Type
	var pet: PetMovementController = _roaming_pet(_sequence([_node(types.JUMP_IN_PLACE, [3, 3, 300]), _busy()]))
	var start_x: float = pet.x
	var run: Dictionary = _run_hops(pet, 400)
	var hops: Array = run["hops"]
	assert_eq(hops.size(), 3)
	assert_eq(hops[0][0], 0, "the first hop at once")
	assert_gt(run["ended_at"], 0, "done on the ground after the last hop")
	for index: int in range(1, hops.size()):
		assert_gte((hops[index][0] - hops[index - 1][1]) * Helpers.TICK_MS, 300)
		assert_lte((hops[index][0] - hops[index - 1][1]) * Helpers.TICK_MS, 300 + 2 * Helpers.TICK_MS)
	for hop_inputs: Array in run["inputs"]:
		assert_eq(hop_inputs.count(0), hop_inputs.size(), "no input in the air")
	assert_almost_eq(pet.x, start_x, 1.0, "in place")
	# rand[min, max] hops.
	var counts: Dictionary = { }
	var counter: PetMovementController = _pet()
	var tree: PetBehaviorTree = _build(_node(types.JUMP_IN_PLACE, [3, 5, 50]))
	for round_index: int in 200:
		tree.reset()
		tree.tick(counter, 0)
		counts[tree.root.hops + 1] = true
	var seen: Array = counts.keys()
	seen.sort()
	assert_eq(seen, [3, 4, 5])
	counter.ladder_rope = _house.ladder_ropes[0]
	tree.reset()
	assert_eq(tree.tick(counter, 0), FAILURE, "not on a ladder")
	assert_eq(_build(_node(types.JUMP_IN_PLACE, [0, 0, 50])).tick(_pet(), 0), SUCCESS, "no hops: done at once")


## Sway hop: hops like Jump in place, moving in the air: the first hop starts left, the next one right, and the
## direction turns every sway period until the landing. It fails on a ladder.
func test_sway_hop() -> void:
	var types := PetBehaviorTree.Type
	var pet: PetMovementController = _roaming_pet(_sequence([_node(types.SWAY_HOP, [2, 2, 200, 120]), _busy()]))
	var run: Dictionary = _run_hops(pet, 400)
	var hops: Array = run["hops"]
	var inputs: Array = run["inputs"]
	assert_eq(hops.size(), 2)
	assert_gte((hops[1][0] - hops[0][1]) * Helpers.TICK_MS, 200)
	assert_eq(inputs[0][0], -1, "the first hop starts left")
	assert_eq(inputs[1][0], 1, "the second starts right")
	for hop_inputs: Array in inputs:
		assert_false(0 in hop_inputs, "an input for the whole air time")
		# 120 ms at 30 ms a tick: the side turns every 4 ticks.
		for index: int in hop_inputs.size():
			@warning_ignore("integer_division")
			var turns: int = index / 4
			assert_eq(hop_inputs[index], hop_inputs[0] * (1 if turns % 2 == 0 else -1), "air tick %d" % index)
		assert_gt(hop_inputs.size(), 4, "a hop is long enough to turn")
	assert_gt(run["ended_at"], 0)
	var on_ladder: PetMovementController = _pet()
	on_ladder.ladder_rope = _house.ladder_ropes[0]
	assert_eq(_build(_node(types.SWAY_HOP, [2, 2, 200, 120])).tick(on_ladder, 0), FAILURE)


## Pick owner target: x within the owner's ± range on the owner's platform, the margin inside its ends; a failure
## when the owner's platform is out of reach or the owner is in the air. In the air the pet waits (running).
func test_pick_owner_target() -> void:
	var pet: PetMovementController = _pet(-300, 200)
	var own: int = _house_graph.get_platform_index(pet.followed.foothold)
	var platform: PetRoamGraph.Platform = _house_graph.platforms[own]
	var spots: Dictionary = { }
	for pick: int in 300:
		assert_eq(pet.roam_pick_owner(80, 15), SUCCESS)
		assert_true(pet.roam_to_owner)
		assert_eq(pet.roam_target_platform, own)
		assert_between(pet.roam_target_x, 120, 280)
		assert_between(pet.roam_target_x, platform.min_x + 15, platform.max_x - 15)
		spots[pet.roam_target_x] = true
	assert_gt(spots.size(), 100, "spread over the range")
	# A margin wider than half the platform: its center.
	assert_eq(pet.roam_pick_owner(80, 1000), SUCCESS)
	assert_eq(pet.roam_target_x, platform.get_center())
	pet.followed.place(200, int(pet.followed.y) - 100, 0.0, 0.0, 0, null)
	assert_eq(pet.roam_pick_owner(80, 15), FAILURE, "the owner is on no platform")
	pet.place(-300, int(pet.y) - 50, 0.0, 0.0, 0, null)
	assert_eq(pet.roam_pick_owner(80, 15), RUNNING, "in the air it waits for the landing")
	assert_eq(pet.roam_pick_random(15, 40, 0, 0), RUNNING)
	# 88000000's top shelf has no way up: an owner there is out of reach.
	var room: PhysicalSpace = Helpers.space_of(88000000)
	var shelf: Foothold = room.find_foothold_below(0, -200)[0]
	var floor_fh: Foothold = room.find_foothold_below(0, 200)[0]
	var stuck := PetMovementController.new(room, Helpers.player_at(room, 0, shelf))
	stuck.place(0, floor_fh.height_at(0), 0.0, 0.0, 0, floor_fh)
	stuck.roam_graph = PetRoamGraph.new(room)
	assert_eq(stuck.roam_pick_owner(80, 15), FAILURE)


## Pick random target: a reachable platform's x inside its margins; on the pet's own platform at least the minimum
## distance away; within the straight-line limit and the path-length limit when they are over 0.
func test_pick_random_target_limits() -> void:
	var pet: PetMovementController = _pet(0, 0, 11)
	var own: int = _house_graph.get_platform_index(pet.foothold)
	var from := Vector2i(int(pet.x), int(pet.y))
	var platforms: Dictionary = { }
	for pick: int in 500:
		assert_eq(pet.roam_pick_random(15, 100, 0, 0), SUCCESS)
		assert_false(pet.roam_to_owner)
		var platform: PetRoamGraph.Platform = _house_graph.platforms[pet.roam_target_platform]
		assert_between(pet.roam_target_x, platform.min_x + 15, platform.max_x - 15)
		platforms[pet.roam_target_platform] = true
		if pet.roam_target_platform == own:
			assert_gte(absi(pet.roam_target_x - from.x), 100)
	assert_gt(platforms.size(), 5, "no limit: targets all over the house")
	# The live tree's three picks (pets.md "House roaming" 14).
	for limits: Array in [[40, 400, 150], [100, 300, 0], [300, 1500, 0]]:
		var other_platforms: int = 0
		for pick: int in 500:
			assert_eq(pet.roam_pick_random(15, limits[0], limits[1], limits[2]), SUCCESS)
			var platform: PetRoamGraph.Platform = _house_graph.platforms[pet.roam_target_platform]
			var at: int = pet.roam_target_x
			var path: int = _house_graph.get_path_length(from, own, pet.roam_target_platform, at)
			assert_between(path, 0, limits[1], "the path-length limit %d" % limits[1])
			if limits[2] > 0:
				assert_lte(Vector2(at - from.x, platform.height_at(at) - from.y).length(), float(limits[2]))
			other_platforms += int(pet.roam_target_platform != own)
		assert_gt(other_platforms, 0, "other platforms within the limit")


## After 8 rejected tries the target is a spot on the pet's own platform within the smaller positive limit, the
## margin inside its ends; with no limit, or no such spot, the pick fails.
func test_pick_random_target_fallback() -> void:
	var pet: PetMovementController = _pet(0, 0, 3)
	var own: int = _house_graph.get_platform_index(pet.foothold)
	var platform: PetRoamGraph.Platform = _house_graph.platforms[own]
	var spots: Dictionary = { }
	for pick: int in 300:
		# Every try is rejected: a 2 px path is shorter than the 100 px minimum on the own platform, and too
		# short for any other.
		assert_eq(pet.roam_pick_random(15, 100, 2, 0), SUCCESS, "the fallback")
		assert_eq(pet.roam_target_platform, own)
		assert_between(pet.roam_target_x, -2, 2)
		spots[pet.roam_target_x] = true
	assert_eq(spots.size(), 5, "anywhere within ± 2")
	for pick: int in 50:
		assert_eq(pet.roam_pick_random(15, 100, 300, 2), SUCCESS)
		assert_between(pet.roam_target_x, -2, 2, "the smaller of the two limits")
	# By the platform's end the range is cut at the margin; past it there is no spot.
	var near_end: PetMovementController = _pet(platform.min_x + 16, 0, 3)
	for pick: int in 50:
		assert_eq(near_end.roam_pick_random(15, 100, 2, 0), SUCCESS)
		assert_between(near_end.roam_target_x, platform.min_x + 15, platform.min_x + 18)
	var at_end: PetMovementController = _pet(platform.min_x + 5, 0, 3)
	assert_eq(at_end.roam_pick_random(15, 100, 2, 0), FAILURE, "no spot inside the margin")


## The path's length: |dx| + |dy| from the pet over each link's start and landing spots to the target.
func test_path_length() -> void:
	var ground: int = _platform(1)
	var shelf: int = _platform(29)
	var floor_y: int = _house_graph.platforms[ground].height_at(0)
	assert_eq(_house_graph.get_path_length(Vector2i(0, floor_y), ground, ground, 250), 250, "on one platform")
	# The ground jumps up to the low shelf: walk to the link's spot, up, then along the shelf.
	var link: PetRoamGraph.Link = _house_graph.find_first_link(ground, shelf)
	assert_eq(link.type, PetRoamGraph.LinkType.JUMP)
	var target_x: int = _house_graph.platforms[shelf].get_center()
	var spot_x: int = clampi(0, link.low, link.high)
	var rise: int = floor_y - _house_graph.platforms[shelf].height_at(spot_x)
	var shelf_dy: int = absi(
		_house_graph.platforms[shelf].height_at(target_x) - _house_graph.platforms[shelf].height_at(spot_x)
	)
	assert_eq(
		_house_graph.get_path_length(Vector2i(0, floor_y), ground, shelf, target_x),
		absi(spot_x) + rise + absi(target_x - spot_x) + shelf_dy,
	)
	# A longer route is longer than the straight line, and every platform has a length from the ground.
	var top: int = _platform(27)
	var top_x: int = _house_graph.platforms[top].get_center()
	var top_y: int = _house_graph.platforms[top].height_at(top_x)
	assert_gt(
		_house_graph.get_path_length(Vector2i(0, floor_y), ground, top, top_x),
		absi(top_x) + absi(top_y - floor_y) - 1,
	)
	assert_eq(_house_graph.get_path_length(Vector2i(0, floor_y), ground, -1, 0), -1, "no such platform")


## The converted live tree (Etc/HousingPetBehavior.img, v2.0.0): the 12 s move timeout, the 7–9 s rests, the pick
## limits, the sway hops.
func test_the_live_tree_values() -> void:
	var types := PetBehaviorTree.Type
	var data: PetBehaviorData = Assets.housing_pet_behavior()
	assert_not_null(data)
	var tree: PetBehaviorTree = PetBehaviorTree.build(data)
	assert_false(tree.is_default)
	assert_eq(tree.root.type, types.SEQUENCE)
	assert_eq(tree.root.children.size(), 3)
	var pick: PetBehaviorTree.BehaviorNode = tree.root.children[0]
	assert_eq(pick.type, types.SELECTOR)
	assert_eq(pick.children[0].args, [0, 1, 30, 0] as Array[int], "fullness <= 30, latched")
	assert_eq(pick.children[0].children[0].children[0].args[0], 60, "hungry: 60 % to the owner")
	assert_eq(pick.children[0].children[0].children[0].children[0].args, [80, 15, 0, 0] as Array[int])
	assert_eq(pick.children[0].children[0].children[1].args, [15, 40, 400, 150] as Array[int])
	assert_eq(pick.children[1].children[0].args[0], 10, "10 % to the owner")
	var walks: PetBehaviorTree.BehaviorNode = pick.children[1].children[1]
	assert_eq(walks.type, types.WEIGHTED_RANDOM)
	assert_eq([walks.children[0].weight, walks.children[1].weight], [50, 50])
	assert_eq(walks.children[0].args, [15, 100, 300, 0] as Array[int])
	assert_eq(walks.children[1].args, [15, 300, 1500, 0] as Array[int])
	var move: PetBehaviorTree.BehaviorNode = tree.root.children[1]
	assert_eq(move.type, types.TIMEOUT)
	assert_eq(move.args[0], 12000, "the move timeout is 12 s")
	assert_eq(move.children[0].type, types.MOVE_TO_TARGET)
	assert_eq(move.children[0].args[0], 4)
	var rest: PetBehaviorTree.BehaviorNode = tree.root.children[2]
	assert_eq(rest.type, types.SELECTOR)
	var hungry_rest: PetBehaviorTree.BehaviorNode = rest.children[0].children[0]
	assert_eq([hungry_rest.children[0].weight, hungry_rest.children[1].weight], [30, 10])
	assert_eq(hungry_rest.children[0].args, [5000, 8000, 0, 0] as Array[int])
	var hungry_sway: PetBehaviorTree.BehaviorNode = hungry_rest.children[1].children[0]
	assert_eq(hungry_sway.args, [3, 1, 50, 0] as Array[int], "owner distance <= 50, latched")
	assert_eq(hungry_sway.children[0].children[0].args, [2, 3, 200, 120] as Array[int])
	var fed_rest: PetBehaviorTree.BehaviorNode = rest.children[1]
	assert_eq([fed_rest.children[0].weight, fed_rest.children[1].weight], [85, 15])
	assert_eq(fed_rest.children[0].type, types.IDLE)
	assert_eq(fed_rest.children[0].args, [7000, 9000, 0, 0] as Array[int], "rests of 7–9 s")
	var hops: PetBehaviorTree.BehaviorNode = fed_rest.children[1]
	assert_eq(hops.children[0].children[0].children[0].type, types.SWAY_HOP)
	assert_eq(hops.children[0].children[0].children[0].args, [3, 3, 150, 50] as Array[int])
	assert_eq(hops.children[0].children[0].children[1].args, [3000, 8000, 0, 0] as Array[int])
	assert_eq(hops.children[1].children[0].type, types.JUMP_IN_PLACE)
	assert_eq(hops.children[1].children[0].args, [3, 5, 50, 0] as Array[int])
	assert_eq(hops.children[1].children[1].args, [7000, 9000, 0, 0] as Array[int])


## A seeded run of the live tree in the house: every change of the running leaf with the time, the leaf's type and
## arguments, the target and where the pet is. A fed pet's moves take at most 12 s and each idle lasts its 7–9 s
## (5–8 s, 3–8 s for the other idles).
func _run_live_tree(fullness: int, owner_x: int, seed_value: int, ticks: int) -> Array:
	var pet: PetMovementController = _pet(0, owner_x, seed_value)
	pet.roam_behavior = Assets.housing_pet_behavior()
	pet.fullness = fullness
	pet.roaming = true
	var events: Array = []
	var leaf: PetBehaviorTree.BehaviorNode = null
	var target := Vector2i(-1, 0)
	var started_tick: int = 0
	for tick: int in ticks:
		pet.work(Helpers.TICK_MS)
		var now: PetBehaviorTree.BehaviorNode = pet.roam_tree.last_leaf
		var now_target := Vector2i(pet.roam_target_platform, pet.roam_target_x)
		if now.type != PetBehaviorTree.Type.MOVE_TO_TARGET:
			now_target = Vector2i(-1, 0)
		if now == leaf and now_target == target:
			continue
		if leaf != null:
			events[events.size() - 1].append((tick - started_tick) * Helpers.TICK_MS)
		leaf = now
		target = now_target
		started_tick = tick
		events.append(
			[
				tick * Helpers.TICK_MS,
				now.type,
				Array(now.args),
				pet.roam_target_platform,
				pet.roam_target_x,
				int(pet.x),
				int(pet.y),
			],
		)
	events.pop_back()
	return events


func _check_durations(events: Array) -> void:
	var types := PetBehaviorTree.Type
	var idles: int = 0
	for event: Array in events:
		var args: Array = event[2]
		var lasted: int = event[7]
		match event[1]:
			types.IDLE:
				idles += 1
				assert_between(lasted, args[0], args[1] + Helpers.TICK_MS, "an idle of %d–%d ms" % [args[0], args[1]])
			types.MOVE_TO_TARGET:
				assert_lte(lasted, 12000 + 2 * Helpers.TICK_MS, "a move ends within the 12 s timeout")
	assert_gt(idles, 5)


func test_seeded_run_of_the_live_tree() -> void:
	var events: Array = _run_live_tree(100, 0, 21, 12000)
	_check_durations(events)
	var seen: Dictionary = { }
	for event: Array in events:
		seen[event[1]] = true
	assert_true(seen.has(PetBehaviorTree.Type.MOVE_TO_TARGET))
	assert_true(seen.has(PetBehaviorTree.Type.IDLE))
	assert_snapshot("physics/house_pet_live_tree", events)


func test_seeded_run_of_the_live_tree_hungry() -> void:
	var events: Array = _run_live_tree(20, 0, 9, 12000)
	_check_durations(events)
	assert_snapshot("physics/house_pet_live_tree_hungry", events)
