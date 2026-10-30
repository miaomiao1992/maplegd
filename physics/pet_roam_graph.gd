## Roam Freely's platform graph (decomp/spec/pets.md "House roaming (Roam Freely)" 3–5; RE 2026-10-30, 0x14292EF90,
## 0x14292F400, 0x14292E3F0): built on entering the house. A platform is a chain of connected floors; links join
## platforms by a jump up, a down-jump, a walk off an end, a jump across a gap or a ladder with an upper foothold.
## Routes are breadth-first (fewest links), taking the first link of the path; ties go to the link built first.
class_name PetRoamGraph
extends RefCounted

enum LinkType {
	JUMP = 0,
	FALL_DOWN = 1,
	WALK_OFF = 2,
	LADDER_UP = 3,
	LADDER_DOWN = 4,
	JUMP_ACROSS = 5,
}

## Etc/HousingPetBehavior.img's live values (pets.md "House roaming" 2).
const EDGE_MARGIN: int = 15
const SCAN_STEP: int = 15
const JUMP_REACH: int = 60
const SIDE_MAX_GAP: int = 60
const SIDE_START_OFFSET: int = 8
const FALL_MAX_HEIGHT: int = 2000
const LADDER_SNAP: int = 20
## A platform follows prev / next links this far each way.
const CHAIN_LIMIT: int = 1024
## A walk-off link probes for the platform below this far past the end, and starts this far inside it.
const WALK_OFF_PROBE: int = 8
const WALK_OFF_SPOT: int = 2


## A chain of connected floors.
class Platform:
	var index: int = 0
	## Its floors, left to right.
	var footholds: Array[Foothold] = []
	var min_x: int = 0
	var max_x: int = 0
	## The links that leave it, in build order.
	var links: Array[Link] = []


	## The platform's height at [param at] (clamped to its ends).
	func height_at(at: int) -> int:
		var clamped: int = clampi(at, min_x, max_x)
		for foothold: Foothold in footholds:
			if foothold.x1 <= clamped and clamped <= foothold.x2:
				return foothold.height_at(clamped)
		return footholds[0].y1


	func get_center() -> int:
		@warning_ignore("integer_division")
		return (min_x + max_x) / 2


	## Whether there is room for a spot [constant EDGE_MARGIN] inside both ends.
	func is_narrow() -> bool:
		return max_x - min_x <= 2 * EDGE_MARGIN


	## [param at] kept [constant EDGE_MARGIN] inside the ends (the center on a narrow platform).
	func clamp_inside(at: int) -> int:
		if is_narrow():
			return get_center()
		return clampi(at, min_x + EDGE_MARGIN, max_x - EDGE_MARGIN)


	func get_left_end() -> Foothold:
		return footholds[0]


	func get_right_end() -> Foothold:
		return footholds[footholds.size() - 1]


## One way from a platform to another.
class Link:
	var type: LinkType = LinkType.JUMP
	var target: int = 0
	## The x range the link starts from.
	var low: int = 0
	var high: int = 0
	## Its horizontal direction (−1, 0, 1); for ladders the climbing direction (−1 up, 1 down).
	var direction: int = 0
	var ladder_id: int = -1


	## How close the pet must be to the link's range to perform it ([code]jump/startDist[/code],
	## [code]fall/startDist[/code], [code]ladder/startDist[/code]: all 3).
	func get_start_distance() -> int:
		return 3


	## The spot in the range nearest [param at].
	func get_spot(at: float) -> float:
		return clampf(at, low, high)


	func is_ladder() -> bool:
		return type == LinkType.LADDER_UP or type == LinkType.LADDER_DOWN


var space: PhysicalSpace
var platforms: Array[Platform] = []
## Foothold id → platform index.
var _platform_of: Dictionary[int, int] = { }


func _init(physical_space: PhysicalSpace) -> void:
	space = physical_space
	_build_platforms()
	for platform: Platform in platforms:
		_build_links(platform)
	_build_ladder_links()


## The index of the platform holding [param on], −1 for none.
func get_platform_index(on: Foothold) -> int:
	if on == null:
		return -1
	return _platform_of.get(on.id, -1)


## The first link of the shortest route from platform [param from] to [param to] (null when it's the same platform
## or out of reach).
func find_first_link(from: int, to: int) -> Link:
	if from < 0 or to < 0 or from == to:
		return null
	var first: Array[Link] = []
	first.resize(platforms.size())
	var visited: Array[bool] = []
	visited.resize(platforms.size())
	visited[from] = true
	var queue: Array[int] = [from]
	var head: int = 0
	while head < queue.size():
		var current: int = queue[head]
		head += 1
		for link: Link in platforms[current].links:
			if visited[link.target]:
				continue
			visited[link.target] = true
			first[link.target] = link if current == from else first[current]
			if link.target == to:
				return first[to]
			queue.append(link.target)
	return null


## Every platform reachable from [param from] (itself first), in breadth-first order.
func get_reachable(from: int) -> Array[int]:
	var result: Array[int] = []
	if from < 0:
		return result
	var visited: Array[bool] = []
	visited.resize(platforms.size())
	visited[from] = true
	result.append(from)
	var head: int = 0
	while head < result.size():
		for link: Link in platforms[result[head]].links:
			if not visited[link.target]:
				visited[link.target] = true
				result.append(link.target)
		head += 1
	return result


func _build_platforms() -> void:
	var ids: Array = space.footholds.keys()
	ids.sort()
	for id: int in ids:
		var start: Foothold = space.footholds[id]
		if not start.is_floor() or _platform_of.has(start.id):
			continue
		var platform := Platform.new()
		platform.index = platforms.size()
		var chain: Array[Foothold] = [start]
		var current: Foothold = start.prev
		while current != null and current.is_floor() and chain.size() <= CHAIN_LIMIT and not current in chain:
			chain.push_front(current)
			current = current.prev
		var back: int = chain.size()
		current = start.next
		while current != null and current.is_floor() and chain.size() - back < CHAIN_LIMIT and not current in chain:
			chain.append(current)
			current = current.next
		platform.footholds = chain
		platform.min_x = 0x7FFFFFFF
		platform.max_x = -0x80000000
		for foothold: Foothold in chain:
			_platform_of[foothold.id] = platform.index
			platform.min_x = mini(platform.min_x, foothold.x1)
			platform.max_x = maxi(platform.max_x, foothold.x2)
		platforms.append(platform)


func _get_samples(platform: Platform) -> Array[int]:
	var samples: Array[int] = []
	if platform.is_narrow():
		samples.append(platform.get_center())
		return samples
	var at: int = platform.min_x + EDGE_MARGIN
	while at <= platform.max_x - EDGE_MARGIN:
		samples.append(at)
		at += SCAN_STEP
	return samples


func _build_links(platform: Platform) -> void:
	for at: int in _get_samples(platform):
		var height: int = platform.height_at(at)
		# 0: a platform above within the jump's reach, covering this x inside its edge margins.
		for other: Platform in platforms:
			if other == platform or other.is_narrow():
				continue
			if at < other.min_x + EDGE_MARGIN or at > other.max_x - EDGE_MARGIN:
				continue
			var rise: int = height - other.height_at(at)
			if rise > 0 and rise <= JUMP_REACH:
				_add_spot(platform, LinkType.JUMP, other.index, at, 0)
		# 1: the first floor below, a down-jump through.
		var below: int = get_platform_index(space.floor_below(at, height + 1, height + FALL_MAX_HEIGHT))
		if below >= 0 and below != platform.index:
			_add_spot(platform, LinkType.FALL_DOWN, below, at, 0)
	# 2: walking off an open end onto the platform below.
	for direction: int in [-1, 1]:
		if _is_walled(platform, direction):
			continue
		var edge: int = platform.min_x if direction < 0 else platform.max_x
		var edge_height: int = platform.height_at(edge)
		var probe: int = edge + WALK_OFF_PROBE * direction
		var below: int = get_platform_index(space.floor_below(probe, edge_height, edge_height + FALL_MAX_HEIGHT))
		if below >= 0 and below != platform.index:
			_add_spot(platform, LinkType.WALK_OFF, below, edge - WALK_OFF_SPOT * direction, direction)
	# 5: a jump across a gap to the facing end of another platform.
	for direction: int in [-1, 1]:
		if _is_walled(platform, direction):
			continue
		var edge: int = platform.min_x if direction < 0 else platform.max_x
		var edge_height: int = platform.height_at(edge)
		for other: Platform in platforms:
			if other == platform or _is_walled(other, -direction):
				continue
			var facing: int = other.max_x if direction < 0 else other.min_x
			var gap: int = (facing - edge) * direction
			if gap <= 0 or gap > SIDE_MAX_GAP:
				continue
			var drop: int = other.height_at(facing) - edge_height
			if drop < -JUMP_REACH or drop > FALL_MAX_HEIGHT:
				continue
			var start: int = clampi(edge - SIDE_START_OFFSET * direction, platform.min_x, platform.max_x)
			_add_spot(platform, LinkType.JUMP_ACROSS, other.index, start, direction)


## 3 / 4: every enabled ladder or rope with an upper foothold joins the platform at its bottom and the one at its top.
func _build_ladder_links() -> void:
	for ladder: LadderRopeData in space.ladder_ropes:
		if not ladder.has_upper_foothold:
			continue
		var bottom: int = get_platform_index(space.floor_below(ladder.x, ladder.y2 - 1, ladder.y2 - 1 + LADDER_SNAP))
		var top_from: int = ladder.y1 - LADDER_SNAP
		var top: int = get_platform_index(space.floor_below(ladder.x, top_from, top_from + 2 * LADDER_SNAP))
		if bottom < 0 or top < 0 or bottom == top:
			continue
		var up := Link.new()
		up.type = LinkType.LADDER_UP
		up.target = top
		up.low = ladder.x
		up.high = ladder.x
		up.direction = -1
		up.ladder_id = ladder.id
		platforms[bottom].links.append(up)
		var down := Link.new()
		down.type = LinkType.LADDER_DOWN
		down.target = bottom
		down.low = ladder.x
		down.high = ladder.x
		down.direction = 1
		down.ladder_id = ladder.id
		platforms[top].links.append(down)


## Adds a spot, merged into a link of the same type and target when within [constant SCAN_STEP] of its range.
func _add_spot(platform: Platform, type: LinkType, target: int, at: int, direction: int) -> void:
	for link: Link in platform.links:
		if link.type != type or link.target != target or link.direction != direction:
			continue
		if at >= link.low - SCAN_STEP and at <= link.high + SCAN_STEP:
			link.low = mini(link.low, at)
			link.high = maxi(link.high, at)
			return
	var link := Link.new()
	link.type = type
	link.target = target
	link.low = at
	link.high = at
	link.direction = direction
	platform.links.append(link)


## Whether a wall rising above the platform's end closes it on side [param direction].
func _is_walled(platform: Platform, direction: int) -> bool:
	var end: Foothold = platform.get_left_end() if direction < 0 else platform.get_right_end()
	var beyond: Foothold = end.prev if direction < 0 else end.next
	if beyond == null or not beyond.is_wall():
		return false
	var end_height: int = end.y1 if direction < 0 else end.y2
	return mini(beyond.y1, beyond.y2) < end_height
