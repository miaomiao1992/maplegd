@tool
## One of a map's eight rendering layers: its [code]Objects[/code] ([MapObject]s), then its [code]Tiles[/code],
## then the characters, mobs and NPCs standing in it ([code]Life[/code], filled by the field).
##
## Tiles are [TileMapLayer]s using the layer's Godot tile set (drawn in order, each by cell), or [MapTile] nodes
## where tiles are off the grid. Objects draw in object z order, tile nodes by sprite z − 10 · zM, then map order;
## nodes of equal order keep their order in the scene. The order is applied when the layer enters the tree.
class_name MapLayer
extends Node2D

## The Map/Tile set every tile of the layer takes its sprite from (WZ "info/tS").
@export var tile_set_name: String

## Where the field puts what stands in this layer.
var life: Node2D:
	get:
		return get_node_or_null(^"Life") as Node2D


func _ready() -> void:
	_sort(
		get_node_or_null(^"Objects"),
		func(node: MapObject) -> Array:
			return [node.z],
	)
	# Tiles: canvas z − 10 · zM (map-rendering.md 13).
	_sort(
		get_node_or_null(^"Tiles"),
		func(node: Node) -> Array:
			return [node.get_sprite_z() - 10 * node.z_m] if node is MapTile else [0],
	)


## The layer's tile set, or null.
func get_tile_set() -> MapTileSetData:
	MapScene.use_assets_of(self)
	return Assets.tile_set(tile_set_name) if not tile_set_name.is_empty() else null


## Collects the layer's tiles and objects, as [MapLayerData].
func to_data() -> MapLayerData:
	var data := MapLayerData.new()
	data.tile_set_name = tile_set_name
	var objects: Node = get_node_or_null(^"Objects")
	if objects != null:
		for node: MapObject in objects.get_children():
			data.objects.append(node.to_data())
	var tiles: Node = get_node_or_null(^"Tiles")
	if tiles != null:
		for node: Node in tiles.get_children():
			if node is MapTile:
				data.tiles.append(node.to_data())
			elif node is TileMapLayer:
				_append_tiles(node, node.get_index(), data.tiles)
	return data


## Adds the tiles painted in [param layer] to [param tiles]; their zM is the layer's [param order] (tile map
## layers keep the draw order themselves).
static func _append_tiles(layer: TileMapLayer, order: int, tiles: Array[MapTileData]) -> void:
	var offset := Vector2i(layer.position.round())
	for cell: Vector2i in layer.get_used_cells():
		var tile_data: TileData = layer.get_cell_tile_data(cell)
		if tile_data == null:
			continue
		var tile := MapTileData.new()
		var at: Vector2i = cell * MapTileSetBuilder.CELL_SIZE + offset
		tile.x = at.x
		tile.y = at.y
		tile.variant = str(tile_data.get_custom_data(MapTileSetBuilder.VARIANT_DATA))
		tile.number = int(tile_data.get_custom_data(MapTileSetBuilder.NUMBER_DATA))
		tile.z_m = order
		tiles.append(tile)


## Reorders the children of [param container] by [param key] (an [Array] compared element by element),
## keeping the scene order between equal keys.
static func _sort(container: Node, key: Callable) -> void:
	if container == null:
		return
	var entries: Array = []
	for node: Node in container.get_children():
		entries.append([key.call(node), entries.size(), node])
	entries.sort_custom(
		func(a: Array, b: Array) -> bool:
			var a_key: Array = a[0]
			var b_key: Array = b[0]
			for index: int in a_key.size():
				if a_key[index] != b_key[index]:
					return a_key[index] < b_key[index]
			return a[1] < b[1],
	)
	for index: int in entries.size():
		container.move_child(entries[index][2], index)
