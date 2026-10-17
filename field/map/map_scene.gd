@tool
## A map as an editable scene: its backgrounds, eight layers of objects and tiles, portals and foregrounds draw
## in the editor as in the game, while footholds, ladders / ropes and life spawns are marked there. The game and
## the server read the map's rules back with [method to_data].
##
## Draw order follows the children: [code]Backgrounds[/code], [code]Layer0[/code]-[code]Layer7[/code],
## [code]Portals[/code], [code]Foregrounds[/code]; [code]Footholds[/code], [code]LadderRopes[/code] and
## [code]Life[/code] (the mob spawn points) only draw in the editor. NPCs stand in their layer's
## [code]Life[/code].
class_name MapScene
extends Node2D

const LAYER_COUNT: int = 8

## The map's id (its "Map/Map/MapN/<id>.img").
@export var map_id: int
## General settings: view range, field limits, music, ...
@export var info: MapInfoData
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


## The NPCs placed in the map's layers, in placement order.
func get_npcs() -> Array[Npc]:
	var npcs: Array[Npc] = []
	for index: int in LAYER_COUNT:
		var life: Node2D = get_layer(index).life
		for node: Node in life.get_children() if life != null else []:
			if node is Npc:
				npcs.append(node)
	npcs.sort_custom(func(a: Npc, b: Npc) -> bool: return a.spawn_id < b.spawn_id)
	return npcs


## Collects the map from its nodes, as [MapData].
func to_data() -> MapData:
	var data := MapData.new()
	data.id = map_id
	data.info = info if info != null else MapInfoData.new()
	for node: MapFoothold in _children_of(&"Footholds"):
		data.footholds.append(node.to_data())
	for node: MapLadderRope in _children_of(&"LadderRopes"):
		data.ladder_ropes.append(node.to_data())
	for node: MapPortal in _children_of(&"Portals"):
		data.portals.append(node.to_data())
	for node: MapLife in _children_of(&"Life"):
		data.life.append(node.to_data())
	for npc: Npc in get_npcs():
		data.life.append(npc.to_life_data())
	data.life.sort_custom(func(a: LifeData, b: LifeData) -> bool: return a.id < b.id)
	for node: MapBackground in _children_of(&"Backgrounds") + _children_of(&"Foregrounds"):
		if node.data != null:
			data.backgrounds.append(node.data)
	data.backgrounds.sort_custom(func(a: BackgroundData, b: BackgroundData) -> bool: return a.id < b.id)
	for index: int in LAYER_COUNT:
		data.layers.append(get_layer(index).to_data())
	return data


func _children_of(container: StringName) -> Array[Node]:
	var node: Node = get_node_or_null(NodePath(container))
	return node.get_children() if node != null else []
