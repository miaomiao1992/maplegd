## Builds a [MapScene] from converted [MapData], node by node, ready to play or to save as an editable scene.
## NPCs are instances of their template's scene ([method Assets.instantiate_npc]), placed in the layer of the
## foothold they stand on; mobs are spawn points ([MapLife]).
class_name MapSceneBuilder
extends RefCounted

## Folder of the saved (editable, tracked) map scenes, one subfolder per client.
const SCENE_FOLDER: String = "res://maps"


## Returns the scene of [param data]; every node is owned by its root, so it can be packed and saved
## ([param for_saving] instances the NPC scenes for that).
static func build(data: MapData, for_saving: bool = false) -> MapScene:
	var map := MapScene.new()
	map.name = &"Map%09d" % data.id
	map.map_id = data.id
	map.asset_root = Assets.root
	# Copies, so a saved scene holds them itself instead of pointing into the converted map.
	map.info = data.info.duplicate() if data.info != null else MapInfoData.new()
	var backgrounds: Node2D = _add_container(map, &"Backgrounds")
	for index: int in MapScene.LAYER_COUNT:
		_add_layer(map, data.layers[index] if index < data.layers.size() else MapLayerData.new(), index)
	var portals: Node2D = _add_container(map, &"Portals")
	var foregrounds: Node2D = _add_container(map, &"Foregrounds")
	var footholds: Node2D = _add_container(map, &"Footholds")
	var ladder_ropes: Node2D = _add_container(map, &"LadderRopes")
	var life: Node2D = _add_container(map, &"Life")
	for background: BackgroundData in data.backgrounds:
		if background.background_set_name.is_empty():
			continue
		var node := MapBackground.new()
		node.name = &"Background%d" % background.id
		node.data = background.duplicate()
		_add(foregrounds if background.front else backgrounds, node, map)
	for portal: PortalData in data.portals:
		var node := MapPortal.new()
		node.name = &"Portal%d" % portal.id
		node.position = Vector2(portal.x, portal.y)
		node.id = portal.id
		node.portal_name = portal.portal_name
		node.type = portal.type as PortalList.Type
		node.target_map = portal.target_map
		node.target_portal_name = portal.target_portal_name
		node.script_name = portal.script_name
		node.properties = portal.properties
		_add(portals, node, map)
	for foothold: FootholdData in data.footholds:
		var node := MapFoothold.new()
		node.name = &"Foothold%d" % foothold.id
		node.position = Vector2(foothold.x1, foothold.y1)
		node.end = Vector2i(foothold.x2 - foothold.x1, foothold.y2 - foothold.y1)
		node.id = foothold.id
		node.layer = foothold.layer
		node.group = foothold.group
		node.prev_id = foothold.prev_id
		node.next_id = foothold.next_id
		node.force = foothold.force
		node.cant_through = foothold.cant_through
		node.forbid_fall_down = foothold.forbid_fall_down
		_add(footholds, node, map)
	for ladder_rope: LadderRopeData in data.ladder_ropes:
		var node := MapLadderRope.new()
		node.name = &"%s%d" % ["Ladder" if ladder_rope.is_ladder else "Rope", ladder_rope.id]
		node.position = Vector2(ladder_rope.x, ladder_rope.y1)
		node.length = ladder_rope.y2 - ladder_rope.y1
		node.id = ladder_rope.id
		node.is_ladder = ladder_rope.is_ladder
		node.has_upper_foothold = ladder_rope.has_upper_foothold
		node.layer = ladder_rope.layer
		_add(ladder_ropes, node, map)
	var foothold_layers: Dictionary = {}
	for foothold: FootholdData in data.footholds:
		foothold_layers[foothold.id] = foothold.layer
	for spawn: LifeData in data.life:
		if spawn.type == LifeData.Type.NPC:
			_add_npc(map, spawn, foothold_layers.get(spawn.foothold_id, 0), for_saving)
			continue
		var node := MapLife.new()
		node.name = &"%s%d" % ["Mob" if spawn.type == LifeData.Type.MOB else "Npc", spawn.id]
		node.position = Vector2(spawn.x, spawn.y)
		node.type = spawn.type
		node.template_id = spawn.template_id
		node.id = spawn.id
		node.cy = spawn.cy
		node.foothold_id = spawn.foothold_id
		node.flipped = spawn.flipped
		node.range_left = spawn.range_left
		node.range_right = spawn.range_right
		node.respawn_time = spawn.respawn_time
		node.spawn_hidden = spawn.hidden
		_add(life, node, map)
	return map


## Where the scene of map [param map_id] from [param asset_root]'s client is saved: e.g.
## "res://maps/cw/010001000.tscn" for "res://assets_cw".
static func get_scene_path(asset_root: String, map_id: int) -> String:
	return "%s/%s/%09d.tscn" % [SCENE_FOLDER, Assets.get_client_name(asset_root), map_id]


## Places NPC [param spawn] in [param layer] (nothing when its template wasn't converted). Only the instance's
## root belongs to the map, so a saved template scene stays an instance.
static func _add_npc(map: MapScene, spawn: LifeData, layer: int, for_saving: bool) -> void:
	var npc: Npc = Assets.instantiate_npc(spawn.template_id, for_saving)
	if npc == null:
		return
	npc.name = &"Npc%d" % spawn.id
	npc.position = Vector2(spawn.x, spawn.y)
	if spawn.flipped:
		npc.scale.x = -1.0
	npc.spawn_id = spawn.id
	npc.cy = spawn.cy
	npc.foothold_id = spawn.foothold_id
	npc.range_left = spawn.range_left
	npc.range_right = spawn.range_right
	npc.respawn_time = spawn.respawn_time
	npc.spawn_hidden = spawn.hidden
	_add(map.get_layer(layer).life, npc, map)


static func _add_layer(map: MapScene, data: MapLayerData, index: int) -> void:
	var layer := MapLayer.new()
	layer.name = &"Layer%d" % index
	layer.tile_set_name = data.tile_set_name
	_add(map, layer, map)
	var objects: Node2D = _add_container(layer, &"Objects", map)
	var tiles: Node2D = _add_container(layer, &"Tiles", map)
	_add_container(layer, &"Life", map)
	for object_index: int in data.objects.size():
		var object: MapObjectData = data.objects[object_index]
		var node := MapObject.new()
		node.name = &"Object%d" % object_index
		node.position = Vector2(object.x, object.y)
		if object.flipped:
			node.scale.x = -1.0
		node.object_set_name = object.object_set_name
		node.animation_path = object.animation_path
		node.z = object.z
		node.z_m = object.z_m
		node.properties = object.properties
		_add(objects, node, map)
	for tile_index: int in data.tiles.size():
		var tile: MapTileData = data.tiles[tile_index]
		var node := MapTile.new()
		node.name = &"Tile%d" % tile_index
		node.position = Vector2(tile.x, tile.y)
		node.variant = tile.variant
		node.number = tile.number
		node.z_m = tile.z_m
		_add(tiles, node, map)


static func _add_container(parent: Node, container_name: StringName, owner_node: Node = null) -> Node2D:
	var container := Node2D.new()
	container.name = container_name
	_add(parent, container, owner_node if owner_node != null else parent)
	return container


static func _add(parent: Node, node: Node, owner_node: Node) -> void:
	parent.add_child(node)
	node.owner = owner_node
