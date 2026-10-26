## Builds a [MapScene] from converted [MapData], node by node, ready to play or to save as an editable scene.
## Mobs and NPCs are instances of their template's scene ([method Assets.instantiate_mob],
## [method Assets.instantiate_npc]), placed in the layer of the foothold they stand on.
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
	map.map_name = data.map_name
	map.street_name = data.street_name
	map.minimap = data.minimap
	map.clock = data.clock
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
	var foothold_layers: Dictionary = { }
	for foothold: FootholdData in data.footholds:
		foothold_layers[foothold.id] = foothold.layer
	# Mobs first: they draw behind the NPCs in a layer.
	for wanted: LifeData.Type in [LifeData.Type.MOB, LifeData.Type.NPC]:
		for spawn: LifeData in data.life:
			if spawn.type == wanted:
				_add_life(map, spawn, foothold_layers.get(spawn.foothold_id, 0), for_saving)
	return map


## Where the scene of map [param map_id] from [param asset_root]'s client is saved: e.g.
## "res://maps/cw/010001000.tscn" for "res://assets_cw".
static func get_scene_path(asset_root: String, map_id: int) -> String:
	return "%s/%s/%09d.tscn" % [SCENE_FOLDER, Assets.get_client_name(asset_root), map_id]


## Places mob or NPC [param spawn] in [param layer] (nothing when its template wasn't converted). Only the
## instance's root belongs to the map, so a saved template scene stays an instance.
static func _add_life(map: MapScene, spawn: LifeData, layer: int, for_saving: bool) -> void:
	var placed: Node2D
	if spawn.type == LifeData.Type.MOB:
		placed = Assets.instantiate_mob(spawn.template_id, for_saving)
	else:
		placed = Assets.instantiate_npc(spawn.template_id, for_saving)
	if placed == null:
		return
	placed.name = &"%s%d" % ["Mob" if spawn.type == LifeData.Type.MOB else "Npc", spawn.id]
	placed.position = Vector2(spawn.x, spawn.cy)
	if spawn.flipped:
		placed.scale.x = -1.0
	for property: Array in [
		[&"spawn_id", spawn.id],
		[&"spawn_y", spawn.y],
		[&"foothold_id", spawn.foothold_id],
		[&"range_left", spawn.range_left],
		[&"range_right", spawn.range_right],
		[&"respawn_time", spawn.respawn_time],
		[&"spawn_hidden", spawn.hidden],
	]:
		placed.set(property[0], property[1])
	_add(map.get_layer(layer).life, placed, map)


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
	if _add_tile_map_layers(tiles, data, map):
		return
	for tile_index: int in data.tiles.size():
		var tile: MapTileData = data.tiles[tile_index]
		var node := MapTile.new()
		node.name = &"Tile%d" % tile_index
		node.position = Vector2(tile.x, tile.y)
		node.variant = tile.variant
		node.number = tile.number
		node.z_m = tile.z_m
		_add(tiles, node, map)


## Puts the tiles of [param data] into [TileMapLayer]s under [param tiles], keeping the client's draw order
## (sprite z − 10 · zM, then map order; map-rendering.md 13). Layers are drawn in order, each with one grid offset (on the grid or
## half a cell off, [method MapTileSetBuilder.get_grid_offset]) and its cells by [method _is_drawn_before]; a
## tile goes to the first layer of its offset where its cell is free and every tile it overlaps is drawn before
## it. Returns false, adding nothing, when a tile is off the grid or the tile set can't be had (the tiles stay
## nodes).
static func _add_tile_map_layers(tiles: Node2D, data: MapLayerData, map: MapScene) -> bool:
	var tile_set: TileSet = Assets.tile_map_set(data.tile_set_name) if not data.tile_set_name.is_empty() else null
	var sprites: MapTileSetData = Assets.tile_set(data.tile_set_name) if tile_set != null else null
	if sprites == null or data.tiles.is_empty():
		return false
	var sources: Dictionary = MapTileSetBuilder.get_sources(tile_set)
	# [z, z_m, index, offset, cell, source, rect] per drawn tile.
	var entries: Array = []
	for index: int in data.tiles.size():
		var tile: MapTileData = data.tiles[index]
		var offset: Vector2i = MapTileSetBuilder.get_grid_offset(tile.x, tile.y)
		if offset.x < 0:
			return false
		var sprite: SpriteData = sprites.get_sprite(tile.variant, tile.number)
		if sprite == null or sprite.texture == null:
			continue
		@warning_ignore("integer_division")
		var cell: Vector2i = (Vector2i(tile.x, tile.y) - offset) / MapTileSetBuilder.CELL_SIZE
		var rect := Rect2i(Vector2i(tile.x, tile.y) - sprite.origin, Vector2i(sprite.texture.get_size()))
		entries.append([sprite.z, tile.z_m, index, offset, cell, sources.get([tile.variant, tile.number], -1), rect])
	# Draw order: canvas z − 10 · zM (map-rendering.md 13: 30000·p − 10·zM + z + 19990), then file order (Phase 3
	# audit RND-03; a higher zM draws lower).
	entries.sort_custom(
		func(a: Array, b: Array) -> bool:
			var a_key: int = int(a[0]) - 10 * int(a[1])
			var b_key: int = int(b[0]) - 10 * int(b[1])
			if a_key != b_key:
				return a_key < b_key
			return a[2] < b[2],
	)
	# Per layer: its offset and its occupied cells; per tile: its layer.
	var layer_offsets: Array[Vector2i] = []
	var occupied: Array[Dictionary] = []
	var layer_of: Array[int] = []
	for index: int in entries.size():
		var offset: Vector2i = entries[index][3]
		var cell: Vector2i = entries[index][4]
		var chosen: int = occupied.size()
		for candidate: int in occupied.size():
			if (
				layer_offsets[candidate] == offset and not occupied[candidate].has(cell)
				and _fits_layer(entries, layer_of, index, candidate)
			):
				chosen = candidate
				break
		if chosen == occupied.size():
			layer_offsets.append(offset)
			occupied.append({ })
		occupied[chosen][cell] = true
		layer_of.append(chosen)
	var layers: Array[TileMapLayer] = []
	for index: int in occupied.size():
		var layer := TileMapLayer.new()
		layer.name = &"TileLayer%d" % index
		layer.position = Vector2(layer_offsets[index])
		layer.tile_set = tile_set
		layer.rendering_quadrant_size = 1
		_add(tiles, layer, map)
		layers.append(layer)
	for index: int in entries.size():
		layers[layer_of[index]].set_cell(entries[index][4], entries[index][5], Vector2i.ZERO)
	return true


## Whether tile [param index] of [param entries] (in draw order) may go in layer [param layer]: every earlier
## tile it overlaps is in an earlier layer, or in this one and drawn before it there.
static func _fits_layer(entries: Array, layer_of: Array[int], index: int, layer: int) -> bool:
	for earlier: int in index:
		if not (entries[earlier][6] as Rect2i).intersects(entries[index][6]):
			continue
		if layer_of[earlier] > layer:
			return false
		if layer_of[earlier] == layer and not _is_drawn_before(entries[earlier][4], entries[index][4]):
			return false
	return true


## Whether a tile map layer (one rendering quadrant per cell) draws [param cell] before [param other]: by
## position, top to bottom, then left to right.
static func _is_drawn_before(cell: Vector2i, other: Vector2i) -> bool:
	return cell.y < other.y or (cell.y == other.y and cell.x < other.x)


static func _add_container(parent: Node, container_name: StringName, owner_node: Node = null) -> Node2D:
	var container := Node2D.new()
	container.name = container_name
	_add(parent, container, owner_node if owner_node != null else parent)
	return container


static func _add(parent: Node, node: Node, owner_node: Node) -> void:
	parent.add_child(node)
	node.owner = owner_node
