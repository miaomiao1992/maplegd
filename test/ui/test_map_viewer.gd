## The dev tools' map viewer (ui/map_viewer.gd, ui/map_viewer_box.gd) on a two-map graph: the boxes and lines it
## builds, the map under a point, a click's teleport request in world coordinates, a drag that doesn't teleport,
## zooming about the cursor, the search, and the players shown.
extends "res://test/fixtures/cw_test.gd"

const UiFixtures := preload("res://test/ui/ui_fixtures.gd")

var viewer: MapViewer
var first: MapGraph.MapNode
var second: MapGraph.MapNode
var requests: Array = []


func before_each() -> void:
	requests = []
	first = _node(10, "Alpha Town", Vector2(200, 100), [["east", Vector2(3100, 800), 20, "west"]])
	second = _node(20, "Beta Road", Vector2(100, 60), [["west", Vector2(80, 480), 10, "east"]])
	first.npcs.append({ "id": 1, "at": Vector2(1600, 800) })
	second.mobs.append({ "id": 2, "at": Vector2(800, 480) })
	second.mob_counts[2] = 1
	viewer = MapViewer.create()
	viewer.graph = MapGraph.from_nodes([first, second])
	viewer.current_map = 10
	viewer.teleport_requested.connect(
		func(map_id: int, x: int, y: int) -> void:
			requests.append([map_id, x, y]),
	)
	await UiFixtures.show(self, viewer)
	await get_tree().process_frame


func _node(id: int, map_name: String, size: Vector2, portals: Array) -> MapGraph.MapNode:
	var node := MapGraph.MapNode.new()
	node.id = id
	node.map_name = map_name
	node.size = size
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


func _press(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	viewer.call(&"_on_canvas_input", event)


func _move(at: Vector2, relative: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.relative = relative
	viewer.call(&"_on_canvas_input", event)


## The canvas-node point showing world point [param world] of [param node].
func _screen(node: MapGraph.MapNode, world: Vector2) -> Vector2:
	var view: Control = viewer.get_node(MapViewer.WORLD)
	return view.position + node.to_canvas(world) * view.scale.x


func test_it_builds_a_box_per_map_and_a_line_per_portal() -> void:
	var boxes: Control = viewer.get_node(MapViewer.BOXES)
	assert_eq(boxes.get_child_count(), 2)
	assert_eq(viewer.get_node(MapViewer.LINES).get_child_count(), 1, "the two portals lead to each other: one line")
	var box: MapViewerBox = boxes.get_node(^"Map10")
	assert_eq((box.get_node(MapViewerBox.TITLE) as Label).text, "Alpha Town  10")
	assert_eq((box.get_node(MapViewerBox.COUNTS) as Label).text, "1 NPC")
	assert_eq(box.get_node(MapViewerBox.MARKERS).get_child_count(), 2, "the portal and the NPC")
	assert_eq(
		(box.get_node(MapViewerBox.FRAME) as ReferenceRect).border_color,
		MapViewerBox.FRAME_COLORS[MapViewerBox.Look.CURRENT],
		"the character's map",
	)
	# The view starts on the character's map.
	var middle: Vector2 = (viewer.get_node(MapViewer.CANVAS) as Control).size / 2.0
	assert_eq(viewer.get_map_at(middle), 10)


func test_a_click_asks_for_a_teleport_to_the_spot() -> void:
	var at: Vector2 = _screen(second, Vector2(1280, 640))
	assert_eq(viewer.get_map_at(at), 20)
	_press(at, true)
	_press(at, false)
	assert_eq(requests, [[20, 1280, 640]])
	# Outside every map nothing is asked.
	_press(Vector2(2, 60), true)
	_press(Vector2(2, 60), false)
	assert_eq(requests.size(), 1)


func test_my_position_goes_back_to_the_character_at_full_size() -> void:
	var zoom_label: Label = viewer.get_node(MapViewer.ZOOM_LABEL)
	assert_eq(zoom_label.text, "100%")
	var middle: Vector2 = (viewer.get_node(MapViewer.CANVAS) as Control).size / 2.0
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = Vector2(40, 90)
	viewer.call(&"_on_canvas_input", wheel)
	assert_eq(zoom_label.text, "83%")
	viewer.show_current_map(20, Vector2(800, 480))
	(viewer.get_node(MapViewer.HOME) as Button).pressed.emit()
	assert_eq(zoom_label.text, "100%")
	assert_almost_eq(_screen(second, Vector2(800, 480)).x, middle.x, 1.0, "the character is in the middle")
	assert_almost_eq(_screen(second, Vector2(800, 480)).y, middle.y, 1.0)


func test_towns_and_hidden_portals_have_their_own_colors() -> void:
	var town: MapGraph.MapNode = _node(30, "Gamma City", Vector2(100, 60), [])
	town.town = true
	var box := (load("res://ui/cw/MapViewerBox.tscn") as PackedScene).instantiate() as MapViewerBox
	add_child_autofree(box)
	box.set_up(town)
	assert_eq((box.get_node(MapViewerBox.TITLE) as Label).self_modulate, MapViewerBox.TOWN_TITLE_COLOR)
	var plain: MapViewerBox = viewer.get_node(MapViewer.BOXES).get_node(^"Map10")
	assert_eq((plain.get_node(MapViewerBox.TITLE) as Label).self_modulate, MapViewerBox.TITLE_COLOR)
	var portal: Dictionary = { "type": PortalList.Type.VISIBLE, "script": "" }
	assert_eq(MapViewerBox.get_portal_color(portal), MapViewerBox.PORTAL_COLOR)
	portal["script"] = "enter"
	assert_eq(MapViewerBox.get_portal_color(portal), MapViewerBox.SCRIPT_PORTAL_COLOR)
	for type: int in [PortalList.Type.HIDDEN, PortalList.Type.SCRIPT_HIDDEN, PortalList.Type.HIDDEN_ANIMATED]:
		portal["type"] = type
		assert_eq(MapViewerBox.get_portal_color(portal), MapViewerBox.HIDDEN_PORTAL_COLOR)


## A one-way line carries an arrow at its target; a line with a way back is drawn straight.
func test_a_one_way_line_carries_an_arrow() -> void:
	var link := MapGraph.Link.new()
	link.from_at = Vector2(0, 0)
	link.to_at = Vector2(100, 0)
	assert_eq(MapViewer.get_line_points(link), PackedVector2Array([link.from_at, link.to_at]))
	link.one_way = true
	var points: PackedVector2Array = MapViewer.get_line_points(link)
	assert_eq(points.size(), 6, "the two ends and the two barbs, each drawn back to the target")
	for index: int in [3, 5]:
		assert_eq(points[index], link.to_at)
	for index: int in [2, 4]:
		assert_lt(points[index].x, link.to_at.x, "the barbs point back along the line")
		assert_almost_eq(points[index].distance_to(link.to_at), MapViewer.ARROW_LENGTH, 0.01)


## A map's frame has the color of its town until it is pointed at.
func test_a_frame_has_its_towns_color() -> void:
	# Not the character's own map, which is marked whatever its town is.
	var box: MapViewerBox = viewer.get_node(MapViewer.BOXES).get_node(^"Map20")
	var frame := box.get_node(MapViewerBox.FRAME) as ReferenceRect
	assert_eq(frame.border_color, viewer.get_region_color(second.region))
	box.set_look(MapViewerBox.Look.HOVERED)
	assert_eq(frame.border_color, MapViewerBox.FRAME_COLORS[MapViewerBox.Look.HOVERED])
	box.set_look(MapViewerBox.Look.PLAIN)
	assert_eq(frame.border_color, box.region_color)


func test_a_drag_moves_the_view_without_teleporting() -> void:
	var at: Vector2 = _screen(first, Vector2(1600, 800))
	var before: Vector2 = (viewer.get_node(MapViewer.WORLD) as Control).position
	_press(at, true)
	_move(at + Vector2(30, 10), Vector2(30, 10))
	_press(at + Vector2(30, 10), false)
	assert_eq(requests, [])
	assert_eq((viewer.get_node(MapViewer.WORLD) as Control).position, before + Vector2(30, 10))


func test_the_wheel_zooms_about_the_cursor() -> void:
	var at: Vector2 = _screen(second, Vector2(800, 480))
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = at
	viewer.call(&"_on_canvas_input", wheel)
	var view: Control = viewer.get_node(MapViewer.WORLD)
	assert_almost_eq(view.scale.x, MapViewer.ZOOM_STEP, 0.001)
	assert_almost_eq(_screen(second, Vector2(800, 480)).x, at.x, 1.0, "the spot under the cursor stays")
	assert_eq(viewer.get_map_at(at), 20)


func test_search_and_hover_info() -> void:
	assert_eq(viewer.find_map("beta"), 20)
	assert_eq(viewer.find_map("10"), 10)
	assert_eq(viewer.find_map("nowhere"), 0)
	viewer.call(&"_on_search", "Beta")
	var info: Control = viewer.get_node(MapViewer.INFO)
	assert_true(info.visible)
	var text: String = (viewer.get_node(MapViewer.INFO_TEXT) as RichTextLabel).text
	assert_string_contains(text, "Beta Road")
	assert_string_contains(text, "west → Alpha Town")
	assert_string_contains(text, "Mobs (1)")
	var box: MapViewerBox = viewer.get_node(MapViewer.BOXES).get_node(^"Map20")
	assert_true((box.get_node(MapViewerBox.MOB_MARKERS) as Control).visible, "mob spawns show on the pointed map")
	assert_eq(box.get_node(MapViewerBox.MOB_MARKERS).get_child_count(), 1)


func test_players_show_on_their_maps() -> void:
	viewer.set_players({ 20: [["Hero", 800, 480], ["Other", 640, 480]] })
	var box: MapViewerBox = viewer.get_node(MapViewer.BOXES).get_node(^"Map20")
	assert_eq(box.get_node(MapViewerBox.PLAYER_MARKERS).get_child_count(), 2)
	assert_eq((box.get_node(MapViewerBox.COUNTS) as Label).text, "1 mob  2 player")
	viewer.call(&"_hover", 20)
	assert_string_contains((viewer.get_node(MapViewer.INFO_TEXT) as RichTextLabel).text, "Hero")
	viewer.set_players({ })
	assert_eq(box.get_node(MapViewerBox.PLAYER_MARKERS).get_child_count(), 0)
	assert_eq((box.get_node(MapViewerBox.COUNTS) as Label).text, "1 mob")
