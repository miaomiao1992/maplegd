## The dev tools' map viewer (Shift+F8 in the game, admins only; clone-only, after Rain World's dev map), on its scene
## (res://ui/<client>/MapViewer.tscn): every map as its minimap picture ([MapViewerBox]) on one canvas, joined by a
## line per portal ([MapGraph] reads and places them; the first opening loads every map, a slice per frame). Drag
## moves the canvas, the wheel zooms about the cursor, pointing at a map lists its portals, NPCs, mobs and players,
## and a click on a spot of a map asks for a teleport there ([signal teleport_requested]). The search box moves to
## the first map whose name or id matches.
class_name MapViewer
extends Control

## A click on world point ([param x], [param y]) of map [param map_id].
signal teleport_requested(map_id: int, x: int, y: int)
signal close_requested

const UI_NAME: String = "MapViewer"
const BOX_SCENE: String = "MapViewerBox"
const CANVAS: NodePath = ^"Canvas"
const WORLD: NodePath = ^"Canvas/World"
const LINES: NodePath = ^"Canvas/World/Lines"
const BOXES: NodePath = ^"Canvas/World/Boxes"
const STATUS: NodePath = ^"Bar/Status"
const ZOOM_LABEL: NodePath = ^"Bar/Zoom"
const HOME: NodePath = ^"Bar/Home"
const SEARCH: NodePath = ^"Bar/Search"
const CLOSE: NodePath = ^"Bar/Close"
const INFO: NodePath = ^"Info"
const INFO_TEXT: NodePath = ^"Info/Text"
## The loading slice per frame (ms).
const LOAD_BUDGET_MS: int = 12
const ZOOM_STEP: float = 1.2
const MIN_ZOOM: float = 0.1
const MAX_ZOOM: float = 6.0
## A press that moves further than this before its release is a drag, not a click (px).
const DRAG_THRESHOLD: float = 4.0
const LINE_WIDTH: float = 1.5
const LINE_COLOR := Color(0.55, 0.55, 0.55, 0.7)
const HOVERED_LINE_COLOR := Color(1.0, 1.0, 1.0, 1.0)
const HELP: String = "Drag to move, wheel to zoom, click a spot on a map to teleport there."
const LOADING: String = "Loading maps %d / %d"
## The most names a list of the info panel shows.
const MAX_LISTED: int = 8

## The character's map (its frame is marked and the view starts on it) and where the character is in it (world).
var current_map: int = 0
var current_at := Vector2.ZERO
## The maps shown: the session's shared graph unless one is given before the viewer enters the tree.
var graph: MapGraph
var _boxes: Dictionary[int, MapViewerBox] = { }
## Map id → the lines that start or end there.
var _lines: Dictionary[int, Array] = { }
## Map id → the players there, each [name, x, y] ([method set_players]).
var _players: Dictionary = { }
var _npc_names: Dictionary[int, String] = { }
var _mob_names: Dictionary[int, String] = { }
var _built: bool = false
var _opened: bool = false
var _pan := Vector2.ZERO
var _zoom: float = 1.0
var _pressed: bool = false
var _dragged: bool = false
var _press_at := Vector2.ZERO
var _hovered: int = 0


static func create() -> MapViewer:
	return (load(UiSceneBuilder.get_scene_path(Assets.root, UI_NAME)) as PackedScene).instantiate() as MapViewer


func _ready() -> void:
	if graph == null:
		graph = MapGraph.get_shared()
	(get_node(CANVAS) as Control).gui_input.connect(_on_canvas_input)
	(get_node(CLOSE) as Button).pressed.connect(close_requested.emit)
	(get_node(SEARCH) as LineEdit).text_submitted.connect(_on_search)
	(get_node(HOME) as Button).pressed.connect(go_home)
	visibility_changed.connect(_on_visibility_changed)


func _process(_delta: float) -> void:
	if _built or not visible:
		return
	if graph.is_ready():
		_build()
	elif not _opened:
		# Loading every map starts when the viewer is opened ([method show_current_map]), not when it is made.
		return
	elif graph.load_some(LOAD_BUDGET_MS):
		_build()
	else:
		(get_node(STATUS) as Label).text = LOADING % [graph.get_loaded(), graph.get_total()]


## Marks map [param map_id] as the character's, at world point [param at] of it, and moves the view there.
func show_current_map(map_id: int, at := Vector2.ZERO) -> void:
	var old: MapViewerBox = _boxes.get(current_map)
	current_map = Assets.get_map_template(map_id)
	current_at = at
	_opened = true
	if old != null:
		old.set_look(MapViewerBox.Look.PLAIN)
	if _boxes.has(current_map):
		_boxes[current_map].set_look(MapViewerBox.Look.CURRENT)
		_center_on_character()


## The "My position" button: back to 100 % zoom with the character in the middle.
func go_home() -> void:
	_zoom = 1.0
	_center_on_character()


func _center_on_character() -> void:
	var box: MapViewerBox = _boxes.get(current_map)
	if box == null:
		_apply_view()
		return
	# A character outside the picture (no position given, or off the minimap) shows the map's middle.
	var spot: Vector2 = box.map.to_canvas(current_at)
	if not box.has_canvas_point(spot):
		spot = box.position + box.size / 2.0
	_pan = (get_node(CANVAS) as Control).size / 2.0 - spot * _zoom
	_apply_view()


## The players of every map with someone in it: map id → [[name, x, y], …] (the server's answer).
func set_players(players: Dictionary) -> void:
	var before: Array = _players.keys()
	_players = { }
	for key: Variant in players:
		_players[Assets.get_map_template(int(key))] = players[key]
	for map_id: Variant in before + _players.keys():
		var box: MapViewerBox = _boxes.get(int(map_id))
		if box != null:
			box.set_players(_players.get(int(map_id), []))
	if _hovered != 0:
		_show_info(_hovered)


## Moves the view so map [param map_id] is in the middle.
func center_on(map_id: int) -> void:
	var box: MapViewerBox = _boxes.get(map_id)
	if box == null:
		return
	_pan = (get_node(CANVAS) as Control).size / 2.0 - (box.position + box.size / 2.0) * _zoom
	_apply_view()


## The typed name or id of a map: the view moves to the first match.
func find_map(text: String) -> int:
	var wanted: String = text.strip_edges().to_lower()
	if wanted.is_empty():
		return 0
	var ids: Array = _boxes.keys()
	ids.sort()
	for map_id: int in ids:
		if str(map_id) == wanted:
			return map_id
	for map_id: int in ids:
		if _boxes[map_id].map.map_name.to_lower().contains(wanted):
			return map_id
	return 0


## Canvas-node point [param at] (as its input events give it) on the graph's canvas.
func to_graph(at: Vector2) -> Vector2:
	return (at - _pan) / _zoom


## The map whose picture is under canvas-node point [param at], 0 for none.
func get_map_at(at: Vector2) -> int:
	var point: Vector2 = to_graph(at)
	for map_id: int in _boxes:
		if _boxes[map_id].has_canvas_point(point):
			return map_id
	return 0


func _build() -> void:
	_built = true
	(get_node(STATUS) as Label).text = HELP
	for row: Array in DevSearchBox.load_index("npcs"):
		_npc_names[int(row[0])] = str(row[1])
	for row: Array in DevSearchBox.load_index("mobs"):
		_mob_names[int(row[0])] = str(row[1])
	var box_scene := load(UiSceneBuilder.get_scene_path(Assets.root, BOX_SCENE)) as PackedScene
	var boxes: Control = get_node(BOXES)
	for map_id: int in graph.nodes:
		var box := box_scene.instantiate() as MapViewerBox
		boxes.add_child(box)
		box.set_up(graph.nodes[map_id])
		box.set_players(_players.get(map_id, []))
		_boxes[map_id] = box
	var lines: Node2D = get_node(LINES)
	# A portal pair that leads to each other draws one line, not two on top of each other.
	var drawn: Dictionary[Array, Line2D] = { }
	for link: MapGraph.Link in graph.links:
		var back: Array = [link.to_map, link.from_map, link.to_at, link.from_at]
		if drawn.has(back):
			continue
		var line := Line2D.new()
		drawn[[link.from_map, link.to_map, link.from_at, link.to_at]] = line
		line.width = LINE_WIDTH
		line.default_color = LINE_COLOR
		line.points = PackedVector2Array([link.from_at, link.to_at])
		lines.add_child(line)
		_lines.get_or_add(link.from_map, []).append(line)
		_lines.get_or_add(link.to_map, []).append(line)
	show_current_map(current_map)


func _on_visibility_changed() -> void:
	_pressed = false
	if visible and _built:
		show_current_map(current_map, current_at)


func _on_search(text: String) -> void:
	var map_id: int = find_map(text)
	if map_id != 0:
		center_on(map_id)
		_hover(map_id)
	(get_node(SEARCH) as LineEdit).release_focus()


func _on_canvas_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null:
		match button.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if button.pressed:
					_zoom_about(button.position, ZOOM_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				if button.pressed:
					_zoom_about(button.position, 1.0 / ZOOM_STEP)
			MOUSE_BUTTON_LEFT:
				if button.pressed:
					_pressed = true
					_dragged = false
					_press_at = button.position
				elif _pressed:
					_pressed = false
					if not _dragged:
						_click(button.position)
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion == null:
		return
	if _pressed:
		if motion.position.distance_to(_press_at) > DRAG_THRESHOLD:
			_dragged = true
		if _dragged:
			_pan += motion.relative
			_apply_view()
	else:
		_hover(get_map_at(motion.position))
	accept_event()


## A click that wasn't a drag: a teleport to the spot of the map under it.
func _click(at: Vector2) -> void:
	var map_id: int = get_map_at(at)
	if map_id == 0:
		return
	var node: MapGraph.MapNode = _boxes[map_id].map
	var world: Vector2 = node.to_world(to_graph(at) - node.position)
	teleport_requested.emit(map_id, roundi(world.x), roundi(world.y))


func _zoom_about(at: Vector2, factor: float) -> void:
	var zoom: float = clampf(_zoom * factor, MIN_ZOOM, MAX_ZOOM)
	# The graph point under the cursor stays under it.
	_pan = at - (at - _pan) * (zoom / _zoom)
	_zoom = zoom
	_apply_view()


func _apply_view() -> void:
	var world: Control = get_node(WORLD)
	world.position = _pan.round()
	world.scale = Vector2(_zoom, _zoom)
	(get_node(ZOOM_LABEL) as Label).text = "%d%%" % roundi(_zoom * 100.0)


func _hover(map_id: int) -> void:
	if map_id == _hovered:
		return
	_set_hover_look(_hovered, false)
	_hovered = map_id
	_set_hover_look(_hovered, true)
	(get_node(INFO) as Control).visible = map_id != 0
	if map_id != 0:
		_show_info(map_id)


func _set_hover_look(map_id: int, on: bool) -> void:
	var box: MapViewerBox = _boxes.get(map_id)
	if box == null:
		return
	if map_id == current_map:
		box.set_look(MapViewerBox.Look.CURRENT)
	else:
		box.set_look(MapViewerBox.Look.HOVERED if on else MapViewerBox.Look.PLAIN)
	for line: Line2D in _lines.get(map_id, []):
		line.default_color = HOVERED_LINE_COLOR if on else LINE_COLOR


## Fills the info panel for map [param map_id].
func _show_info(map_id: int) -> void:
	var node: MapGraph.MapNode = _boxes[map_id].map
	var lines: Array[String] = ["[b]%s[/b]" % node.map_name]
	if not node.street_name.is_empty():
		lines.append(node.street_name)
	lines.append("Map %d%s" % [node.id, "  (town)" if node.town else ""])
	var players: Array = _players.get(map_id, [])
	if not players.is_empty():
		lines.append("")
		lines.append("[color=#4dff66]Players (%d)[/color]" % players.size())
		lines.append_array(
			_cut(
				players.map(
					func(player: Array) -> String:
						return str(player[0]),
				)
			)
		)
	if not node.npcs.is_empty():
		var names: Dictionary[String, bool] = { }
		for npc: Dictionary in node.npcs:
			names[_npc_names.get(int(npc["id"]), str(npc["id"]))] = true
		lines.append("")
		lines.append("[color=#ffe633]NPCs (%d)[/color]" % node.npcs.size())
		lines.append_array(_cut(names.keys()))
	if not node.mob_counts.is_empty():
		lines.append("")
		lines.append("[color=#ff4d4d]Mobs (%d)[/color]" % node.mobs.size())
		var mobs: Array = []
		for mob_id: int in node.mob_counts:
			mobs.append("%s × %d" % [_mob_names.get(mob_id, str(mob_id)), node.mob_counts[mob_id]])
		lines.append_array(_cut(mobs))
	var targets: Array = []
	for portal: Dictionary in node.portals:
		var target: MapGraph.MapNode = graph.nodes.get(int(portal["target_map"]))
		if target != null and target.id != node.id:
			targets.append("%s → %s" % [portal["name"], target.map_name])
		elif not str(portal["script"]).is_empty():
			targets.append("%s → script %s" % [portal["name"], portal["script"]])
	if not targets.is_empty():
		lines.append("")
		lines.append("[color=#4dbfff]Portals (%d)[/color]" % targets.size())
		lines.append_array(_cut(targets))
	(get_node(INFO_TEXT) as RichTextLabel).text = "\n".join(lines)


## [param entries] as text lines, the list cut at [constant MAX_LISTED] with a count of the rest.
static func _cut(entries: Array) -> Array[String]:
	var lines: Array[String] = []
	for index: int in mini(entries.size(), MAX_LISTED):
		lines.append(str(entries[index]))
	if entries.size() > MAX_LISTED:
		lines.append("… and %d more" % (entries.size() - MAX_LISTED))
	return lines
