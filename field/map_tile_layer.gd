## Draws every tile of one map layer in a single pass, ordered by tile z, then map zM, then map order.
class_name MapTileLayer
extends Node2D

## Tiles as [code][z, z_m, index, texture, top_left][/code] in draw order.
var _tiles: Array = []


## Prepares the tiles of [param layer] using sprites from [param tile_set].
func setup(layer: MapLayerData, tile_set: MapTileSetData) -> void:
	_tiles.clear()
	if tile_set == null:
		return
	for index: int in layer.tiles.size():
		var tile: MapTileData = layer.tiles[index]
		var sprite: SpriteData = tile_set.get_sprite(tile.variant, tile.number)
		if sprite == null or sprite.texture == null:
			continue
		_tiles.append([sprite.z, tile.z_m, index, sprite.texture, Vector2(tile.x - sprite.origin.x, tile.y - sprite.origin.y)])
	_tiles.sort_custom(func(a: Array, b: Array) -> bool:
			if a[0] != b[0]:
				return a[0] < b[0]
			if a[1] != b[1]:
				return a[1] < b[1]
			return a[2] < b[2])
	queue_redraw()


func _draw() -> void:
	for tile: Array in _tiles:
		draw_texture(tile[3], tile[4])
