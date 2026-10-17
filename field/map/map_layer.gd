@tool
## One of a map's eight rendering layers: its [code]Objects[/code] ([MapObject]s), then its [code]Tiles[/code]
## ([MapTile]s), then the characters, mobs and NPCs standing in it ([code]Life[/code], filled by the field).
##
## Objects draw in object z order, tiles in sprite z, then map zM order; nodes of equal order keep their
## order in the scene. The order is applied when the layer enters the tree.
class_name MapLayer
extends Node2D

## The Map/Tile set every tile of the layer takes its sprite from (WZ "info/tS").
@export var tile_set_name: String

## Where the field puts what stands in this layer.
var life: Node2D:
	get:
		return get_node_or_null(^"Life") as Node2D


func _ready() -> void:
	_sort(get_node_or_null(^"Objects"), func(node: MapObject) -> Array: return [node.z])
	_sort(get_node_or_null(^"Tiles"), func(node: MapTile) -> Array: return [node.get_sprite_z(), node.z_m])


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
		for node: MapTile in tiles.get_children():
			data.tiles.append(node.to_data())
	return data


## Reorders the children of [param container] by [param key] (an [Array] compared element by element),
## keeping the scene order between equal keys.
static func _sort(container: Node, key: Callable) -> void:
	if container == null:
		return
	var entries: Array = []
	for node: Node in container.get_children():
		entries.append([key.call(node), entries.size(), node])
	entries.sort_custom(func(a: Array, b: Array) -> bool:
			var a_key: Array = a[0]
			var b_key: Array = b[0]
			for index: int in a_key.size():
				if a_key[index] != b_key[index]:
					return a_key[index] < b_key[index]
			return a[1] < b[1])
	for index: int in entries.size():
		container.move_child(entries[index][2], index)
