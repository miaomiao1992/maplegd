## The dev tools' map viewer (Shift+F8 in the game, admins only; clone-only, after Rain World's dev map), on its scene
## (res://ui/<client>/MapViewer.tscn): every map as its minimap picture ([MapViewerBox]) on one canvas, laid out as
## the world map has them, joined by a line per portal and per script teleport ([MapGraph] reads and places them;
## the first opening loads every map, a slice per frame). A line nothing leads back along carries an arrow, and each
## map's frame has the color of the town it belongs to, which the legend names. Drag moves the canvas, the wheel
## zooms about the cursor, pointing at a map lists its portals, NPCs, mobs and players, and a click on a spot of a
## map asks for a teleport there ([signal teleport_requested]). The search box moves to the first map whose name or
## id matches.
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
const LEGEND: NodePath = ^"Legend/List"
## The loading slice per frame (ms).
const LOAD_BUDGET_MS: int = 12
const ZOOM_STEP: float = 1.2
const MIN_ZOOM: float = 0.1
const MAX_ZOOM: float = 6.0
## A press that moves further than this before its release is a drag, not a click (px).
const DRAG_THRESHOLD: float = 4.0
const LINE_WIDTH: float = 1.5
const LINE_COLOR := Color(0.55, 0.55, 0.55, 0.7)
## A teleport a script does, not a portal of the map ([member MapGraph.Link.by_script]).
const SCRIPT_LINE_COLOR := Color(0.75, 0.45, 1.0, 0.75)
const HOVERED_LINE_COLOR := Color(1.0, 1.0, 1.0, 1.0)
## The arrow on a line nothing leads back along: how long its barbs are and how far they open (canvas px, radians).
const ARROW_LENGTH: float = 9.0
const ARROW_SPREAD: float = 0.45
## The towns' colors. The towns with the most maps take them, in map id order, so a town keeps its color as maps
## are added; the towns past them share [constant OTHER_REGION_COLOR]. Victoria's towns come out close to the
## colors the game's own world map gives them.
const REGION_COLORS: Array[Color] = [
	Color(0.95, 0.5, 0.55),
	Color(0.35, 0.7, 1.0),
	Color(1.0, 0.6, 0.15),
	Color(0.45, 0.85, 0.35),
	Color(0.9, 0.9, 0.95),
	Color(0.85, 0.75, 0.55),
	Color(0.65, 0.45, 0.25),
	Color(0.7, 0.45, 1.0),
	Color(0.4, 0.8, 0.75),
	Color(0.9, 0.85, 0.35),
]
const OTHER_REGION_COLOR := Color(0.6, 0.6, 0.6)
## A legend row's color patch.
const PATCH_SIZE := Vector2(10, 10)
const LEGEND_FONT_SIZE: int = 12
## Where a line keeps the color it has when nothing is pointed at.
const BASE_COLOR: StringName = &"base_color"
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
## Town map id → the color its maps are framed in ([method get_region_color]).
var _region_colors: Dictionary[int, Color] = { }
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
	var regions: Array[int] = graph.get_regions()
	# The towns with the most maps take the colors, but in id order: a town keeps its color as the world grows.
	var colored: Array[int] = regions.slice(0, REGION_COLORS.size())
	colored.sort()
	for index: int in colored.size():
		_region_colors[colored[index]] = REGION_COLORS[index]
	_fill_legend(colored)
	var box_scene := load(UiSceneBuilder.get_scene_path(Assets.root, BOX_SCENE)) as PackedScene
	var boxes: Control = get_node(BOXES)
	for map_id: int in graph.nodes:
		var box := box_scene.instantiate() as MapViewerBox
		boxes.add_child(box)
		box.set_up(graph.nodes[map_id], get_region_color(graph.nodes[map_id].region))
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
		line.default_color = SCRIPT_LINE_COLOR if link.by_script else LINE_COLOR
		line.set_meta(BASE_COLOR, line.default_color)
		line.points = get_line_points(link)
		lines.add_child(line)
		_lines.get_or_add(link.from_map, []).append(line)
		_lines.get_or_add(link.to_map, []).append(line)
	show_current_map(current_map)


## [param link]'s line: the two ends, and for a one-way link an arrow at the target drawn as two barbs the line
## doubles back along.
static func get_line_points(link: MapGraph.Link) -> PackedVector2Array:
	var points := PackedVector2Array([link.from_at, link.to_at])
	var along: Vector2 = (link.to_at - link.from_at).normalized()
	if not link.one_way or along == Vector2.ZERO:
		return points
	for turn: float in [ARROW_SPREAD, -ARROW_SPREAD]:
		points.append(link.to_at - along.rotated(turn) * ARROW_LENGTH)
		points.append(link.to_at)
	return points


## The color the maps of town [param region] are framed in.
func get_region_color(region: int) -> Color:
	return _region_colors.get(region, OTHER_REGION_COLOR)


## The legend: a row per town of [param regions] (those with a color of their own), then the two kinds of line.
func _fill_legend(regions: Array[int]) -> void:
	var list: Control = get_node(LEGEND)
	for child: Node in list.get_children():
		list.remove_child(child)
		child.queue_free()
	for region: int in regions:
		var node: MapGraph.MapNode = graph.nodes.get(region)
		var region_name: String = node.map_name if node != null else str(region)
		list.add_child(_make_legend_row(get_region_color(region), region_name))
	list.add_child(_make_legend_row(LINE_COLOR, "Portal"))
	list.add_child(_make_legend_row(SCRIPT_LINE_COLOR, "Teleport"))


## One legend row: a patch of [param color] and its [param text].
static func _make_legend_row(color: Color, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var patch := ColorRect.new()
	patch.color = color
	patch.custom_minimum_size = PATCH_SIZE
	patch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(patch)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", LEGEND_FONT_SIZE)
	row.add_child(label)
	return row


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
		line.default_color = HOVERED_LINE_COLOR if on else line.get_meta(BASE_COLOR, LINE_COLOR)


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
