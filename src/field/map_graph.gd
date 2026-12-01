## The maps as a network for the dev tools' map viewer ([MapViewer]; clone-only): one [MapGraph.MapNode] per map
## with what the viewer shows of it (its minimap picture, portals, NPCs and mob spawns), read from the maps as the
## game loads them (their scenes), and where each sits on the viewer's canvas. Loading every map takes seconds, so
## [method load_some] does it a slice at a time and the result is kept for the session.
## [br]The layout follows the world map: every map the world map shows starts on its spot there ([method
## _get_anchors]), scaled up, so the towns ring Victoria Island as they do in the game and each spot's maps cluster
## where they belong. Relaxing ([method _relax]) then settles them: every link pulls its two portals toward a short
## gap, mostly along the line they are on and a little toward the side its portal is on; maps that touch push each
## other apart; and each spot's maps are carried back toward their spot, so a cluster stays put while its maps
## arrange themselves inside it. Maps the world map doesn't show (the Free Market, the party quest, instanced maps)
## are grown out from their neighbors instead ([method _grow]) and the networks left over start rows of their own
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
	## The map this one returns to, and the town it belongs to ([method MapGraph.get_region]).
	var return_map: int = 0
	var region: int = 0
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
	## Where the world map shows this map ([method MapGraph._get_anchors]), and whether it shows it at all.
	var anchor := Vector2.ZERO
	var anchored: bool = false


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
	## Nothing leads back the other way, so the line is drawn with an arrow.
	var one_way: bool = false
	## A teleport a script does (an NPC's or a portal's, [method NpcScript.get_teleports]), not a portal of the map
	## data.
	var by_script: bool = false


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
## The world maps whose spots place the maps, in the order the islands are laid out (left to right), and how many
## spots and ids of one are read.
const WORLD_MAPS: Array[String] = ["WorldMap000", "WorldMap001"]
const MAX_SPOTS: int = 200
## A world map is scaled up until its spots cover this many times the room its maps need, and the islands stand
## this far apart (canvas px).
const SPREAD_FACTOR: float = 2.0
const ISLAND_GAP: float = 800.0
## The maps of one spot start this far out from it, around a circle.
const SPOT_SPREAD: float = 80.0
## How much of the way back to its spot a cluster of maps is carried each relaxing round.
const ANCHOR_PULL: float = 0.12
## A region is named after the town in its root's block of ids (Henesys Townstreet returns to itself, but belongs
## to Henesys).
const REGION_BLOCK: int = 1000
## Where a script that teleports lives ([method NpcScript.get_teleports]): a portal's by its script name, an NPC's
## by its template id.
const PORTAL_SCRIPT_PATH: String = "res://server/scripts/portal/%s.gd"
const NPC_SCRIPT_PATH: String = "res://server/scripts/npc/%07d.gd"
const TELEPORTS_METHOD: StringName = &"get_teleports"
## A portal type that never shows (the spawn points).
const SPAWN_POINT_TYPE: int = 0
## "No map" in a portal's target.
const NO_MAP: int = 999999999

## The session's graph per asset root (the maps don't change while the game runs).
static var _shared: Dictionary[String, MapGraph] = { }
## Script path → the maps it teleports to ([method _get_teleports]), read once per session.
static var _teleports: Dictionary[String, Array] = { }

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
	node.return_map = data.info.return_map if data.info != null else 0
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
	for id: int in nodes:
		nodes[id].region = get_region(id)
	# A map's links, outgoing and incoming: a map only a one-way portal leaves is still placed next to its target.
	var neighbors: Dictionary[int, Array] = { }
	for link: Link in links:
		neighbors.get_or_add(link.from_map, []).append(link)
		neighbors.get_or_add(link.to_map, []).append(link)
	# The maps the world map shows settle around their spots together; the rest grow out from their neighbors.
	var spots: Dictionary[Vector2, Array] = _get_anchors()
	_spread_anchors(spots, neighbors)
	var anchored: Array[MapNode] = []
	for anchor: Vector2 in spots:
		var members: Array = spots[anchor]
		for index: int in members.size():
			var node: MapNode = nodes[members[index]]
			# Around a circle, so the maps of one spot start apart and the relaxing has room to sort them out.
			var turn: float = TAU * index / float(members.size())
			node.position = anchor + Vector2(cos(turn), sin(turn)) * SPOT_SPREAD * sqrt(float(members.size()))
			node.anchor = anchor
			node.anchored = true
			node.placed = true
			anchored.append(node)
	_relax(anchored, neighbors, spots)
	var placed: Array[MapNode] = []
	var row_at := Vector2.ZERO
	var row_height: float = 0.0
	if not anchored.is_empty():
		var island: Rect2 = _get_bounds(anchored)
		for node: MapNode in anchored:
			node.position -= island.position
		row_at = Vector2(0.0, island.size.y + ROW_GAP)
		placed.append_array(anchored)
	var ids: Array = nodes.keys()
	ids.sort()
	for root_id: int in ids:
		var root: MapNode = nodes[root_id]
		if root.placed:
			continue
		var component: Array[MapNode] = []
		root.position = Vector2.ZERO
		_grow(root, neighbors, component)
		_relax(component, neighbors)
		# The whole network moves to its place in the rows.
		var bounds: Rect2 = _get_bounds(component)
		if row_at.x > 0.0 and row_at.x + bounds.size.x > ROW_WIDTH:
			row_at = Vector2(0.0, row_at.y + row_height + ROW_GAP)
			row_height = 0.0
		for node: MapNode in component:
			node.position += row_at - bounds.position
		row_at.x += bounds.size.x + ROW_GAP
		row_height = maxf(row_height, bounds.size.y + LABEL_ROOM.y)
		placed.append_array(component)
	for node: MapNode in placed:
		node.position = node.position.round()
	for link: Link in links:
		link.from_at += nodes[link.from_map].position
		link.to_at += nodes[link.to_map].position
	_laid_out = true


## [param id]'s region: the town it belongs to. Its "returnMap" is followed until it repeats, then that root is
## read as the town of its own block of ids, so a map returning to a town's own street still belongs to the town.
func get_region(id: int) -> int:
	var at: int = id
	var seen: Dictionary[int, bool] = { }
	while nodes.has(at) and not seen.has(at):
		seen[at] = true
		var next: int = nodes[at].return_map
		if next == at or not nodes.has(next):
			break
		at = next
	var block: int = at - posmod(at, REGION_BLOCK)
	if block != at and nodes.has(block) and nodes[block].town:
		return block
	return at


## The regions of the maps there are, the one with the most maps first (a steady order for the viewer's colors).
func get_regions() -> Array[int]:
	var counts: Dictionary[int, int] = { }
	for id: int in nodes:
		counts[nodes[id].region] = counts.get(nodes[id].region, 0) + 1
	var found: Array[int] = []
	found.assign(counts.keys())
	found.sort_custom(
		func(a: int, b: int) -> bool:
			return a < b if counts[a] == counts[b] else counts[a] > counts[b],
	)
	return found


## Where the world map puts each map it shows: the spot's canvas point → the map ids on it. Each world map is
## scaled on its own ([method _get_island_scale]), so an island whose spots are spread wide over few maps (Maple
## Island) comes out as tight as a crowded one, and the islands stand side by side as the world map has them.
func _get_anchors() -> Dictionary[Vector2, Array]:
	var spots: Dictionary[Vector2, Array] = { }
	var seen: Dictionary[int, bool] = { }
	var island_x: float = 0.0
	for image: String in WORLD_MAPS:
		var layout_data: UiLayoutData = Assets.ui_layout(image)
		if layout_data == null:
			continue
		var island: Dictionary[Vector2, Array] = { }
		var bounds := Rect2()
		var room: float = 0.0
		for index: int in MAX_SPOTS:
			var key: String = "MapList/%d/spot" % index
			if not layout_data.vectors.has(key):
				break
			var at := Vector2(layout_data.vectors[key])
			var on_spot: Array[int] = []
			for slot: int in MAX_SPOTS:
				var id_key: String = "MapList/%d/mapNo/%d" % [index, slot]
				if not layout_data.values.has(id_key):
					break
				var id: int = int(layout_data.values[id_key])
				# A map listed on two spots (or on both world maps) belongs to the first that names it.
				if nodes.has(id) and not seen.has(id):
					seen[id] = true
					on_spot.append(id)
					room += _get_room(nodes[id])
			if on_spot.is_empty():
				continue
			bounds = Rect2(at, Vector2.ZERO) if island.is_empty() else bounds.expand(at)
			island[at] = on_spot
		if island.is_empty():
			continue
		var scale: float = _get_island_scale(bounds.size, room)
		for at: Vector2 in island:
			spots[(at - bounds.position) * scale + Vector2(island_x, 0.0)] = island[at]
		island_x += bounds.size.x * scale + ISLAND_GAP
	return spots


## Hands every map the world map leaves out to the spot of [param spots] that the first map reaching it by a
## portal of [param neighbors] belongs to, breadth-first: a dungeon the world map names as one region settles by
## the maps it is entered from. Only portals count, so the maps a script alone carries the character to (the Free
## Market, the party quest) stay off the island and start rows of their own.
func _spread_anchors(spots: Dictionary[Vector2, Array], neighbors: Dictionary[int, Array]) -> void:
	var spot_of: Dictionary[int, Vector2] = { }
	var queue: Array[int] = []
	for anchor: Vector2 in spots:
		var members: Array = spots[anchor]
		members.sort()
		for id: int in members:
			spot_of[id] = anchor
			queue.append(id)
	var at: int = 0
	while at < queue.size():
		var id: int = queue[at]
		at += 1
		var reached: Array[int] = []
		for link: Link in neighbors.get(id, []):
			# Only what a portal reaches: the Free Market and the party quest, which scripts alone carry the
			# character to, belong on the island as little as the world map says they do.
			if not link.by_script:
				reached.append(link.to_map if link.from_map == id else link.from_map)
		reached.sort()
		for next_id: int in reached:
			if spot_of.has(next_id):
				continue
			spot_of[next_id] = spot_of[id]
			spots[spot_of[id]].append(next_id)
			queue.append(next_id)


## How far a world map's spots are scaled up: far enough that its [param span] of spot px covers
## [constant SPREAD_FACTOR] times the [param room] its maps need.
static func _get_island_scale(span: Vector2, room: float) -> float:
	return sqrt(room * SPREAD_FACTOR / (maxf(span.x, 1.0) * maxf(span.y, 1.0)))


## The canvas area one map takes up, its labels and the room between maps counted in.
static func _get_room(node: MapNode) -> float:
	var footprint: Vector2 = _get_footprint(node).size
	return (footprint.x + GAP) * (footprint.y + LABEL_ROOM.y * 2.0)


## The area [param component]'s maps cover, with the room their labels need.
static func _get_bounds(component: Array[MapNode]) -> Rect2:
	var bounds: Rect2 = _get_footprint(component[0])
	for node: MapNode in component:
		bounds = bounds.merge(_get_footprint(node))
	return bounds.grow_individual(0.0, LABEL_ROOM.y, 0.0, LABEL_ROOM.y)


## The links of [param of_nodes], their ends still relative to each map's picture ([method layout] moves them): one
## per portal that names a map, then the teleports the portal and NPC scripts do. A link whose target has nothing
## leading back is marked one-way.
static func make_links(of_nodes: Dictionary[int, MapNode]) -> Array[Link]:
	var made: Array[Link] = []
	for id: int in of_nodes:
		var node: MapNode = of_nodes[id]
		for portal: Dictionary in node.portals:
			var target_id: int = int(portal["target_map"])
			var at: Vector2 = node.to_picture(portal["at"])
			if target_id == id or target_id == NO_MAP or not of_nodes.has(target_id):
				# A portal that names no map may still move the character: its script says where to.
				for script_target: int in _get_teleports(PORTAL_SCRIPT_PATH % str(portal["script"]), id):
					made.append(_make_link(of_nodes, id, script_target, at, true))
				continue
			var link: Link = _make_link(of_nodes, id, target_id, at, false)
			for other: Dictionary in of_nodes[target_id].portals:
				if str(other["name"]) == str(portal["target_name"]):
					link.to_at = of_nodes[target_id].to_picture(other["at"])
			made.append(link)
		for npc: Dictionary in node.npcs:
			for script_target: int in _get_teleports(NPC_SCRIPT_PATH % int(npc["id"]), id):
				made.append(_make_link(of_nodes, id, script_target, node.to_picture(npc["at"]), true))
	var kept: Array[Link] = []
	var by_script: Dictionary[Vector2i, bool] = { }
	for link: Link in made:
		if link == null:
			continue
		var pair := Vector2i(link.from_map, link.to_map)
		if link.by_script:
			if by_script.has(pair):
				continue
			by_script[pair] = true
		kept.append(link)
	made = kept
	var ways: Dictionary[Vector2i, bool] = { }
	for link: Link in made:
		ways[Vector2i(link.from_map, link.to_map)] = true
	for link: Link in made:
		link.one_way = not ways.has(Vector2i(link.to_map, link.from_map))
	return made


## A link from [param from_id] at [param from_at] to the middle of [param to_id], or null when that map isn't shown.
static func _make_link(
	of_nodes: Dictionary[int, MapNode],
	from_id: int,
	to_id: int,
	from_at: Vector2,
	by_script: bool,
) -> Link:
	if to_id == from_id or not of_nodes.has(to_id):
		return null
	var link := Link.new()
	link.from_map = from_id
	link.to_map = to_id
	link.from_at = from_at
	link.to_at = of_nodes[to_id].size / 2.0
	link.by_script = by_script
	return link


## The maps the script at [param path] teleports to from map [param from_map]
## ([method NpcScript.get_teleports]), empty when there is no such script. Each script is read once.
static func _get_teleports(path: String, from_map: int) -> Array[int]:
	var key: String = "%s|%d" % [path, from_map]
	if _teleports.has(key):
		return _teleports[key]
	var found: Array[int] = []
	if path.ends_with(".gd") and ResourceLoader.exists(path):
		var script := load(path) as GDScript
		if script != null and script.has_method(TELEPORTS_METHOD):
			found.assign(script.call(TELEPORTS_METHOD, from_map))
	_teleports[key] = found
	return found


## Places the network [param root] reaches breadth-first around it ([param root] stays where it is), adding every
## map it places to [param component]. A map already placed (the world map showed it) is left alone.
func _grow(root: MapNode, neighbors: Dictionary[int, Array], component: Array[MapNode]) -> void:
	if not root.placed:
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
## its links' wishes, then the maps of each spot of [param spots] (the world map's, [method _get_anchors]) are
## carried [constant ANCHOR_PULL] of the way back to it together, and maps that touch are pushed apart. Rounds of
## pushing apart alone end it, so no two maps overlap.
func _relax(
	component: Array[MapNode],
	neighbors: Dictionary[int, Array],
	spots: Dictionary[Vector2, Array] = { },
) -> void:
	if component.size() < 3:
		return
	var inside: Dictionary[int, bool] = { }
	for node: MapNode in component:
		inside[node.id] = true
	# Only the links with both ends here: one leading away (a script's teleport to a map off the island) would pull
	# against a map this round doesn't move.
	var own_links: Array[Link] = []
	for node: MapNode in component:
		for link: Link in neighbors.get(node.id, []):
			if link.from_map == node.id and inside.has(link.to_map):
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
		_pull_to_spots(spots)
		_separate(component)
	for _separate_round: int in SEPARATE_ROUNDS:
		if not _separate(component):
			break


## Carries the maps of each spot of [param spots] back toward it, by [constant ANCHOR_PULL] of the way their middle
## has drifted: a cluster stays on its spot while its maps are free to arrange themselves within it.
func _pull_to_spots(spots: Dictionary[Vector2, Array]) -> void:
	for anchor: Vector2 in spots:
		var members: Array = spots[anchor]
		var middle := Vector2.ZERO
		for id: int in members:
			middle += nodes[id].position + nodes[id].size / 2.0
		middle /= float(members.size())
		var move: Vector2 = (anchor - middle) * ANCHOR_PULL
		for id: int in members:
			nodes[id].position += move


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
