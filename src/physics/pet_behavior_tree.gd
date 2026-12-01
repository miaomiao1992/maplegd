## Runs a house pet's Roam Freely behavior tree (decomp/spec/pets.md "House roaming" 10–14, v2.0.0): the tree of
## Etc/HousingPetBehavior.img ([PetBehaviorData]), built with the client's clamps and limits; a tree that fails to
## build is dropped whole for the client's built-in default ([method make_default_root]). A tick returns running,
## success or failure. The composite nodes, the hops and the idle run here; picking a target and moving to it are the
## pet's ([method PetMovementController.roam_pick_owner], [method PetMovementController.roam_pick_random],
## [method PetMovementController.roam_move]).
class_name PetBehaviorTree
extends RefCounted

## The node types (the image's "type").
enum Type {
	SEQUENCE = 0,
	SELECTOR = 1,
	WEIGHTED_RANDOM = 2,
	TIMEOUT = 3,
	CHANCE = 4,
	CONDITION = 5,
	PICK_OWNER_TARGET = 6,
	PICK_RANDOM_TARGET = 7,
	MOVE_TO_TARGET = 8,
	IDLE = 9,
	JUMP_IN_PLACE = 10,
	SWAY_HOP = 11,
}

## A tick's result.
enum Result {
	RUNNING,
	SUCCESS,
	FAILURE,
}

## A condition's variable (argument 0).
enum Variable {
	## The pet's fullness.
	FULLNESS = 0,
	## 1 on a ladder or rope.
	ON_LADDER = 1,
	## 1 with no foothold and no ladder.
	IN_AIR = 2,
	## The straight-line distance to the owner in px.
	OWNER_DISTANCE = 3,
	## 1 while the owner stands on a foothold.
	OWNER_ON_FOOTHOLD = 4,
}

## A condition's operator (argument 1).
enum Operator {
	LESS = 0,
	LESS_OR_EQUAL = 1,
	EQUAL = 2,
	NOT_EQUAL = 3,
	GREATER_OR_EQUAL = 4,
	GREATER = 5,
}

## How many children a type takes.
enum ChildRule {
	NONE,
	ONE,
	SOME,
}

## The build fails past these.
const MAX_DEPTH: int = 16
const MAX_NODES: int = 256
const MAX_CHILDREN: int = 32
## A weighted random child's weight is clamped to 0..this.
const MAX_WEIGHT: int = 10000
const ARGUMENT_COUNT: int = 4
const MAX_MS: int = 600000
## Each type's child rule and the [min, max] its arguments are clamped to (a missing argument reads 0 first).
const CHILD_RULES: Dictionary[int, ChildRule] = {
	Type.SEQUENCE: ChildRule.SOME,
	Type.SELECTOR: ChildRule.SOME,
	Type.WEIGHTED_RANDOM: ChildRule.SOME,
	Type.TIMEOUT: ChildRule.ONE,
	Type.CHANCE: ChildRule.ONE,
	Type.CONDITION: ChildRule.ONE,
	Type.PICK_OWNER_TARGET: ChildRule.NONE,
	Type.PICK_RANDOM_TARGET: ChildRule.NONE,
	Type.MOVE_TO_TARGET: ChildRule.NONE,
	Type.IDLE: ChildRule.NONE,
	Type.JUMP_IN_PLACE: ChildRule.NONE,
	Type.SWAY_HOP: ChildRule.NONE,
}
const ARGUMENT_RANGES: Dictionary[int, Array] = {
	Type.SEQUENCE: [],
	Type.SELECTOR: [],
	Type.WEIGHTED_RANDOM: [],
	Type.TIMEOUT: [[1000, MAX_MS]],
	Type.CHANCE: [[0, 100]],
	Type.CONDITION: [[0, 4], [0, 5], [-100000, 100000], [0, 1]],
	Type.PICK_OWNER_TARGET: [[0, 10000], [0, 1000]],
	Type.PICK_RANDOM_TARGET: [[0, 1000], [0, 10000], [0, 100000], [0, 100000]],
	Type.MOVE_TO_TARGET: [[1, 100]],
	Type.IDLE: [[0, MAX_MS], [0, MAX_MS]],
	Type.JUMP_IN_PLACE: [[0, 100], [0, 100], [0, MAX_MS]],
	Type.SWAY_HOP: [[0, 100], [0, 100], [0, MAX_MS], [16, 2000]],
}


## One node with its run state.
class BehaviorNode:
	var type: Type = Type.SEQUENCE
	## The four arguments, clamped (unused ones 0).
	var args: Array[int] = [0, 0, 0, 0]
	var weight: int = 0
	var children: Array[BehaviorNode] = []
	## A sequence's current child; a selector's running child or a weighted random's chosen one (−1 for none).
	var current: int = -1
	## A timeout's first tick, an idle's end, the next hop's earliest time (ms; −1 unset).
	var stamp_ms: int = -1
	## A chance's roll: −1 not rolled, 0 lost, 1 won.
	var roll: int = -1
	## A condition's child was running last tick (the test is latched with recheck 0).
	var child_running: bool = false
	## The hops left, whether one is in the air, and the sway: its start side (the node starts at +1 and flips at
	## each hop's first air tick, so the first hop starts left), its side now and its last flip.
	var hops: int = 0
	var started: bool = false
	var hopping: bool = false
	var swaying: bool = false
	var sway_start: int = 1
	var sway_direction: int = 0
	var sway_flip_ms: int = 0


	## Clears the node's state and its children's.
	func reset() -> void:
		current = -1
		stamp_ms = -1
		roll = -1
		child_running = false
		hops = 0
		started = false
		hopping = false
		swaying = false
		sway_start = 1
		sway_direction = 0
		sway_flip_ms = 0
		for child: BehaviorNode in children:
			child.reset()


var root: BehaviorNode
## Whether the data failed to build and the built-in default runs.
var is_default: bool = false
## The leaf ticked last (null before the first tick), for tests and debugging.
var last_leaf: BehaviorNode
var _pet: PetMovementController
var _now_ms: int = 0


## The tree of [param data]; the built-in default when it is missing or fails to build.
static func build(data: PetBehaviorData) -> PetBehaviorTree:
	var tree: PetBehaviorTree = build_root(data.root) if data != null else null
	if tree == null:
		tree = build_root(make_default_root())
		tree.is_default = true
	return tree


## The tree of the node [param root_data] ([member PetBehaviorData.root]'s format), or null when it's invalid: an
## unknown type, a wrong child count, deeper than [constant MAX_DEPTH], over [constant MAX_NODES] nodes or over
## [constant MAX_CHILDREN] children on one node.
static func build_root(root_data: Dictionary) -> PetBehaviorTree:
	var count: Array[int] = [0]
	var built: BehaviorNode = _build_node(root_data, 1, count)
	if built == null:
		return null
	var tree := PetBehaviorTree.new()
	tree.root = built
	return tree


## The client's built-in tree (pets.md "House roaming" 10): Sequence[ PickRandom(15, 40, 150, 0),
## Timeout 20000 [ Move 4 ], Idle(3000, 8000) ].
static func make_default_root() -> Dictionary:
	return {
		"type": Type.SEQUENCE,
		"children": [
			{ "type": Type.PICK_RANDOM_TARGET, "args": { 0: 15, 1: 40, 2: 150, 3: 0 } },
			{
				"type": Type.TIMEOUT,
				"args": { 0: 20000 },
				"children": [{ "type": Type.MOVE_TO_TARGET, "args": { 0: 4 } }],
			},
			{ "type": Type.IDLE, "args": { 0: 3000, 1: 8000 } },
		],
	}


static func _build_node(data: Dictionary, depth: int, count: Array[int]) -> BehaviorNode:
	var type: int = int(data.get("type", -1))
	count[0] += 1
	if not CHILD_RULES.has(type) or depth > MAX_DEPTH or count[0] > MAX_NODES:
		return null
	var node := BehaviorNode.new()
	node.type = type as Type
	var given: Dictionary = data.get("args", { })
	var ranges: Array = ARGUMENT_RANGES[type]
	for index: int in ranges.size():
		node.args[index] = clampi(int(given.get(index, 0)), int(ranges[index][0]), int(ranges[index][1]))
	node.weight = clampi(int(data.get("weight", 0)), 0, MAX_WEIGHT)
	var children: Array = data.get("children", [])
	var rule: ChildRule = CHILD_RULES[type]
	if children.size() > MAX_CHILDREN:
		return null
	if (
		(rule == ChildRule.NONE and not children.is_empty()) or (rule == ChildRule.ONE and children.size() != 1)
		or (rule == ChildRule.SOME and children.is_empty())
	):
		return null
	for child_data: Dictionary in children:
		var child: BehaviorNode = _build_node(child_data, depth + 1, count)
		if child == null:
			return null
		node.children.append(child)
	return node


## One tick for [param pet] at [param now_ms] (the roam's own clock).
func tick(pet: PetMovementController, now_ms: int) -> Result:
	_pet = pet
	_now_ms = now_ms
	var result: Result = _tick(root)
	_pet = null
	return result


## Clears every node's state: the next tick starts the tree over.
func reset() -> void:
	root.reset()


## Whether [param value] [param operator] [param against] holds.
static func compare(value: int, operator: int, against: int) -> bool:
	match operator:
		Operator.LESS:
			return value < against
		Operator.LESS_OR_EQUAL:
			return value <= against
		Operator.EQUAL:
			return value == against
		Operator.NOT_EQUAL:
			return value != against
		Operator.GREATER_OR_EQUAL:
			return value >= against
		Operator.GREATER:
			return value > against
	return false


func _tick(node: BehaviorNode) -> Result:
	match node.type:
		Type.SEQUENCE:
			return _tick_sequence(node)
		Type.SELECTOR:
			return _tick_selector(node)
		Type.WEIGHTED_RANDOM:
			return _tick_weighted_random(node)
		Type.TIMEOUT:
			return _tick_timeout(node)
		Type.CHANCE:
			return _tick_chance(node)
		Type.CONDITION:
			return _tick_condition(node)
	last_leaf = node
	var result: Result = Result.FAILURE
	match node.type:
		Type.PICK_OWNER_TARGET:
			result = _pet.roam_pick_owner(node.args[0], node.args[1])
		Type.PICK_RANDOM_TARGET:
			result = _pet.roam_pick_random(node.args[0], node.args[1], node.args[2], node.args[3])
		Type.MOVE_TO_TARGET:
			result = _pet.roam_move(node.args[0])
		Type.IDLE:
			result = _tick_idle(node)
		Type.JUMP_IN_PLACE, Type.SWAY_HOP:
			result = _tick_hops(node)
	if result != Result.RUNNING:
		node.reset()
	return result


## Ticks the current child; a success moves on to the next in the same tick. After the last: reset, success; a
## failure: reset, failure.
func _tick_sequence(node: BehaviorNode) -> Result:
	node.current = maxi(node.current, 0)
	while node.current < node.children.size():
		var result: Result = _tick(node.children[node.current])
		if result == Result.RUNNING:
			return Result.RUNNING
		if result == Result.FAILURE:
			node.reset()
			return Result.FAILURE
		node.current += 1
	node.reset()
	return Result.SUCCESS


## Every tick starts at child 0 and uses the first child that doesn't fail; a different child that was running is
## reset. A success, or every child failing: reset, and that result.
func _tick_selector(node: BehaviorNode) -> Result:
	for index: int in node.children.size():
		var result: Result = _tick(node.children[index])
		if result == Result.FAILURE:
			continue
		if node.current >= 0 and node.current != index:
			node.children[node.current].reset()
		if result == Result.RUNNING:
			node.current = index
			return Result.RUNNING
		node.reset()
		return Result.SUCCESS
	node.reset()
	return Result.FAILURE


## Picks a child by rand % the total weight (a total of 0: success), then ticks only it until it ends: its result,
## and a reset.
func _tick_weighted_random(node: BehaviorNode) -> Result:
	if node.current < 0:
		var total: int = 0
		for child: BehaviorNode in node.children:
			total += child.weight
		if total <= 0:
			return Result.SUCCESS
		var rolled: int = _pet.random.randi() % total
		for index: int in node.children.size():
			rolled -= node.children[index].weight
			if rolled < 0:
				node.current = index
				break
	var result: Result = _tick(node.children[node.current])
	if result != Result.RUNNING:
		node.reset()
	return result


## Times from its first tick: past argument 0 ms, reset and failure; else the child's result (the timing ends with
## the child).
func _tick_timeout(node: BehaviorNode) -> Result:
	if node.stamp_ms < 0:
		node.stamp_ms = _now_ms
	if _now_ms - node.stamp_ms > node.args[0]:
		node.reset()
		return Result.FAILURE
	var result: Result = _tick(node.children[0])
	if result != Result.RUNNING:
		node.stamp_ms = -1
	return result


## Rolls rand % 100 < argument 0 once and keeps the roll until it is reset (by its parent): lost, failure; won, the
## child's result (the child reset when it ends).
func _tick_chance(node: BehaviorNode) -> Result:
	if node.roll < 0:
		node.roll = 1 if int(_pet.random.randi() % 100) < node.args[0] else 0
	if node.roll == 0:
		return Result.FAILURE
	var result: Result = _tick(node.children[0])
	if result != Result.RUNNING:
		node.children[0].reset()
	return result


## Tests variable (argument 0) operator (1) value (2): false, reset and failure; true, the child's result. With
## recheck (3) 0 the test is skipped while the child is running.
func _tick_condition(node: BehaviorNode) -> Result:
	if node.args[3] != 0 or not node.child_running:
		if not compare(_pet.get_roam_variable(node.args[0]), node.args[1], node.args[2]):
			node.reset()
			return Result.FAILURE
	var result: Result = _tick(node.children[0])
	node.child_running = result == Result.RUNNING
	return result


## Stands rand[argument 0, argument 1] ms (a maximum under the minimum: the minimum), then success.
func _tick_idle(node: BehaviorNode) -> Result:
	if node.stamp_ms < 0:
		node.stamp_ms = _now_ms + _pet.random.randi_range(node.args[0], maxi(node.args[0], node.args[1]))
	return Result.SUCCESS if _now_ms >= node.stamp_ms else Result.RUNNING


## Jump in place and Sway hop (pets.md "House roaming" 11, 13): failure on a ladder. rand[argument 0, argument 1]
## hops, the first at once and each next one argument 2 ms after the landing; success on the ground with none left.
## A sway hop also moves in the air: each hop starts on the other side from the hop before (the first one left) and
## turns every argument 3 ms until the landing.
func _tick_hops(node: BehaviorNode) -> Result:
	if _pet.ladder_rope != null:
		return Result.FAILURE
	if not node.started:
		node.started = true
		node.hops = _pet.random.randi_range(node.args[0], maxi(node.args[0], node.args[1]))
		node.stamp_ms = _now_ms
	if _pet.foothold == null:
		if node.type == Type.SWAY_HOP:
			if not node.swaying:
				node.swaying = true
				node.sway_start = -node.sway_start
				node.sway_direction = node.sway_start
				node.sway_flip_ms = _now_ms
			elif _now_ms - node.sway_flip_ms >= node.args[3]:
				node.sway_direction = -node.sway_direction
				node.sway_flip_ms = _now_ms
			_pet.input_x = node.sway_direction
		return Result.RUNNING
	if node.hopping:
		node.hopping = false
		node.swaying = false
		node.stamp_ms = _now_ms + node.args[2]
	if node.hops <= 0:
		return Result.SUCCESS
	if _now_ms >= node.stamp_ms:
		_pet.request_jump()
		node.hops -= 1
		node.hopping = true
	return Result.RUNNING
