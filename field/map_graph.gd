## The maps as a network for the dev tools' map viewer ([MapViewer]; clone-only): one [MapGraph.MapNode] per map
## with what the viewer shows of it (its minimap picture, portals, NPCs and mob spawns), read from the maps as the
## game loads them (their scenes), and where each sits on the viewer's canvas. Loading every map takes seconds, so
## [method load_some] does it a slice at a time and the result is kept for the session.
## [br]The layout follows the portals in two steps. First each map is placed next to the first neighbor that reaches
## it: one reached through a portal on another's right side goes to its right with the two portals facing each
## other, pushed further out while it would cover a placed map. Then the whole network is relaxed ([method _relax]):
## every link pulls its two portals toward a short gap, mostly along the line they are on and a little toward the
## side its portal is on, while maps that touch push each other apart, so a map settles between all its neighbors
## instead of next to one of them. Maps no portal leads to (other islands, instanced maps) start rows of their own
## below.
class_name MapGraph
extends RefCounted


## One map of the network.
class MapNode:
	extends RefCounted
	var id: int = 0
	var map_name: String = ""
	var street_name: String = ""
	var town: bool = false
	## The minimap picture (null when the map has none) and the picture's size on the canvas.
	var picture: Texture2D
	var size := Vector2(120, 60)
	## World point → picture point: (world + center) / scale.
	var center := Vector2.ZERO
	var scale: float = 16.0
	## Each {"name", "at" (world), "type", "target_map", "target_name", "script"}.
	var portals: Array[Dictionary] = []
	## Each {"id", "at" (world)}; mobs also by template id → spawn count.
	var npcs: Array[Dictionary] = []
	var mobs: Array[Dictionary] = []
	var mob_counts: Dictionary[int, int] = { }
	## The picture's top-left on the canvas ([method MapGraph.layout]).
	var position := Vector2.ZERO
	var placed: bool = false


	## World point [param at] on the canvas.
	func to_canvas(at: Vector2) -> Vector2:
		return position + to_picture(at)


	## World point [param at] in the picture.
	func to_picture(at: Vector2) -> Vector2:
		return (at + center) / scale


	## Picture point [param at] in the world.
	func to_world(at: Vector2) -> Vector2:
		return at * scale - center


	func get_rect() -> Rect2:
		return Rect2(position, size)


## A portal link between two maps: the canvas line runs from the portal to its target portal (the target map's
## middle when it has no such portal).
class Link:
	extends RefCounted
	var from_map: int = 0
	var to_map: int = 0
	var from_at := Vector2.ZERO
	var to_at := Vector2.ZERO


## The index file naming every map.
const MAP_INDEX: String = "maps"
## A map without a minimap is drawn from its footholds' extent at this scale, with this margin (world px).
const DEFAULT_SCALE: float = 16.0
const EXTENT_MARGIN: float = 160.0
const MIN_SIZE := Vector2(60, 30)
## The room kept around a map for its labels and between two maps (canvas px).
const LABEL_ROOM := Vector2(0, 34)
const GAP: float = 70.0
const PUSH_STEP: float = 40.0
const TITLE_CHAR_WIDTH: float = 7.0
## The relaxing ([method _relax]): how many rounds, how far a map moves toward its links' wish each round, how much
## of a link's wish is "on my portal's side" rather than "wherever you are, but close", and the rounds of pushing
## apart alone that end it.
const RELAX_ROUNDS: int = 300
const RELAX_STEP: float = 0.5
const SIDE_BIAS: float = 0.3
const SEPARATE_ROUNDS: int = 60
const MAX_PUSHES: int = 400
## Rows of maps nothing leads to: the gap between them and the row's width.
const ROW_GAP: float = 120.0
const ROW_WIDTH: float = 6000.0
## A portal type that never shows (the spawn points).
const SPAWN_POINT_TYPE: int = 0
## "No map" in a portal's target.
const NO_MAP: int = 999999999

## The session's graph per asset root (the maps don't change while the game runs).
static var _shared: Dictionary[String, MapGraph] = { }

var nodes: Dictionary[int, MapNode] = { }
var links: Array[Link] = []
## Every map id to load, and how many are done.
var _ids: Array[int] = []
var _loaded: int = 0
var _laid_out: bool = false


## The session's graph for the current asset root (loading not started).
static func get_shared() -> MapGraph:
	if not _shared.has(Assets.root):
		_shared[Assets.root] = MapGraph.new()
	return _shared[Assets.root]


## A graph of [param of_nodes] alone, laid out (nothing left to load).
static func from_nodes(of_nodes: Array[MapNode]) -> MapGraph:
	var graph := MapGraph.new()
	for node: MapNode in of_nodes:
		graph.nodes[node.id] = node
		graph._ids.append(node.id)
	graph._loaded = of_nodes.size()
	graph.layout()
	return graph


## How many maps there are, and how many are loaded.
func get_total() -> int:
	_list_maps()
	return _ids.size()


func get_loaded() -> int:
	return _loaded


## Whether every map is loaded and placed.
func is_ready() -> bool:
	return _laid_out


## Loads maps for up to [param budget_ms], then lays the graph out once all are in. Returns [method is_ready].
func load_some(budget_ms: int) -> bool:
	_list_maps()
	var until: int = Time.get_ticks_msec() + budget_ms
	while _loaded < _ids.size() and Time.get_ticks_msec() < until:
		var data: MapData = Assets.map(_ids[_loaded])
		if data != null:
			nodes[_ids[_loaded]] = make_node(data)
		_loaded += 1
	if _loaded >= _ids.size() and not _laid_out:
		layout()
	return _laid_out


## [param data]'s node (not placed).
static func make_node(data: MapData) -> MapNode:
	var node := MapNode.new()
	node.id = data.id
	node.map_name = data.map_name
	node.street_name = data.street_name
	node.town = data.info != null and data.info.town
	var minimap: MinimapData = data.minimap
	if minimap != null and minimap.canvas != null and minimap.canvas.texture != null:
		node.picture = minimap.canvas.texture
		node.size = node.picture.get_size()
		node.center = Vector2(minimap.center_x, minimap.center_y)
		node.scale = float(1 << minimap.mag)
	else:
		var extent: Rect2 = _get_extent(data).grow(EXTENT_MARGIN)
		node.center = -extent.position
		node.scale = DEFAULT_SCALE
		node.size = (extent.size / DEFAULT_SCALE).max(MIN_SIZE)
	for portal: PortalData in data.portals:
		if portal.type == SPAWN_POINT_TYPE:
			continue
		node.portals.append(
			{
				"name": portal.portal_name,
				"at": Vector2(portal.x, portal.y),
				"type": portal.type,
				"target_map": portal.target_map,
				"target_name": portal.target_portal_name,
				"script": portal.script_name,
			}
		)
	for life: LifeData in data.life:
		if life.hidden:
			continue
		var entry: Dictionary = { "id": life.template_id, "at": Vector2(life.x, life.cy if life.cy != 0 else life.y) }
		if life.type == LifeData.Type.NPC:
			node.npcs.append(entry)
		else:
			node.mobs.append(entry)
			node.mob_counts[life.template_id] = node.mob_counts.get(life.template_id, 0) + 1
	return node


## Places every node and builds the links. Deterministic: the same maps give the same picture.
func layout() -> void:
	links = make_links(nodes)
	# A map's links, outgoing and incoming: a map only a one-way portal leaves is still placed next to its target.
	var neighbors: Dictionary[int, Array] = { }
	for link: Link in links:
		neighbors.get_or_add(link.from_map, []).append(link)
		neighbors.get_or_add(link.to_map, []).append(link)
	var placed: Array[MapNode] = []
	var ids: Array = nodes.keys()
	ids.sort()
	# Towns first, so the big networks grow from their middles; then whatever is left, in id order.
	var roots: Array = ids.filter(
		func(id: int) -> bool:
			return nodes[id].town,
	)
	roots.append_array(ids)
	var row_at := Vector2.ZERO
	var row_height: float = 0.0
	for root_id: int in roots:
		var root: MapNode = nodes[root_id]
		if root.placed:
			continue
		var component: Array[MapNode] = []
		root.position = Vector2.ZERO
		_grow(root, neighbors, component)
		_relax(component, neighbors)
		# The whole network moves to its place in the rows.
		var bounds: Rect2 = _get_footprint(component[0])
		for node: MapNode in component:
			bounds = bounds.merge(_get_footprint(node))
		if row_at.x > 0.0 and row_at.x + bounds.size.x > ROW_WIDTH:
			row_at = Vector2(0.0, row_at.y + row_height + ROW_GAP)
			row_height = 0.0
		for node: MapNode in component:
			node.position += row_at - bounds.position
		row_at.x += bounds.size.x + ROW_GAP
		row_height = maxf(row_height, bounds.size.y + LABEL_ROOM.y)
		placed.append_array(component)
	for link: Link in links:
		link.from_at += nodes[link.from_map].position
		link.to_at += nodes[link.to_map].position
	_laid_out = true


## The links of [param of_nodes], their ends still relative to each map's picture ([method layout] moves them).
static func make_links(of_nodes: Dictionary[int, MapNode]) -> Array[Link]:
	var made: Array[Link] = []
	for id: int in of_nodes:
		var node: MapNode = of_nodes[id]
		for portal: Dictionary in node.portals:
			var target_id: int = int(portal["target_map"])
			if target_id == id or target_id == NO_MAP or not of_nodes.has(target_id):
				continue
			var target: MapNode = of_nodes[target_id]
			var link := Link.new()
			link.from_map = id
			link.to_map = target_id
			link.from_at = node.to_picture(portal["at"])
			link.to_at = target.size / 2.0
			for other: Dictionary in target.portals:
				if str(other["name"]) == str(portal["target_name"]):
					link.to_at = target.to_picture(other["at"])
			made.append(link)
	return made


## Places [param root]'s network breadth-first around it ([param root] stays where it is), into [param component].
func _grow(root: MapNode, neighbors: Dictionary[int, Array], component: Array[MapNode]) -> void:
	root.placed = true
	component.append(root)
	var queue: Array[MapNode] = [root]
	while not queue.is_empty():
		var node: MapNode = queue.pop_front()
		for link: Link in neighbors.get(node.id, []):
			var outgoing: bool = link.from_map == node.id
			var target: MapNode = nodes[link.to_map if outgoing else link.from_map]
			if target.placed:
				continue
			# The two portals face each other across the gap, on the side the link's own portal is on.
			var direction: Vector2 = _get_side(link.from_at, nodes[link.from_map].size)
			if outgoing:
				target.position = node.position + link.from_at + direction * GAP - link.to_at
			else:
				direction = -direction
				target.position = node.position + link.to_at + direction * GAP - link.from_at
			var pushes: int = 0
			while pushes < MAX_PUSHES and _overlaps(target, component):
				target.position += direction * PUSH_STEP
				pushes += 1
			target.placed = true
			component.append(target)
			queue.append(target)


## Settles [param component] (placed by [method _grow]) between all its links. Each round every link states where
## it wants its two portals: [constant GAP] apart, [constant SIDE_BIAS] of the way toward the side its portal is on
## and the rest along the line they are already on; a map moves [constant RELAX_STEP] of the way to the average of
## its links' wishes, then maps that touch are pushed apart. Rounds of pushing apart alone end it, so no two maps
## overlap.
func _relax(component: Array[MapNode], neighbors: Dictionary[int, Array]) -> void:
	if component.size() < 3:
		return
	var own_links: Array[Link] = []
	for node: MapNode in component:
		for link: Link in neighbors.get(node.id, []):
			if link.from_map == node.id:
				own_links.append(link)
	var sides: Array[Vector2] = []
	for link: Link in own_links:
		sides.append(_get_side(link.from_at, nodes[link.from_map].size))
	var moves: Dictionary[int, Vector2] = { }
	var counts: Dictionary[int, int] = { }
	for _relax_round: int in RELAX_ROUNDS:
		for node: MapNode in component:
			moves[node.id] = Vector2.ZERO
			counts[node.id] = 0
		for index: int in own_links.size():
			var link: Link = own_links[index]
			var from: MapNode = nodes[link.from_map]
			var to: MapNode = nodes[link.to_map]
			var apart: Vector2 = (to.position + link.to_at) - (from.position + link.from_at)
			var along: Vector2 = apart.normalized() if apart.length_squared() > 1.0 else sides[index]
			var wish: Vector2 = along.lerp(sides[index], SIDE_BIAS) * GAP
			var error: Vector2 = apart - wish
			moves[from.id] += error / 2.0
			moves[to.id] -= error / 2.0
			counts[from.id] += 1
			counts[to.id] += 1
		for node: MapNode in component:
			if counts[node.id] > 0:
				node.position += moves[node.id] / counts[node.id] * RELAX_STEP
		_separate(component)
	for _separate_round: int in SEPARATE_ROUNDS:
		if not _separate(component):
			break
	for node: MapNode in component:
		node.position = node.position.round()


## Pushes apart the maps of [param component] whose footprints (with their room) touch, each pair along the way that
## takes the smaller move, half each. Returns whether any did.
static func _separate(component: Array[MapNode]) -> bool:
	# A sweep along x: only maps whose spans overlap there are compared.
	var order: Array[MapNode] = component.duplicate()
	order.sort_custom(
		func(a: MapNode, b: MapNode) -> bool:
			return a.position.x < b.position.x,
	)
	var rects: Array[Rect2] = []
	for node: MapNode in order:
		rects.append(_get_footprint(node).grow_individual(GAP / 4.0, LABEL_ROOM.y, GAP / 4.0, LABEL_ROOM.y))
	var moved: bool = false
	for index: int in order.size():
		var rect: Rect2 = rects[index]
		for other_index: int in range(index + 1, order.size()):
			var other: Rect2 = rects[other_index]
			if other.position.x >= rect.end.x:
				break
			if not rect.intersects(other):
				continue
			var overlap_x: float = minf(rect.end.x, other.end.x) - maxf(rect.position.x, other.position.x)
			var overlap_y: float = minf(rect.end.y, other.end.y) - maxf(rect.position.y, other.position.y)
			var push := Vector2.ZERO
			if overlap_x < overlap_y:
				push.x = overlap_x / 2.0 * (1.0 if other.get_center().x >= rect.get_center().x else -1.0)
			else:
				push.y = overlap_y / 2.0 * (1.0 if other.get_center().y >= rect.get_center().y else -1.0)
			order[index].position -= push
			order[other_index].position += push
			rects[index].position -= push
			rects[other_index].position += push
			rect = rects[index]
			moved = true
	return moved


## The side of a picture of [param size] that point [param at] is nearest to, as a unit step (right when it is in
## the middle).
static func _get_side(at: Vector2, size: Vector2) -> Vector2:
	var offset: Vector2 = (at - size / 2.0) / (size / 2.0).max(Vector2.ONE)
	if absf(offset.x) >= absf(offset.y):
		return Vector2.LEFT if offset.x < 0.0 else Vector2.RIGHT
	return Vector2.UP if offset.y < 0.0 else Vector2.DOWN


static func _overlaps(node: MapNode, placed: Array[MapNode]) -> bool:
	var rect: Rect2 = _get_footprint(node).grow_individual(GAP / 2.0, LABEL_ROOM.y, GAP / 2.0, LABEL_ROOM.y)
	for other: MapNode in placed:
		if rect.intersects(_get_footprint(other)):
			return true
	return false


## [param node]'s picture, widened to its title when that is longer (the name and id, about
## [constant TITLE_CHAR_WIDTH] px a character).
static func _get_footprint(node: MapNode) -> Rect2:
	var title_width: float = (node.map_name.length() + 10) * TITLE_CHAR_WIDTH
	return Rect2(node.position, Vector2(maxf(node.size.x, title_width), node.size.y))


## The world area of [param data]'s footholds and portals.
static func _get_extent(data: MapData) -> Rect2:
	var points: Array[Vector2] = []
	for foothold: FootholdData in data.footholds:
		points.append(Vector2(foothold.x1, foothold.y1))
		points.append(Vector2(foothold.x2, foothold.y2))
	for portal: PortalData in data.portals:
		points.append(Vector2(portal.x, portal.y))
	if points.is_empty():
		return Rect2()
	var extent := Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		extent = extent.expand(point)
	return extent


## Lists the maps to load: every indexed map that is its own template (an instanced copy shows as its template).
func _list_maps() -> void:
	if not _ids.is_empty():
		return
	for row: Array in DevSearchBox.load_index(MAP_INDEX):
		var id: int = int(row[0])
		if Assets.get_map_template(id) == id and Assets.has_map(id) and id not in _ids:
			_ids.append(id)
	_ids.sort()
