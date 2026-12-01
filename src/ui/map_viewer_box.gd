## One map of the dev tools' map viewer ([MapViewer]), on its scene (res://ui/<client>/MapViewerBox.tscn): the
## map's minimap picture in a frame the color of its town, its name above, its counts below, and small squares for
## its portals, NPCs, mob spawns (while the map is pointed at) and the players in it.
class_name MapViewerBox
extends Control

enum Look {
	PLAIN,
	HOVERED,
	CURRENT,
}

const PICTURE: NodePath = ^"Picture"
const FRAME: NodePath = ^"Frame"
const MARKERS: NodePath = ^"Markers"
const MOB_MARKERS: NodePath = ^"MobMarkers"
const PLAYER_MARKERS: NodePath = ^"PlayerMarkers"
const TITLE: NodePath = ^"Title"
const COUNTS: NodePath = ^"Counts"
const MARKER_SIZE := Vector2(4, 4)
const FRAME_COLORS: Dictionary[Look, Color] = {
	Look.PLAIN: Color(0.75, 0.75, 0.75),
	Look.HOVERED: Color.WHITE,
	Look.CURRENT: Color(1.0, 0.85, 0.2),
}
const NO_PICTURE_COLOR := Color(0.25, 0.25, 0.28)
const PORTAL_COLOR := Color(0.3, 0.75, 1.0)
const SCRIPT_PORTAL_COLOR := Color(0.8, 0.5, 1.0)
## A portal the game doesn't draw (hidden until the character is near, or always).
const HIDDEN_PORTAL_COLOR := Color(0.62, 0.62, 0.68)
const HIDDEN_PORTAL_TYPES: Array[int] = [
	PortalList.Type.HIDDEN,
	PortalList.Type.CHANGEABLE_HIDDEN,
	PortalList.Type.SCRIPT_HIDDEN,
	PortalList.Type.HIDDEN_ANIMATED,
	PortalList.Type.SCRIPT_HIDDEN_ANIMATED,
]
const TITLE_COLOR := Color.WHITE
const TOWN_TITLE_COLOR := Color(1.0, 0.6, 0.15)
const NPC_COLOR := Color(1.0, 0.9, 0.2)
const MOB_COLOR := Color(1.0, 0.3, 0.3)
const PLAYER_COLOR := Color(0.3, 1.0, 0.4)
const TITLE_HEIGHT: float = 18.0

var map: MapGraph.MapNode
## The frame's color while the map is neither pointed at nor the character's: its town's
## ([method MapViewer.get_region_color]).
var region_color: Color = FRAME_COLORS[Look.PLAIN]
var _mobs_made: bool = false


## Shows [param node] with its town's [param color]: the picture, the portal and NPC squares, the labels.
func set_up(node: MapGraph.MapNode, color: Color = FRAME_COLORS[Look.PLAIN]) -> void:
	map = node
	region_color = color
	name = "Map%d" % node.id
	position = node.position
	size = node.size
	var picture := get_node(PICTURE) as TextureRect
	picture.texture = node.picture
	picture.size = node.size
	picture.self_modulate = Color.WHITE if node.picture != null else NO_PICTURE_COLOR
	(get_node(FRAME) as ReferenceRect).size = node.size
	var title := get_node(TITLE) as Label
	title.text = "%s  %d" % [node.map_name, node.id]
	title.self_modulate = TOWN_TITLE_COLOR if node.town else TITLE_COLOR
	title.position = Vector2(0.0, -TITLE_HEIGHT)
	var markers: Control = get_node(MARKERS)
	for portal: Dictionary in node.portals:
		_add_marker(markers, portal["at"], get_portal_color(portal))
	for npc: Dictionary in node.npcs:
		_add_marker(markers, npc["at"], NPC_COLOR)
	set_players([])
	set_look(Look.PLAIN)


## The players in the map now, each [name, x, y]: their squares and the count under the map.
func set_players(players: Array) -> void:
	var markers: Control = get_node(PLAYER_MARKERS)
	for child: Node in markers.get_children():
		markers.remove_child(child)
		child.queue_free()
	for player: Array in players:
		_add_marker(markers, Vector2(float(player[1]), float(player[2])), PLAYER_COLOR)
	var counts := get_node(COUNTS) as Label
	var parts: Array[String] = []
	if not map.npcs.is_empty():
		parts.append("%d NPC" % map.npcs.size())
	if not map.mobs.is_empty():
		parts.append("%d mob" % map.mobs.size())
	if not players.is_empty():
		parts.append("%d player" % players.size())
	counts.text = "  ".join(parts)
	counts.position = Vector2(0.0, size.y + 1.0)


## The frame's color (its town's while it is plain), and the mob spawn squares while the map is pointed at or the
## character is in it.
func set_look(look: Look) -> void:
	(get_node(FRAME) as ReferenceRect).border_color = (region_color if look == Look.PLAIN else FRAME_COLORS[look])
	var mob_markers: Control = get_node(MOB_MARKERS)
	mob_markers.visible = look != Look.PLAIN
	if mob_markers.visible and not _mobs_made:
		_mobs_made = true
		for mob: Dictionary in map.mobs:
			_add_marker(mob_markers, mob["at"], MOB_COLOR)


## A portal square's color: hidden portals their own, then script portals, then the rest.
static func get_portal_color(portal: Dictionary) -> Color:
	if int(portal["type"]) in HIDDEN_PORTAL_TYPES:
		return HIDDEN_PORTAL_COLOR
	return SCRIPT_PORTAL_COLOR if not str(portal["script"]).is_empty() else PORTAL_COLOR


## Whether canvas point [param at] is in the picture.
func has_canvas_point(at: Vector2) -> bool:
	return Rect2(position, size).has_point(at)


func _add_marker(parent: Control, world_at: Vector2, color: Color) -> void:
	var marker := ColorRect.new()
	marker.color = color
	marker.size = MARKER_SIZE
	marker.position = (map.to_picture(world_at) - MARKER_SIZE / 2.0).round()
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(marker)
