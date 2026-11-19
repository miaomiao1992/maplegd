## MapGraph (field/map_graph.gd): the dev tools' map network. A map's node from its data, the links its portals
## make, and the layout: a neighbor sits on the side its portal is on, close to it, a map only a one-way portal
## leaves is still placed near its target, a map with several neighbors settles between them, nothing overlaps, and
## separate networks get places of their own.
extends "res://test/fixtures/cw_test.gd"

const HENESYS: int = 10001000


func _node(id: int, size: Vector2, portals: Array) -> MapGraph.MapNode:
	var node := MapGraph.MapNode.new()
	node.id = id
	node.map_name = "M%d" % id
	node.size = size
	node.scale = 1.0
	for portal: Array in portals:
		node.portals.append(
			{
				"name": portal[0],
				"at": portal[1],
				"type": 2,
				"target_map": portal[2],
				"target_name": portal[3],
				"script": "",
			}
		)
	return node


func test_a_node_from_map_data() -> void:
	var node: MapGraph.MapNode = MapGraph.make_node(Assets.map(HENESYS))
	assert_eq(node.map_name, "Henesys")
	assert_true(node.town)
	assert_not_null(node.picture, "the minimap")
	assert_eq(node.size, node.picture.get_size())
	assert_eq(node.scale, 16.0)
	assert_gt(node.npcs.size(), 5)
	assert_true(
		node.portals.all(
			func(portal: Dictionary) -> bool:
				return int(portal["type"]) != 0,
		),
		"no spawn points",
	)
	var at := Vector2(320, -160)
	assert_eq(node.to_world(node.to_picture(at)), at)
	node.position = Vector2(100, 50)
	assert_eq(node.to_canvas(at), Vector2(100, 50) + node.to_picture(at))


func test_neighbors_sit_on_their_portals_sides() -> void:
	var a: MapGraph.MapNode = _node(
		1,
		Vector2(200, 100),
		[["east", Vector2(195, 50), 2, "west"], ["down", Vector2(100, 98), 3, "up"]],
	)
	var b: MapGraph.MapNode = _node(2, Vector2(100, 60), [["west", Vector2(5, 30), 1, "east"]])
	var c: MapGraph.MapNode = _node(3, Vector2(80, 80), [["up", Vector2(40, 4), 1, "down"]])
	# Only a one-way portal leaves map 4, into map 1.
	var d: MapGraph.MapNode = _node(4, Vector2(60, 40), [["out", Vector2(55, 20), 1, "east"]])
	var graph: MapGraph = MapGraph.from_nodes([a, b, c, d])
	assert_true(graph.is_ready())
	assert_eq(graph.links.size(), 5)
	# B is to A's right and C below it, their portals a short way from A's.
	var east: Vector2 = b.to_canvas(Vector2(5, 30)) - a.to_canvas(Vector2(195, 50))
	assert_gt(east.x, 0.0, "B is on the east portal's side")
	assert_lt(east.length(), MapGraph.GAP * 3.0)
	var south: Vector2 = c.to_canvas(Vector2(40, 4)) - a.to_canvas(Vector2(100, 98))
	assert_gt(south.y, 0.0, "C is below")
	assert_lt(south.length(), MapGraph.GAP * 3.0)
	assert_true(d.placed)
	assert_lt((a.to_canvas(Vector2(195, 50)) - d.to_canvas(Vector2(55, 20))).length(), MapGraph.GAP * 6.0)
	var nodes: Array[MapGraph.MapNode] = [a, b, c, d]
	for first: MapGraph.MapNode in nodes:
		for second: MapGraph.MapNode in nodes:
			if first != second:
				assert_false(first.get_rect().intersects(second.get_rect()), "%d over %d" % [first.id, second.id])
	# A link's ends are on the canvas.
	var link: MapGraph.Link = graph.links.filter(
		func(made: MapGraph.Link) -> bool:
			return made.from_map == 2,
	)[0]
	assert_eq(link.from_at, b.to_canvas(Vector2(5, 30)))
	assert_eq(link.to_at, a.to_canvas(Vector2(195, 50)))


func test_a_crowded_side_pushes_further_out() -> void:
	# Two maps both hang off map 1's east side.
	var a: MapGraph.MapNode = _node(
		1,
		Vector2(200, 100),
		[["east0", Vector2(195, 40), 2, "west"], ["east1", Vector2(195, 60), 3, "west"]],
	)
	var b: MapGraph.MapNode = _node(2, Vector2(100, 100), [["west", Vector2(5, 50), 1, "east0"]])
	var c: MapGraph.MapNode = _node(3, Vector2(100, 100), [["west", Vector2(5, 50), 1, "east1"]])
	MapGraph.from_nodes([a, b, c])
	assert_false(b.get_rect().intersects(c.get_rect()))
	assert_false(a.get_rect().intersects(b.get_rect()))
	assert_false(a.get_rect().intersects(c.get_rect()))
	# Both stay on the east side, one above the other instead of one far behind the other.
	assert_gt(b.position.x, a.position.x + a.size.x)
	assert_gt(c.position.x, a.position.x + a.size.x)


## A map between two others ends up between them, not next to one and far from the other.
func test_a_map_settles_between_its_neighbors() -> void:
	var left: MapGraph.MapNode = _node(1, Vector2(100, 100), [["east", Vector2(95, 50), 2, "west"]])
	var middle: MapGraph.MapNode = _node(
		2,
		Vector2(100, 100),
		[["west", Vector2(5, 50), 1, "east"], ["east", Vector2(95, 50), 3, "west"]],
	)
	var right: MapGraph.MapNode = _node(3, Vector2(100, 100), [["west", Vector2(5, 50), 2, "east"]])
	var graph: MapGraph = MapGraph.from_nodes([left, middle, right])
	assert_lt(left.position.x, middle.position.x)
	assert_lt(middle.position.x, right.position.x)
	for link: MapGraph.Link in graph.links:
		assert_lt((link.to_at - link.from_at).length(), MapGraph.GAP * 2.0, "a short link")


func test_separate_networks_get_their_own_place() -> void:
	var a: MapGraph.MapNode = _node(1, Vector2(200, 100), [])
	var b: MapGraph.MapNode = _node(2, Vector2(100, 60), [["gone", Vector2(5, 30), MapGraph.NO_MAP, ""]])
	var graph: MapGraph = MapGraph.from_nodes([a, b])
	assert_eq(graph.links.size(), 0)
	assert_eq(a.position, Vector2.ZERO)
	assert_eq(b.position, Vector2(200 + MapGraph.ROW_GAP, 0))
