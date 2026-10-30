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
## ([PetRoamGraph], [method _run_roam_tree]).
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
## Roam Freely (decomp/spec/pets.md "House roaming (Roam Freely)", RE 2026-10-30): Etc/HousingPetBehavior.img's
## live values. The roam only sets the inputs; the pet moves on its owner's shoe like a following pet.
const ROAM_EDGE_MARGIN: int = PetRoamGraph.EDGE_MARGIN
const ROAM_MIN_TARGET_DIST: int = 40
const ROAM_ARRIVE_DIST: float = 4.0
const ROAM_MOVE_TIMEOUT_MS: int = 20000
const ROAM_OWNER_TARGET_CHANCE: int = 10
const ROAM_OWNER_TARGET_RANGE: int = 80
const ROAM_HUNGRY_OWNER_TARGET_CHANCE: int = 60
const ROAM_HUNGRY_MAX_TARGET_DIST: int = 150
## A random target takes up to this many tries.
const ROAM_TARGET_TRIES: int = 8
const ROAM_IDLE_WEIGHT: int = 70
const ROAM_IDLE_MIN_MS: int = 1000
const ROAM_IDLE_MAX_MS: int = 3000
const ROAM_HOP_WEIGHT: int = 30
const ROAM_HOP_MIN_COUNT: int = 2
const ROAM_HOP_MAX_COUNT: int = 4
const ROAM_HOP_INTERVAL_MS: int = 300
const ROAM_HOP_HUNGRY_RATE: int = 10

## The roam's behavior-tree steps: a sequence; a failure anywhere starts again at [constant PICK] next tick.
enum RoamStep {
	PICK,
	MOVE,
	REST,
}

## A behavior-tree node's result.
enum RoamResult {
	RUNNING,
	SUCCESS,
	FAILURE,
}

## The rest picked for this visit.
enum RoamRest {
	NONE,
	IDLE,
	HOP,
}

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
## Whether the pet is hungry (CPet::IsHungry): it heads for its owner more, roams closer and hops less.
var hungry: bool = false
var roam_step: RoamStep = RoamStep.PICK
var roam_rest: RoamRest = RoamRest.NONE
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
## How long the move step has run, the rest's wait, the hops left and whether a hop is in the air.
var _roam_move_ms: int = 0
var _roam_wait_ms: int = 0
var _roam_hops: int = 0
var _roam_hop_in_air: bool = false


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
	if not walk_off:
		_brake_at_ledge(elapsed_ms)
	super.update(elapsed_ms)
	# The base only picks the action on landing; a pet picks it every update, like an NPC.
	move_action = _resolve_move_action(input_x, 0, move_action)


## Forgets the roam's target, link and rest: the next roaming tick picks a new target.
func reset_roam() -> void:
	roam_step = RoamStep.PICK
	roam_rest = RoamRest.NONE
	roam_target_platform = -1
	roam_to_owner = false
	_roam_link = null
	_roam_move_ms = 0
	_roam_hop_in_air = false
	_air_ms = 0


## A roaming update (pets.md "House roaming" 6, 8): put back at the owner after [constant AIR_WARP_MS] in the air (no
## foothold, no ladder) unless the owner is on a ladder; there's no owner-distance warp. Else the behavior tree sets
## the inputs (none while [member roam_paused]) and the pet moves on its owner's shoe at the owner's walk speed.
func _update_roaming(elapsed_ms: int) -> void:
	if roam_graph == null or roam_graph.space != space:
		roam_graph = PetRoamGraph.new(space)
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
		walk_off = _run_roam_tree(elapsed_ms)
	if ladder_rope != null:
		_climb_roam_ladder()
		move_action = _resolve_move_action(input_x, input_y, move_action)
		_record_path(elapsed_ms)
		return
	if not walk_off:
		_brake_at_ledge(elapsed_ms)
	super.update(elapsed_ms)
	move_action = _resolve_move_action(input_x, 0, move_action)


## One tick of the roam's root sequence: pick a target, move (timed out after [constant ROAM_MOVE_TIMEOUT_MS]),
## rest. A step's success moves on in the same tick; a failure resets the sequence for the next tick; the rest's
## success ends the round. True when the pet walks off a ledge on purpose this tick (no braking).
func _run_roam_tree(elapsed_ms: int) -> bool:
	if roam_step == RoamStep.PICK:
		var picked: RoamResult = _roam_pick()
		if picked == RoamResult.FAILURE:
			reset_roam()
			return false
		if picked == RoamResult.RUNNING:
			return _roam_link != null and _roam_link.type == PetRoamGraph.LinkType.WALK_OFF
		roam_step = RoamStep.MOVE
		_roam_move_ms = 0
	if roam_step == RoamStep.MOVE:
		_roam_move_ms += elapsed_ms
		if _roam_move_ms >= ROAM_MOVE_TIMEOUT_MS:
			input_x = 0
			input_y = 0
			reset_roam()
			return false
		var moved: RoamResult = _roam_move()
		if moved == RoamResult.FAILURE:
			input_x = 0
			input_y = 0
			reset_roam()
			return false
		if moved == RoamResult.RUNNING:
			return _roam_link != null and _roam_link.type == PetRoamGraph.LinkType.WALK_OFF
		input_x = 0
		roam_step = RoamStep.REST
		roam_rest = RoamRest.NONE
	var rested: RoamResult = _roam_rest(elapsed_ms)
	if rested != RoamResult.RUNNING:
		reset_roam()
	return false


## Step 1 (0x142931230): on a ladder it keeps climbing and in the air it waits for the landing; else a target near
## the owner ([constant ROAM_OWNER_TARGET_CHANCE] %, hungry [constant ROAM_HUNGRY_OWNER_TARGET_CHANCE] %) or a random
## one.
func _roam_pick() -> RoamResult:
	if ladder_rope != null:
		if _roam_link == null or not _roam_link.is_ladder():
			# A ladder without a link (the roam began on one): off at its upper foothold.
			_roam_link = PetRoamGraph.Link.new()
			_roam_link.type = PetRoamGraph.LinkType.LADDER_UP
			_roam_link.direction = -1 if ladder_rope.has_upper_foothold else 1
		input_y = _roam_link.direction
		return RoamResult.RUNNING
	if foothold == null:
		input_x = _get_air_direction()
		return RoamResult.RUNNING
	_roam_link = null
	var own: int = roam_graph.get_platform_index(foothold)
	var reachable: Array[int] = roam_graph.get_reachable(own)
	var chance: int = ROAM_HUNGRY_OWNER_TARGET_CHANCE if hungry else ROAM_OWNER_TARGET_CHANCE
	if random.randi() % 100 < chance and _pick_owner_target(reachable):
		return RoamResult.SUCCESS
	roam_to_owner = false
	return RoamResult.SUCCESS if _pick_random_target(own, reachable) else RoamResult.FAILURE


## The owner target (0x14292EA00): the owner's platform must be reachable; x is the owner's ±
## [constant ROAM_OWNER_TARGET_RANGE], kept inside that platform's edge margins.
func _pick_owner_target(reachable: Array[int]) -> bool:
	var target: int = roam_graph.get_platform_index(followed.foothold)
	if target < 0 or not target in reachable:
		return false
	var platform: PetRoamGraph.Platform = roam_graph.platforms[target]
	var offset: int = random.randi_range(-ROAM_OWNER_TARGET_RANGE, ROAM_OWNER_TARGET_RANGE)
	roam_target_platform = target
	roam_target_x = platform.clamp_inside(int(followed.x) + offset)
	roam_to_owner = true
	return true


## The random target (0x14292E740): up to [constant ROAM_TARGET_TRIES] spots on random reachable platforms, none
## within [constant ROAM_MIN_TARGET_DIST] of the pet on its own platform and, hungry, none farther than
## [constant ROAM_HUNGRY_MAX_TARGET_DIST] in a straight line. All failing, a hungry pet takes a spot on its own
## platform within that distance; a fed one fails (and tries again next tick).
func _pick_random_target(own: int, reachable: Array[int]) -> bool:
	for attempt: int in ROAM_TARGET_TRIES:
		var index: int = reachable[random.randi_range(0, reachable.size() - 1)]
		var platform: PetRoamGraph.Platform = roam_graph.platforms[index]
		var at: int = platform.get_center()
		if not platform.is_narrow():
			at = random.randi_range(platform.min_x + ROAM_EDGE_MARGIN, platform.max_x - ROAM_EDGE_MARGIN)
		if index == own and absf(at - x) < ROAM_MIN_TARGET_DIST:
			continue
		if hungry and Vector2(at - x, platform.height_at(at) - y).length() > ROAM_HUNGRY_MAX_TARGET_DIST:
			continue
		roam_target_platform = index
		roam_target_x = at
		return true
	if not hungry:
		return false
	var current: PetRoamGraph.Platform = roam_graph.platforms[own]
	var near: int = int(x) + random.randi_range(-ROAM_HUNGRY_MAX_TARGET_DIST, ROAM_HUNGRY_MAX_TARGET_DIST)
	roam_target_platform = own
	roam_target_x = current.clamp_inside(near)
	return true


## Step 2: climbing (a ladder link's direction), in the air (the link's horizontal direction held), or walking: to
## the target on its platform (arrived within [constant ROAM_ARRIVE_DIST]), else to the route's first link, which it
## performs within the link's start distance.
func _roam_move() -> RoamResult:
	if ladder_rope != null:
		input_y = _roam_link.direction if _roam_link != null and _roam_link.is_ladder() else -1
		return RoamResult.RUNNING
	if foothold == null:
		input_x = _get_air_direction()
		return RoamResult.RUNNING
	_roam_link = null
	var own: int = roam_graph.get_platform_index(foothold)
	if own == roam_target_platform:
		var dx: float = roam_target_x - x
		if absf(dx) <= ROAM_ARRIVE_DIST:
			return RoamResult.SUCCESS
		input_x = 1 if dx > 0.0 else -1
		return RoamResult.RUNNING
	var link: PetRoamGraph.Link = roam_graph.find_first_link(own, roam_target_platform)
	if link == null:
		return RoamResult.FAILURE
	var spot: float = link.get_spot(x)
	if absf(spot - x) > link.get_start_distance():
		input_x = 1 if spot > x else -1
		# Heading for a walk-off spot by the edge, it doesn't brake there.
		if link.type == PetRoamGraph.LinkType.WALK_OFF:
			_roam_link = link
		return RoamResult.RUNNING
	_perform_link(link)
	return RoamResult.RUNNING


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


## Step 3: a weighted pick made once per visit: idle [constant ROAM_IDLE_MIN_MS]–[constant ROAM_IDLE_MAX_MS] ms
## (weight [constant ROAM_IDLE_WEIGHT]) or hop [constant ROAM_HOP_MIN_COUNT]–[constant ROAM_HOP_MAX_COUNT] times
## (weight [constant ROAM_HOP_WEIGHT], hungry × [constant ROAM_HOP_HUNGRY_RATE] %), the first hop at once and each
## next one [constant ROAM_HOP_INTERVAL_MS] ms after the landing. Hopping fails on a ladder.
func _roam_rest(elapsed_ms: int) -> RoamResult:
	if roam_rest == RoamRest.NONE:
		@warning_ignore("integer_division")
		var hop_weight: int = ROAM_HOP_WEIGHT * ROAM_HOP_HUNGRY_RATE / 100 if hungry else ROAM_HOP_WEIGHT
		if random.randi() % (ROAM_IDLE_WEIGHT + hop_weight) < ROAM_IDLE_WEIGHT:
			roam_rest = RoamRest.IDLE
			_roam_wait_ms = random.randi_range(ROAM_IDLE_MIN_MS, ROAM_IDLE_MAX_MS)
		else:
			roam_rest = RoamRest.HOP
			_roam_hops = random.randi_range(ROAM_HOP_MIN_COUNT, ROAM_HOP_MAX_COUNT)
			_roam_wait_ms = 0
			_roam_hop_in_air = false
	if roam_rest == RoamRest.IDLE:
		_roam_wait_ms -= elapsed_ms
		return RoamResult.SUCCESS if _roam_wait_ms <= 0 else RoamResult.RUNNING
	if ladder_rope != null:
		return RoamResult.FAILURE
	if foothold == null:
		return RoamResult.RUNNING
	if _roam_hop_in_air:
		_roam_hop_in_air = false
		if _roam_hops <= 0:
			return RoamResult.SUCCESS
		_roam_wait_ms = ROAM_HOP_INTERVAL_MS
	if _roam_wait_ms > 0:
		_roam_wait_ms -= elapsed_ms
		if _roam_wait_ms > 0:
			return RoamResult.RUNNING
	request_jump()
	_roam_hops -= 1
	_roam_hop_in_air = true
	return RoamResult.RUNNING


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
		# a lower layer was hidden under the owner and that layer's tiles; the user, 2026-10-29).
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


## The follow target: [constant AHEAD] px to the side the owner faces, kept on the owner's platform when the ground
## under it is more than [constant TARGET_DROP_LIMIT] px below the owner. Also times how long it has stood still.
func _get_follow_target() -> float:
	var target: float = followed.x + (-AHEAD if MoveAction.is_facing_left(followed.move_action) else AHEAD)
	var ground: Array = space.find_foothold_below(int(target), int(followed.y))
	if followed.foothold != null and (ground[0] == null or int(ground[1]) - followed.y > TARGET_DROP_LIMIT):
		var platform: Vector2 = _get_run_range(followed.foothold)
		target = clampf(target, platform.x, platform.y)
	_target_still_ms = _target_still_ms + _tick_ms if target == _target_x else 0
	_target_x = target
	return target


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


## Whether a wall rising above the pet ends its floor within [constant WALL_AHEAD] px [param toward].
func _is_wall_ahead(toward: int) -> bool:
	var forward: bool = (toward > 0) == (foothold.x2 >= foothold.x1)
	var ahead: Foothold = foothold.next if forward else foothold.prev
	if ahead == null or not ahead.is_wall() or mini(ahead.y1, ahead.y2) >= y:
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
