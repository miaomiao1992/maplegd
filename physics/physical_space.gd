## The collision world of a map: its footholds, ladders/ropes and bounds (the client's CWvsPhysicalSpace2D).
class_name PhysicalSpace
extends RefCounted

## Size of the spatial-hash cells used to find footholds near a segment.
const CELL_SIZE: int = 256
## How far to the side of a ladder or rope the character can be and still grab it.
const LADDER_REACH: int = 20
const V83_LADDER_REACH: int = 10
## A cell without footholds (read only, shared by the queries).
const NO_FOOTHOLDS: Array = []

## Global physics constants every [MovementController] in this space uses.
var constants: PhysicsConstants
## Field attributes used everywhere no water area overrides them.
var default_field_attributes: FieldAttributes = FieldAttributes.new()
## The map's field limit flags ([member MapInfoData.field_limit]).
var field_limit: int = 0
## The map's "limitSpeedAndJump" level: 1 makes characters ignore their speed and jump stats.
var speed_jump_limit: int = 0
## Footholds by id.
var footholds: Dictionary = { }
## Ladders and ropes in id order (the order the client searches them).
var ladder_ropes: Array[LadderRopeData] = []
## Movement bounds ("MBR"); objects are clamped to left/right/top. Bottom marks falling out of the map.
var left: int = 0x7FFFFFFF
var top: int = 0x7FFFFFFF
var right: int = -0x80000000
var bottom: int = -0x80000000
## Lowest foothold group that holds footholds; its walls block every object.
var base_group: int = 0

## Foothold groups in the order their first foothold is stored (v83 space +56; flying mobs pick from it).
var group_order: Array[int] = []
## Footholds of each group in stored order, by group (v83 space +60).
var group_footholds: Dictionary = { }

## Horizontal extent [min x, max x] of each foothold group, by group.
var _group_ranges: Dictionary = { }
## Foothold arrays by cell key.
var _cells: Dictionary = { }
## Range of cells that hold any foothold; queries never look outside it.
var _min_cell := Vector2i(0x7FFFFFFF, 0x7FFFFFFF)
var _max_cell := Vector2i(-0x80000000, -0x80000000)
## The latest [method find_footholds] query's number: a foothold it collected holds it in
## [member Foothold.query_stamp], so one spanning several cells is collected once.
var _query_stamp: int = 0


func _init(map: MapData, physics_constants: PhysicsConstants) -> void:
	constants = physics_constants
	for data: FootholdData in map.footholds:
		var foothold := Foothold.new(data)
		footholds[foothold.id] = foothold
		_include_in_bounds(foothold)
		_insert(foothold)
		if not group_footholds.has(foothold.group):
			group_order.append(foothold.group)
			group_footholds[foothold.group] = []
		group_footholds[foothold.group].append(foothold)
	for data: FootholdData in map.footholds:
		var foothold: Foothold = footholds[data.id]
		foothold.prev = footholds.get(data.prev_id)
		foothold.next = footholds.get(data.next_id)
	if map.info != null and map.info.view_range_limits_movement:
		_apply_view_range(map.info)
	base_group = _group_ranges.keys().min() if not _group_ranges.is_empty() else 0
	ladder_ropes.assign(map.ladder_ropes)
	ladder_ropes.sort_custom(
		func(a: LadderRopeData, b: LadderRopeData) -> bool:
			return a.id < b.id,
	)
	if map.info != null:
		_apply_field_info(map.info)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# Footholds reference each other in cycles; break them so they can be freed.
		for foothold: Foothold in footholds.values():
			foothold.prev = null
			foothold.next = null


## Returns the foothold with [param id], or null.
func get_foothold(id: int) -> Foothold:
	return footholds.get(id)


## Returns the ladder or rope with [param id], or null.
func get_ladder_rope(id: int) -> LadderRopeData:
	for ladder: LadderRopeData in ladder_ropes:
		if ladder.id == id:
			return ladder
	return null


## Returns [min x, max x] of foothold group [param group].
func get_group_range(group: int) -> Vector2i:
	return _group_ranges.get(group, Vector2i(0x7FFFFFFF, -0x80000000))


## Returns the field attributes in effect at ([param x], [param y]).
func get_field_attributes(_x: int, _y: int) -> FieldAttributes:
	return default_field_attributes


## Returns every foothold whose bounding box overlaps the box spanned by the two points, in id order.
func find_footholds(x1: int, y1: int, x2: int, y2: int) -> Array[Foothold]:
	var min_x: int = mini(x1, x2)
	var max_x: int = maxi(x1, x2)
	var min_y: int = mini(y1, y2)
	var max_y: int = maxi(y1, y2)
	_query_stamp += 1
	var result: Array[Foothold] = []
	var first_cell := Vector2i(maxi(_cell_of(min_x), _min_cell.x), maxi(_cell_of(min_y), _min_cell.y))
	var last_cell := Vector2i(mini(_cell_of(max_x), _max_cell.x), mini(_cell_of(max_y), _max_cell.y))
	for cell_x: int in range(first_cell.x, last_cell.x + 1):
		for cell_y: int in range(first_cell.y, last_cell.y + 1):
			for foothold: Foothold in _cells.get(Vector2i(cell_x, cell_y), NO_FOOTHOLDS):
				if foothold.query_stamp == _query_stamp:
					continue
				if (
					mini(foothold.x1, foothold.x2) <= max_x and maxi(foothold.x1, foothold.x2) >= min_x
					and mini(foothold.y1, foothold.y2) <= max_y and maxi(foothold.y1, foothold.y2) >= min_y
				):
					foothold.query_stamp = _query_stamp
					result.append(foothold)
	result.sort_custom(_is_lower_id)
	return result


## Returns the nearest floor at or below ([param x], [param y]) and its height, as
## [code][foothold, y][/code]; the foothold is null when there is none ([method floor_below] without the array).
func find_foothold_below(x: int, y: int, max_y: int = 0x7FFFFFFF) -> Array:
	var best: Foothold = floor_below(x, y, max_y)
	return [best, best.height_at(x) if best != null else max_y]


## The nearest floor at or below ([param x], [param y]) above [param max_y] (its height is
## [method Foothold.height_at] x), or null. Of floors at the same height the lowest id wins, as in id order.
func floor_below(x: int, y: int, max_y: int = 0x7FFFFFFF) -> Foothold:
	var best: Foothold = null
	var best_y: int = max_y
	var min_x: int = x - 1
	var max_x: int = x + 1
	var low: int = mini(y - 1, max_y)
	var high: int = maxi(y - 1, max_y)
	var first_cell := Vector2i(maxi(_cell_of(min_x), _min_cell.x), maxi(_cell_of(low), _min_cell.y))
	var last_cell := Vector2i(mini(_cell_of(max_x), _max_cell.x), mini(_cell_of(high), _max_cell.y))
	for cell_x: int in range(first_cell.x, last_cell.x + 1):
		for cell_y: int in range(first_cell.y, last_cell.y + 1):
			for foothold: Foothold in _cells.get(Vector2i(cell_x, cell_y), NO_FOOTHOLDS):
				if not (foothold.x1 < foothold.x2 and foothold.x1 <= x and foothold.x2 >= x):
					continue
				if not (
					mini(foothold.y1, foothold.y2) <= high and maxi(foothold.y1, foothold.y2) >= low
					and foothold.x1 <= max_x and foothold.x2 >= min_x
				):
					continue
				var height: int = foothold.height_at(x)
				if height >= y and (height < best_y or (height == best_y and best != null and foothold.id < best.id)):
					best = foothold
					best_y = height
	return best


## Returns the nearest floor at or above ([param x], [param y]) and its height, as
## [code][foothold or null, height][/code] (v83 0xA4549D; only floors, i.e. x1 < x2). With [param min_y] only
## floors lower than it count (Classic World's CWvsPhysicalSpace2D::FindFootholdAbove 0x142E626B0).
## [method floor_at_or_above] without the array.
func find_floor_at_or_above(x: int, y: int, min_y: int = -0x80000000) -> Array:
	var best: Foothold = floor_at_or_above(x, y, min_y)
	return [best, best.height_at(x) if best != null else min_y]


## The nearest floor at or above ([param x], [param y]) below [param min_y] (its height is
## [method Foothold.height_at] x), or null (see [method find_floor_at_or_above]). Of floors at the same height the
## lowest id wins, as in id order.
func floor_at_or_above(x: int, y: int, min_y: int = -0x80000000) -> Foothold:
	var best: Foothold = null
	var best_y: int = min_y
	var min_x: int = x - 1
	var max_x: int = x + 1
	var low: int = mini(_min_cell.y * CELL_SIZE, y + 1)
	var high: int = maxi(_min_cell.y * CELL_SIZE, y + 1)
	var first_cell := Vector2i(maxi(_cell_of(min_x), _min_cell.x), maxi(_cell_of(low), _min_cell.y))
	var last_cell := Vector2i(mini(_cell_of(max_x), _max_cell.x), mini(_cell_of(high), _max_cell.y))
	for cell_x: int in range(first_cell.x, last_cell.x + 1):
		for cell_y: int in range(first_cell.y, last_cell.y + 1):
			for foothold: Foothold in _cells.get(Vector2i(cell_x, cell_y), NO_FOOTHOLDS):
				if not (foothold.x1 < foothold.x2 and foothold.x1 <= x and foothold.x2 >= x):
					continue
				if not (
					mini(foothold.y1, foothold.y2) <= high and maxi(foothold.y1, foothold.y2) >= low
					and foothold.x1 <= max_x and foothold.x2 >= min_x
				):
					continue
				var height: int = foothold.height_at(x)
				if height <= y and (height > best_y or (height == best_y and best != null and foothold.id < best.id)):
					best = foothold
					best_y = height
	return best


## Where the line from ([param x0], [param y0]) to ([param x1], [param y1]) first crosses a foothold that blocks
## it, as [code][Vector2i][/code]; empty when nothing does (Classic World's IsLineClear 0x142E66C50, v83
## 0xA457D0). A foothold blocks the line like a path landing on it: crossing it from above (or from a wall's
## open side), shared corners only when the line really passes them. Floors always count; walls and ceilings
## only when they are of group 0 or [param group] (the shooter's).
func find_line_block(x0: int, y0: int, x1: int, y1: int, group: int) -> Array:
	var dx: int = x1 - x0
	var dy: int = y1 - y0
	if dx == 0 and dy == 0:
		return []
	var best_numerator: int = 2
	var best_denominator: int = 1
	var blocked: bool = false
	for candidate: Foothold in find_footholds(x0, y0, x1, y1):
		if not (candidate.is_floor() or candidate.group == 0 or candidate.group == group):
			continue
		var side_start: int = candidate.side_of(x0, y0)
		var side_end: int = candidate.side_of(x1, y1)
		if side_start > 0 or side_end < 0 or (side_start == 0 and side_end == 0):
			continue
		var cross_start: int = dx * (candidate.y1 - y0) - dy * (candidate.x1 - x0)
		var cross_end: int = dx * (candidate.y2 - y0) - dy * (candidate.x2 - x0)
		if cross_start * cross_end > 0:
			continue
		if cross_start != 0 and cross_end == 0:
			if candidate.next == null or not Foothold.passes_corner(candidate, candidate.next, x1, y1):
				continue
		elif cross_start == 0:
			if candidate.prev == null or not Foothold.passes_corner(candidate.prev, candidate, x1, y1):
				continue
		var segment_x: int = candidate.x2 - candidate.x1
		var segment_y: int = candidate.y2 - candidate.y1
		var denominator: int = absi(dx * segment_y - dy * segment_x)
		var numerator: int = absi(
			candidate.x1 * candidate.y2 + y0 * segment_x - x0 * segment_y - candidate.y1 * candidate.x2
		)
		if best_numerator * denominator - best_denominator * numerator > 0:
			best_numerator = numerator
			best_denominator = denominator
			blocked = true
	if not blocked:
		return []
	var ratio: float = float(best_numerator) / float(best_denominator)
	return [Vector2i(int(dx * ratio + x0), int(dy * ratio + y0))]


## Returns the first ladder or rope crossing the box spanned by the two points, widened by
## [constant LADDER_REACH] horizontally (Classic World 0x142E673F0: 20 px; v83 0xA45B03: 10 px), or null.
func find_ladder_rope(x1: int, y1: int, x2: int, y2: int) -> LadderRopeData:
	var reach: int = LADDER_REACH if ClientRules.classic_world else V83_LADDER_REACH
	var min_x: int = mini(x1, x2) - reach
	var max_x: int = maxi(x1, x2) + reach
	var min_y: int = mini(y1, y2)
	var max_y: int = maxi(y1, y2)
	for ladder: LadderRopeData in ladder_ropes:
		if min_x <= ladder.x and ladder.x <= max_x and min_y <= ladder.y2 and ladder.y1 <= max_y:
			return ladder
	return null


func _include_in_bounds(foothold: Foothold) -> void:
	var min_x: int = mini(foothold.x1, foothold.x2)
	var max_x: int = maxi(foothold.x1, foothold.x2)
	var min_y: int = mini(foothold.y1, foothold.y2)
	var max_y: int = maxi(foothold.y1, foothold.y2)
	left = mini(left, min_x + 30)
	right = maxi(right, max_x - 30)
	top = mini(top, min_y - 300)
	bottom = maxi(bottom, max_y + 10)
	var group_range: Vector2i = get_group_range(foothold.group)
	_group_ranges[foothold.group] = Vector2i(mini(group_range.x, min_x), maxi(group_range.y, max_x))


## Narrows the bounds to the map's view range (v83, maps with "VRLimit"). Like the client, an edge only
## counts when it is non-zero.
func _apply_view_range(info: MapInfoData) -> void:
	if info.view_range_left != 0:
		left = maxi(left, info.view_range_left + 20)
	if info.view_range_right != 0:
		right = mini(right, info.view_range_right - 20)
	if info.view_range_top != 0:
		top = maxi(top, info.view_range_top + 65)
	if info.view_range_bottom != 0:
		bottom = mini(bottom, info.view_range_bottom)


func _apply_field_info(info: MapInfoData) -> void:
	field_limit = info.field_limit
	speed_jump_limit = int(info.properties.get("limitSpeedAndJump", 0))
	if info.field_speed > 0.0:
		default_field_attributes.walk = info.field_speed
	if info.swim:
		default_field_attributes.fly = -1.0


func _insert(foothold: Foothold) -> void:
	var min_cell := Vector2i(_cell_of(mini(foothold.x1, foothold.x2)), _cell_of(mini(foothold.y1, foothold.y2)))
	var max_cell := Vector2i(_cell_of(maxi(foothold.x1, foothold.x2)), _cell_of(maxi(foothold.y1, foothold.y2)))
	_min_cell = _min_cell.min(min_cell)
	_max_cell = _max_cell.max(max_cell)
	for cell_x: int in range(min_cell.x, max_cell.x + 1):
		for cell_y: int in range(min_cell.y, max_cell.y + 1):
			var key := Vector2i(cell_x, cell_y)
			if not _cells.has(key):
				_cells[key] = []
			_cells[key].append(foothold)


static func _is_lower_id(a: Foothold, b: Foothold) -> bool:
	return a.id < b.id


static func _cell_of(coordinate: int) -> int:
	return floori(coordinate / float(CELL_SIZE))
