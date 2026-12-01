## Moves the local character's pet after its owner (decomp/spec/pets.md "Movement" 1, rewritten 2026-10-28). The pet
## aims [constant AHEAD] px to the side its owner faces. At or beyond the stop distance ([constant STOP_DISTANCE],
## [constant SETTLED_STOP_DISTANCE] once the target has been still for [constant SETTLE_MS] and the pet is right of it)
## a pet that stood still last tick, or one farther than [constant REACH] + [constant REACH_SLACK], heads for the
## target, else it keeps last tick's input; inside it the pet stands, except that after the target has been still
## for [constant SETTLE_MS] it creeps to within [constant CREEP_DISTANCE]. It walks on its owner's shoe at
## (1 + r) / 2 of its walk speed, r = distance / stop distance. It jumps (the owner's jump) toward an owner above on
## another platform, up a rising wall ahead, and at a ledge when the owner is level or above (else half the time it
## walks off); it down-jumps to an owner level or below on another platform. It warps to the owner when the owner is
## outside x ± [constant WARP_X] / y ± [constant WARP_Y] of it and near the ground, or after [constant AIR_WARP_MS]
## without a foothold. On the owner's ladder or rope it warps to the owner's spot and climbs with them; when the owner
## leaves it, the pet stays on it [constant LADDER_WAIT_MS] (in the jump action) and jumps off the way the owner did. With the auto-move skill it walks to
## [member drop_x] instead while one is set (pets.md "Pickup" 3). Like the player's, it records its path for the
## others. In a house set to Roam Freely ([member roaming]) it wanders the house's platforms on its own instead
## ([PetRoamGraph]), led by the house pets' behavior tree ([PetBehaviorTree]).
class_name PetMovementController
extends MovementController

## Emitted when the pet warps to its owner (the warp effect plays).
signal warped

const AHEAD: int = 60
const STOP_DISTANCE: int = 100
const SETTLED_STOP_DISTANCE: int = 40
## A pet whose x moved last tick heads for the target only past this + [constant REACH_SLACK] (150 for the
## long-range pets).
const REACH: int = 60
const LONG_REACH: int = 150
const REACH_SLACK: int = 20
const LONG_RANGE_PETS: Array[int] = [5000023, 5000032]
const SETTLE_MS: int = 3000
const CREEP_DISTANCE: int = 10
## The 3 s creep restarts only when the pet moved less than this last tick.
const CREEP_RESTART_MOVED: float = 5.0
## The target is clamped to the owner's platform when the ground under it is this far below the owner.
const TARGET_DROP_LIMIT: int = 30
## That clamp keeps the target this far inside the platform's ends (half its width on a narrower one).
const TARGET_RUN_MARGIN: int = 30
## The target stays, and the pet stops, this far inside the map's left / right bounds.
const MAP_EDGE: int = 1
const WALL_AHEAD: int = 40
const WATER_BELOW: int = 50
const WARP_X: int = 800
const WARP_Y: int = 200
## The owner must be this close above the ground for a warp.
const WARP_GROUND: int = 50
const AIR_WARP_MS: int = 5000
## The pet stays on the ladder this long after its owner left it (7 ticks; RE 2026-10-28, pets.md "Movement").
const LADDER_WAIT_MS: int = 210
## Stops this close to a ledge.
const LEDGE_MARGIN: float = 4.0
## The hop off a ladder toward the owner (px/s; assumed).
const LADDER_HOP_VX: float = 120.0
const LADDER_HOP_VY: float = -200.0
## Roam Freely (decomp/spec/pets.md "House roaming"): a random target takes up to this many tries. The roam only
## sets the inputs; the pet moves on its owner's shoe like a following pet.
const ROAM_TARGET_TRIES: int = 8

## The owner's movement.
var followed: MovementController
## The x of the drop the pet walks to (auto-move), or NAN to follow the owner.
var drop_x: float = NAN
## The pet's item id (the long-range pets start walking farther away).
var pet_id: int = 0
## The ledge coin flip's generator (seedable for tests).
var random := RandomNumberGenerator.new()
var _air_ms: int = 0
var _left_ladder_ms: int = -1
## The way the owner jumped off the ladder (−1, 0, 1): the pet hops off the same way.
var _ladder_exit: int = 0
var _direction: int = 0
## The target x and how long it has stayed there.
var _target_x: float = NAN
var _target_still_ms: int = 0
var _tick_ms: int = 0
## The pet's x at the last steering tick (NAN before the first).
var _last_x: float = NAN
## Whether the pet roams on its own (a house set to Roam Freely, its owner there) instead of following.
var roaming: bool = false
## Whether the roam is paused (the house in decoration mode): the pet stands still.
var roam_paused: bool = false
## The pet's fullness (the behavior tree's variable 0).
var fullness: int = 100
## The house pets' behavior tree data (null: the client's built-in default tree) and the tree built from it on the
## first roaming tick.
var roam_behavior: PetBehaviorData
var roam_tree: PetBehaviorTree
## The house's platforms and links, built on the first roaming tick in a map.
var roam_graph: PetRoamGraph
## The target: a platform index and an x on it.
var roam_target_platform: int = -1
var roam_target_x: int = 0
## Whether the target was picked near the owner.
var roam_to_owner: bool = false
## The link being performed (its direction is held in the air, a ladder's is climbed), or null.
var _roam_link: PetRoamGraph.Link
var _was_roaming: bool = false
## The roam's clock: the time the behavior tree has run (it stands still while the roam is paused; assumed).
var _roam_now_ms: int = 0


func _init(physical_space: PhysicalSpace, owner_movement: MovementController) -> void:
	super(physical_space)
	followed = owner_movement


## Starts the pet by its owner, facing like them.
func place_by_owner() -> void:
	place(
		int(followed.x),
		int(followed.y),
		0.0,
		0.0,
		MoveAction.make(MoveAction.STAND, MoveAction.is_facing_left(followed.move_action)),
		followed.foothold,
	)


func update(elapsed_ms: int) -> void:
	_tick_ms = elapsed_ms
	# The roam check comes first (0x141F5AAF0 in CVecCtrlPet::WorkUpdateActive); switching either way resets it.
	if roaming != _was_roaming:
		_was_roaming = roaming
		reset_roam()
		_left_ladder_ms = -1
	if roaming:
		_update_roaming(elapsed_ms)
		return
	if _follow_ladder(elapsed_ms):
		_record_path(elapsed_ms)
		return
	var dx: float = followed.x - x
	var dy: float = followed.y - y
	if (absf(dx) > WARP_X or absf(dy) > WARP_Y) and _is_owner_near_ground():
		_warp()
		_record_path(elapsed_ms)
		return
	_air_ms = 0 if foothold != null else _air_ms + elapsed_ms
	if _air_ms >= AIR_WARP_MS:
		_warp()
		_record_path(elapsed_ms)
		return
	# The pet moves on its owner's shoe (pets.md "Movement" 3).
	attributes.walk_jump = followed.attributes.walk_jump
	var walk_off: bool = _steer()
	_stop_at_map_edge()
	if not walk_off:
		_brake_at_ledge(elapsed_ms)
	super.update(elapsed_ms)
	# The base only picks the action on landing; a pet picks it every update, like an NPC.
	move_action = _resolve_move_action(input_x, 0, move_action)


## Forgets the roam's target and link and starts the behavior tree over: the next roaming tick picks a new target.
func reset_roam() -> void:
	_restart_roam_tree()
	_air_ms = 0


## The tree ended (or the roam is reset): it starts over without a target or a link.
func _restart_roam_tree() -> void:
	if roam_tree != null:
		roam_tree.reset()
	roam_target_platform = -1
	roam_to_owner = false
	_roam_link = null


## A behavior-tree condition's [param variable] ([enum PetBehaviorTree.Variable]; pets.md "House roaming" 11).
func get_roam_variable(variable: int) -> int:
	match variable:
		PetBehaviorTree.Variable.FULLNESS:
			return fullness
		PetBehaviorTree.Variable.ON_LADDER:
			return int(ladder_rope != null)
		PetBehaviorTree.Variable.IN_AIR:
			return int(foothold == null and ladder_rope == null)
		PetBehaviorTree.Variable.OWNER_DISTANCE:
			return int(Vector2(followed.x - x, followed.y - y).length())
		PetBehaviorTree.Variable.OWNER_ON_FOOTHOLD:
			return int(followed.foothold != null)
	return 0


## A roaming update (pets.md "House roaming" 6, 8): put back at the owner after [constant AIR_WARP_MS] in the air (no
## foothold, no ladder) unless the owner is on a ladder; there's no owner-distance warp. Else the behavior tree sets
## the inputs (none while [member roam_paused]) and the pet moves on its owner's shoe at the owner's walk speed. A
## tree that ends, either way, starts over on the next tick.
func _update_roaming(elapsed_ms: int) -> void:
	if roam_graph == null or roam_graph.space != space:
		roam_graph = PetRoamGraph.new(space)
	if roam_tree == null:
		roam_tree = PetBehaviorTree.build(roam_behavior)
	_air_ms = _air_ms + elapsed_ms if foothold == null and ladder_rope == null else 0
	if _air_ms >= AIR_WARP_MS and followed.ladder_rope == null:
		_warp()
		reset_roam()
		_record_path(elapsed_ms)
		return
	attributes.walk_jump = followed.attributes.walk_jump
	attributes.walk_speed = followed.attributes.walk_speed
	input_x = 0
	input_y = 0
	var walk_off: bool = false
	if not roam_paused:
		_roam_now_ms += elapsed_ms
		var result: PetBehaviorTree.Result = roam_tree.tick(self, _roam_now_ms)
		if result == PetBehaviorTree.Result.RUNNING:
			# Heading for or walking off a walk-off link's edge, it doesn't brake there.
			walk_off = _roam_link != null and _roam_link.type == PetRoamGraph.LinkType.WALK_OFF
		else:
			if result == PetBehaviorTree.Result.FAILURE:
				input_x = 0
				input_y = 0
			_restart_roam_tree()
	if ladder_rope != null:
		_climb_roam_ladder()
		move_action = _resolve_move_action(input_x, input_y, move_action)
		_record_path(elapsed_ms)
		return
	if not walk_off:
		_brake_at_ledge(elapsed_ms)
	super.update(elapsed_ms)
	move_action = _resolve_move_action(input_x, 0, move_action)


## Before a target is picked (pets.md "House roaming" 11): on a ladder the pet keeps climbing and in the air it waits
## for the landing; true while it does either.
func _roam_wait_for_ground() -> bool:
	if ladder_rope != null:
		if _roam_link == null or not _roam_link.is_ladder():
			# A ladder without a link (the roam began on one): off at its upper foothold.
			_roam_link = PetRoamGraph.Link.new()
			_roam_link.type = PetRoamGraph.LinkType.LADDER_UP
			_roam_link.direction = -1 if ladder_rope.has_upper_foothold else 1
		input_y = _roam_link.direction
		return true
	if foothold == null:
		input_x = _get_air_direction()
		return true
	_roam_link = null
	return false


## Pick owner target (node type 6): the owner's platform must be the pet's or reachable from it; x is the owner's ±
## [param owner_range], kept [param margin] inside that platform's ends (no room: its center).
func roam_pick_owner(owner_range: int, margin: int) -> PetBehaviorTree.Result:
	if _roam_wait_for_ground():
		return PetBehaviorTree.Result.RUNNING
	var reachable: Array[int] = roam_graph.get_reachable(roam_graph.get_platform_index(foothold))
	var target: int = roam_graph.get_platform_index(followed.foothold)
	if target < 0 or not target in reachable:
		return PetBehaviorTree.Result.FAILURE
	var platform: PetRoamGraph.Platform = roam_graph.platforms[target]
	roam_target_platform = target
	roam_target_x = platform.clamp_inside(int(followed.x) + random.randi_range(-owner_range, owner_range), margin)
	roam_to_owner = true
	return PetBehaviorTree.Result.SUCCESS


## Pick random target (node type 7; pets.md "House roaming" 12): up to [constant ROAM_TARGET_TRIES] spots on random
## reachable platforms, [param margin] inside their ends. A spot is rejected within [param min_distance] of the pet
## on its own platform, farther than [param max_straight] in a straight line, or with a path longer than
## [param max_path] (each limit only when over 0). All rejected: a spot on the pet's own platform within the smaller
## limit of the pet, [param margin] inside the ends; failure with no limit or no such spot.
func roam_pick_random(margin: int, min_distance: int, max_path: int, max_straight: int) -> PetBehaviorTree.Result:
	if _roam_wait_for_ground():
		return PetBehaviorTree.Result.RUNNING
	roam_to_owner = false
	var own: int = roam_graph.get_platform_index(foothold)
	var reachable: Array[int] = roam_graph.get_reachable(own)
	if reachable.is_empty():
		return PetBehaviorTree.Result.FAILURE
	var from := Vector2i(int(x), int(y))
	for attempt: int in ROAM_TARGET_TRIES:
		var index: int = reachable[random.randi_range(0, reachable.size() - 1)]
		var platform: PetRoamGraph.Platform = roam_graph.platforms[index]
		var at: int = platform.get_center()
		if not platform.is_narrow(margin):
			at = random.randi_range(platform.min_x + margin, platform.max_x - margin)
		if index == own and absf(at - x) < min_distance:
			continue
		if max_straight > 0 and Vector2(at - x, platform.height_at(at) - y).length() > max_straight:
			continue
		if max_path > 0:
			var length: int = roam_graph.get_path_length(from, own, index, at)
			if length < 0 or length > max_path:
				continue
		roam_target_platform = index
		roam_target_x = at
		return PetBehaviorTree.Result.SUCCESS
	var limit: int = max_path if max_path > 0 else max_straight
	if max_path > 0 and max_straight > 0:
		limit = mini(max_path, max_straight)
	if limit <= 0:
		return PetBehaviorTree.Result.FAILURE
	var current: PetRoamGraph.Platform = roam_graph.platforms[own]
	var low: int = maxi(from.x - limit, current.min_x + margin)
	var high: int = mini(from.x + limit, current.max_x - margin)
	if low > high:
		return PetBehaviorTree.Result.FAILURE
	roam_target_platform = own
	roam_target_x = random.randi_range(low, high)
	return PetBehaviorTree.Result.SUCCESS


## Move to target (node type 8): climbing (a ladder link's direction), in the air (the link's horizontal direction
## held), or walking: to the target on its platform (arrived within [param arrive_distance]), else to the route's
## first link, which it performs within the link's start distance. Failure when the target is out of reach.
func roam_move(arrive_distance: int) -> PetBehaviorTree.Result:
	if ladder_rope != null:
		input_y = _roam_link.direction if _roam_link != null and _roam_link.is_ladder() else -1
		return PetBehaviorTree.Result.RUNNING
	if foothold == null:
		input_x = _get_air_direction()
		return PetBehaviorTree.Result.RUNNING
	_roam_link = null
	var own: int = roam_graph.get_platform_index(foothold)
	if own == roam_target_platform:
		var dx: float = roam_target_x - x
		if absf(dx) <= arrive_distance:
			return PetBehaviorTree.Result.SUCCESS
		input_x = 1 if dx > 0.0 else -1
		return PetBehaviorTree.Result.RUNNING
	var link: PetRoamGraph.Link = roam_graph.find_first_link(own, roam_target_platform)
	if link == null:
		return PetBehaviorTree.Result.FAILURE
	var spot: float = link.get_spot(x)
	if absf(spot - x) > link.get_start_distance():
		input_x = 1 if spot > x else -1
		# Heading for a walk-off spot by the edge, it doesn't brake there.
		if link.type == PetRoamGraph.LinkType.WALK_OFF:
			_roam_link = link
		return PetBehaviorTree.Result.RUNNING
	_perform_link(link)
	return PetBehaviorTree.Result.RUNNING


## Performs [param link] (the leaf's outputs are an assumption, pets.md "House roaming" 6.2: M): a jump straight up,
## a down-jump, walking on off the edge, grabbing the ladder and climbing, or a jump in the link's direction.
func _perform_link(link: PetRoamGraph.Link) -> void:
	_roam_link = link
	match link.type:
		PetRoamGraph.LinkType.JUMP:
			request_jump()
		PetRoamGraph.LinkType.FALL_DOWN:
			request_down_jump(foothold)
		PetRoamGraph.LinkType.WALK_OFF:
			input_x = link.direction
		PetRoamGraph.LinkType.JUMP_ACROSS:
			input_x = link.direction
			request_jump()
		PetRoamGraph.LinkType.LADDER_UP, PetRoamGraph.LinkType.LADDER_DOWN:
			var ladder: LadderRopeData = space.get_ladder_rope(link.ladder_id)
			if ladder != null:
				var up: bool = link.type == PetRoamGraph.LinkType.LADDER_UP
				_grab_roam_ladder(ladder, mini(ladder.y2, int(y)) if up else ladder.y1)
				input_y = link.direction


## The horizontal direction held in the air: the link being performed's (none for a jump up, a down-jump or a
## ladder).
func _get_air_direction() -> int:
	if _roam_link == null or _roam_link.is_ladder():
		return 0
	return _roam_link.direction


## Takes hold of [param ladder] at [param grab_y] (the roam's ladder links).
func _grab_roam_ladder(ladder: LadderRopeData, grab_y: int) -> void:
	vx = 0.0
	vy = 0.0
	foothold_speed = 0.0
	x = ladder.x
	y = grab_y
	_set_foothold(null, ladder, 0)


## Climbs one tick like the player ([constant PlayerMovementController.CLIMB_STEP] × the walk speed): off the top onto
## its upper foothold, or off the bottom.
func _climb_roam_ladder() -> void:
	var ladder: LadderRopeData = ladder_rope
	y += input_y * PlayerMovementController.CLIMB_STEP * attributes.walk_speed
	if input_y < 0 and y < ladder.y1:
		if ladder.has_upper_foothold:
			y = ladder.y1 - PlayerMovementController.CLIMB_OFF_HEIGHT
			_set_foothold(null, null, 0)
		else:
			y = ladder.y1
	elif input_y > 0 and y > ladder.y2:
		y = ladder.y2 + 1
		_set_foothold(null, null, 0)


## Climbs with the owner while they're on a ladder or rope; true while the pet is on one (pets.md "Movement",
## Ladders; RE 2026-10-28). The first tick the owner is on one and the pet isn't, the pet's warp plays where it was
## and it takes the owner's spot; then it copies the owner, facing their way. Once the owner is off, it shows the jump
## action but stays on the ladder for [constant LADDER_WAIT_MS], then jumps off the way the owner did.
func _follow_ladder(elapsed_ms: int) -> bool:
	if followed.ladder_rope != null:
		var grabbed: bool = ladder_rope == null
		if grabbed:
			warped.emit()
		_left_ladder_ms = -1
		ladder_rope = followed.ladder_rope
		foothold = null
		# On the owner's back it's drawn in the owner's layers: the ladder's layer, as the owner's own (a pet left in
		# a lower layer would hide under the owner and that layer's tiles).
		if ladder_rope.layer != layer:
			layer = ladder_rope.layer
			layer_changed.emit(layer)
		x = followed.x
		y = followed.y
		vx = 0.0
		vy = 0.0
		move_action = MoveAction.make(
			MoveAction.LADDER if ladder_rope.is_ladder else MoveAction.ROPE,
			MoveAction.is_facing_left(followed.move_action),
		)
		if grabbed:
			_air_ms = 0
			_direction = 0
			_record_path_event(MovePath.KIND_SNAP)
		return true
	if ladder_rope == null:
		return false
	var facing_left: bool = MoveAction.is_facing_left(followed.move_action)
	if _left_ladder_ms < 0:
		_left_ladder_ms = 0
		_ladder_exit = 0 if is_zero_approx(followed.vx) else (1 if followed.vx > 0.0 else -1)
	_left_ladder_ms += elapsed_ms
	move_action = MoveAction.make(MoveAction.JUMP, facing_left)
	if _left_ladder_ms < LADDER_WAIT_MS:
		return true
	ladder_rope = null
	_left_ladder_ms = -1
	vx = _ladder_exit * LADDER_HOP_VX
	vy = LADDER_HOP_VY
	_direction = _ladder_exit
	move_action = MoveAction.make(MoveAction.JUMP, _ladder_exit < 0 if _ladder_exit != 0 else facing_left)
	return false


func _warp() -> void:
	place(
		int(followed.x),
		int(followed.y),
		0.0,
		0.0,
		MoveAction.make(MoveAction.STAND, MoveAction.is_facing_left(followed.move_action)),
		followed.foothold,
	)
	_air_ms = 0
	_direction = 0
	_record_path_event(MovePath.KIND_SNAP)
	warped.emit()


## Whether the owner is on the ground or within [constant WARP_GROUND] px above it (a warp waits while the owner is
## high in the air).
func _is_owner_near_ground() -> bool:
	if followed.foothold != null:
		return true
	return space.find_foothold_below(int(followed.x), int(followed.y), int(followed.y) + WARP_GROUND)[0] != null


## Picks the walking direction, speed and jumps for this tick; true when the pet walks off a ledge this tick (no
## braking at the edge).
func _steer() -> bool:
	input_y = 0
	if foothold == null:
		# In the air it keeps its direction until it lands.
		input_x = _direction
		_last_x = x
		return true
	var owner_above: bool = followed.y < y
	var level_or_above: bool = followed.y <= y
	var other_platform: bool = (
		followed.foothold != null and _get_run_start(followed.foothold) != _get_run_start(foothold)
		and followed.y != y and is_nan(drop_x)
	)
	if other_platform:
		# (a) Toward the owner's x; inside the owner's platform, up (a jump) or down (a down-jump) to it.
		var dx: float = followed.x - x
		var platform: Vector2 = _get_run_range(followed.foothold)
		if x >= platform.x and x <= platform.y:
			if owner_above:
				request_jump()
			else:
				request_down_jump(foothold)
		_direction = 0 if absf(dx) < 1.0 else (1 if dx > 0.0 else -1)
		_set_speed(absf(dx), STOP_DISTANCE)
		return _jump_at_ledge(level_or_above)
	var follow_target: float = _get_follow_target()
	var distance: float = absf(follow_target - x)
	var settled: bool = _target_still_ms > SETTLE_MS
	var follow_stop: int = SETTLED_STOP_DISTANCE if settled and x > follow_target else STOP_DISTANCE
	var reach: int = LONG_REACH if pet_id in LONG_RANGE_PETS else REACH
	var toward: int = 1 if follow_target > x else -1
	var moved: bool = not is_nan(_last_x) and int(x) != int(_last_x)
	var step: float = absf(x - _last_x) if not is_nan(_last_x) else 0.0
	# CW's follow decision (pets.md "Movement" 1, Walking; 0x142C16553–0x142C17A41): at or beyond the stop distance a
	# still pet (its integer x unchanged) or a far one (past reach + 20) heads for the target, else it keeps last tick's
	# input; inside the stop distance it stands, except the 3 s creep (still target, over 10 px, moved under 5 px).
	if distance >= follow_stop:
		if (not moved and distance > follow_stop) or distance > reach + REACH_SLACK:
			_direction = toward
	else:
		_direction = 0
		if settled and distance > CREEP_DISTANCE and step < CREEP_RESTART_MOVED:
			_direction = toward
	# Auto Move steers to the drop instead (it stops on it).
	if not is_nan(drop_x):
		var to_drop: float = drop_x - x
		_direction = 0 if absf(to_drop) <= CREEP_DISTANCE else (1 if to_drop > 0.0 else -1)
	_last_x = x
	# The speed's ratio comes from the follow target even while walking to a drop.
	_set_speed(absf(follow_target - x), follow_stop)
	if _direction != 0 and _is_wall_ahead(_direction):
		# (b) A rising wall within reach: hop up.
		request_jump()
	if _is_in_water() and y - followed.y > WATER_BELOW:
		# (d) A swim stroke up toward the owner.
		request_jump()
	return _jump_at_ledge(level_or_above)


## The follow target (pets.md "Movement" 1): [constant AHEAD] px to the side the owner faces. When the ground under
## it is more than [constant TARGET_DROP_LIMIT] px below the owner, it is kept on the owner's platform,
## [constant TARGET_RUN_MARGIN] inside its ends (half its width on a narrower one). It always stays
## [constant MAP_EDGE] inside the map's bounds. Also times how long it has stood still.
func _get_follow_target() -> float:
	var target: float = followed.x + (-AHEAD if MoveAction.is_facing_left(followed.move_action) else AHEAD)
	var ground: Array = space.find_foothold_below(int(target), int(followed.y))
	if followed.foothold != null and (ground[0] == null or int(ground[1]) - followed.y > TARGET_DROP_LIMIT):
		var platform: Vector2 = _get_run_range(followed.foothold)
		@warning_ignore("integer_division")
		var margin: int = mini(TARGET_RUN_MARGIN, int(platform.y - platform.x) / 2)
		target = clampf(target, platform.x + margin, platform.y - margin)
	if space.left + MAP_EDGE <= space.right - MAP_EDGE:
		target = clampf(target, space.left + MAP_EDGE, space.right - MAP_EDGE)
	_target_still_ms = _target_still_ms + _tick_ms if target == _target_x else 0
	_target_x = target
	return target


## At the map's edge the pet's input toward it is dropped for the tick (pets.md "Movement" 1, Map edge): a left
## input at or left of the left bound + [constant MAP_EDGE], a right one at or right of the right bound − it.
func _stop_at_map_edge() -> void:
	if (input_x < 0 and x <= space.left + MAP_EDGE) or (input_x > 0 and x >= space.right - MAP_EDGE):
		input_x = 0


## The walking speed: the owner's walk speed × (1 + r) / 2, r = max(1, [param distance] / [param stop]). CW scales
## only the old half of each position step by r (pets.md "Movement" 1, Speed), so a steady pet moves at that speed;
## the clone scales the walk speed itself (the same steady speed; the speed-up differs a little).
func _set_speed(distance: float, stop: int) -> void:
	var ratio: float = maxf(1.0, distance / stop) if _direction != 0 else 1.0
	attributes.walk_speed = followed.attributes.walk_speed * (1.0 + ratio) / 2.0
	input_x = _direction


## (c) At a ledge or dead end while walking: a jump when [param jump] (the owner level or above), else half the time
## a jump and half the time walking off. True when it walks off.
func _jump_at_ledge(jump: bool) -> bool:
	if _direction == 0 or not _at_ledge(_direction):
		return false
	if jump or random.randf() < 0.5:
		request_jump()
		return false
	return true


## The first foothold of [param on]'s connected run of floors (a platform).
static func _get_run_start(on: Foothold) -> Foothold:
	var start: Foothold = on
	var steps: int = 0
	while start.prev != null and start.prev.is_floor() and start.prev != on and steps < 1000:
		start = start.prev
		steps += 1
	return start


## The x-range (min, max) of [param on]'s connected run of floors.
static func _get_run_range(on: Foothold) -> Vector2:
	var low: float = INF
	var high: float = -INF
	var current: Foothold = _get_run_start(on)
	var steps: int = 0
	while current != null and current.is_floor() and steps < 1000:
		low = minf(low, mini(current.x1, current.x2))
		high = maxf(high, maxi(current.x1, current.x2))
		current = current.next
		steps += 1
		if current == on and steps > 1 and current == _get_run_start(on):
			break
	return Vector2(low, high)


## Whether a wall rising above the pet ends its floor within [constant WALL_AHEAD] px [param toward]. A wall at or
## outside the map's left / right bound doesn't count (pets.md "Movement" 1, Map edge).
func _is_wall_ahead(toward: int) -> bool:
	var forward: bool = (toward > 0) == (foothold.x2 >= foothold.x1)
	var ahead: Foothold = foothold.next if forward else foothold.prev
	if ahead == null or not ahead.is_wall() or mini(ahead.y1, ahead.y2) >= y:
		return false
	if ahead.x1 <= space.left or ahead.x1 >= space.right:
		return false
	return (foothold.length - foothold_distance if forward else foothold_distance) <= WALL_AHEAD


## Whether walking [param toward] would take the pet off the end of its foothold chain.
func _at_ledge(toward: int) -> bool:
	var forward: bool = (toward > 0) == (foothold.x2 >= foothold.x1)
	return _edge_ahead(forward) <= LEDGE_MARGIN


## How far the end of the foothold chain is along the foothold ([param forward]: toward x2), INF when a floor goes on.
func _edge_ahead(forward: bool) -> float:
	var ahead: Foothold = foothold.next if forward else foothold.prev
	if ahead != null and ahead.is_floor():
		return INF
	return foothold.length - foothold_distance if forward else foothold_distance


## The pet never walks off a ledge (pets.md "Movement" 1), its braking slide included: when this update's slide
## would pass the end of its foothold chain, it stops there.
func _brake_at_ledge(elapsed_ms: int) -> void:
	if foothold == null or foothold_speed == 0.0:
		return
	var edge: float = _edge_ahead(foothold_speed > 0.0)
	if edge <= LEDGE_MARGIN + absf(foothold_speed) * elapsed_ms / 1000.0:
		foothold_speed = 0.0
		vx = 0.0
		vy = 0.0


func _resolve_move_action(horizontal: int, _vertical: int, current: int) -> int:
	var facing_left: bool = MoveAction.is_facing_left(current) if horizontal == 0 else horizontal < 0
	if ladder_rope != null:
		return MoveAction.make(MoveAction.LADDER if ladder_rope.is_ladder else MoveAction.ROPE, facing_left)
	if foothold == null:
		return MoveAction.make(MoveAction.JUMP, facing_left)
	return MoveAction.make(MoveAction.WALK if horizontal != 0 else MoveAction.STAND, facing_left)
