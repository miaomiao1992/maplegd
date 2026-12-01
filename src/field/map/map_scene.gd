@tool
## A map as an editable scene: its backgrounds, eight layers of objects and tiles, portals and foregrounds draw
## in the editor as in the game, while footholds, ladders / ropes and life spawns are marked there. The game and
## the server read the map's rules back with [method to_data].
##
## Draw order follows the children: [code]Backgrounds[/code], [code]Layer0[/code]-[code]Layer7[/code],
## [code]Portals[/code], [code]Foregrounds[/code]; [code]Footholds[/code] and [code]LadderRopes[/code] only draw
## in the editor. The mobs and NPCs placed in the map stand in their layer's [code]Life[/code].
class_name MapScene
extends Node2D

const LAYER_COUNT: int = 8

## The map's id (its "Map/Map/MapN/<id>.img").
@export var map_id: int
## General settings: view range, field limits, music, ...
@export var info: MapInfoData
## The map's names (String/Map.img), e.g. "Henesys" on "Victoria Road". Empty in scenes saved before they were
## kept here: [method to_data] then reads them from the converted map.
@export var map_name: String = ""
@export var street_name: String = ""
## Its minimap (null without one; scenes saved before it was kept here read the converted map's).
@export var minimap: MinimapData
## Its time-of-day clock's area (empty for none).
@export var clock := Rect2i()
## The converted client data the map's sprites come from (e.g. "res://assets_cw"); the editor loads them from
## there, the game from the field's asset root.
@export_dir var asset_root: String


func _enter_tree() -> void:
	use_assets_of(self)


## In the editor, points [Assets] at the asset root of the map [param node] belongs to, before the node loads
## its sprites (script reloads reset [member Assets.root]). The game keeps the field's asset root.
static func use_assets_of(node: Node) -> void:
	if not Engine.is_editor_hint():
		return
	var map: MapScene = node as MapScene if node is MapScene else node.owner as MapScene
	if map != null and not map.asset_root.is_empty():
		Assets.root = map.asset_root


## Returns rendering layer [param index] (0-7).
func get_layer(index: int) -> MapLayer:
	return get_node(NodePath("Layer%d" % clampi(index, 0, LAYER_COUNT - 1))) as MapLayer


## The mobs and NPCs placed in the map's layers, in placement order.
func get_placed_life() -> Array[Node2D]:
	var placed: Array[Node2D] = []
	for index: int in LAYER_COUNT:
		var life: Node2D = get_layer(index).life
		for node: Node in life.get_children() if life != null else []:
			if node is Mob or node is Npc:
				placed.append(node)
	placed.sort_custom(
		func(a: Node2D, b: Node2D) -> bool:
			return a.get(&"spawn_id") < b.get(&"spawn_id"),
	)
	return placed


## Collects the map from its nodes, as [MapData].
func to_data() -> MapData:
	var data := MapData.new()
	data.id = map_id
	data.info = info if info != null else MapInfoData.new()
	data.map_name = map_name
	data.street_name = street_name
	data.minimap = minimap
	data.clock = clock
	# Seats and reactors aren't edited in scenes: they always come from the converted map.
	var converted: MapData = Assets.map_data(map_id)
	if converted != null:
		data.seats = converted.seats
		data.reactors = converted.reactors
		data.ship = converted.ship
	if (map_name.is_empty() and street_name.is_empty()) or minimap == null:
		if converted != null:
			data.map_name = converted.map_name if data.map_name.is_empty() else data.map_name
			data.street_name = converted.street_name if data.street_name.is_empty() else data.street_name
			data.minimap = converted.minimap if data.minimap == null else data.minimap
			data.clock = converted.clock if data.clock.has_area() == false else data.clock
	for node: MapFoothold in _children_of(&"Footholds"):
		data.footholds.append(node.to_data())
	for node: MapLadderRope in _children_of(&"LadderRopes"):
		data.ladder_ropes.append(node.to_data())
	for node: MapPortal in _children_of(&"Portals"):
		data.portals.append(node.to_data())
	for placed: Node2D in get_placed_life():
		data.life.append(placed.call(&"to_life_data"))
	for node: MapBackground in _children_of(&"Backgrounds") + _children_of(&"Foregrounds"):
		if node.data != null:
			data.backgrounds.append(node.data)
	data.backgrounds.sort_custom(
		func(a: BackgroundData, b: BackgroundData) -> bool:
			return a.id < b.id,
	)
	for index: int in LAYER_COUNT:
		data.layers.append(get_layer(index).to_data())
	return data


func _children_of(container: StringName) -> Array[Node]:
	var node: Node = get_node_or_null(NodePath(container))
	return node.get_children() if node != null else []
