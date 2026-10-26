## Builds a Godot [TileSet] from a converted Map/Tile set ([MapTileSetData]): a [constant CELL_SIZE] grid with
## every sprite as a tile of its own atlas source, drawn with its WZ origin on the cell's top-left corner. Each
## tile's custom data names its variant and number (and keeps its sprite's draw order, "z").
##
## Tiles must land on whole pixels (a half-pixel position samples the texture unevenly): Godot centers a tile on
## its cell, so the cells have a whole-pixel center and odd-sized sprites get a transparent row or column
## added ([method get_padded_image]). Map tiles also sit half a cell off the grid; those go in tile map layers
## moved by [constant HALF_CELL].
class_name MapTileSetBuilder
extends RefCounted

## The base tile; tiles sit on its grid or half a cell off it.
const CELL_SIZE := Vector2i(90, 60)
const HALF_CELL := Vector2i(45, 30)
## Folder of the saved (editable, tracked) tile sets, one subfolder per client.
const SCENE_FOLDER: String = "res://maps/tilesets"
const VARIANT_DATA: String = "variant"
const NUMBER_DATA: String = "number"
const Z_DATA: String = "z"


## Returns the tile set of [param data]. With [param texture_folder], padded textures are saved there (as
## "<variant>_<number>.res") and the tile set refers to those files.
static func build(data: MapTileSetData, texture_folder: String = "") -> TileSet:
	var tile_set := TileSet.new()
	tile_set.tile_size = CELL_SIZE
	for layer: Array in [[VARIANT_DATA, TYPE_STRING], [NUMBER_DATA, TYPE_INT], [Z_DATA, TYPE_INT]]:
		tile_set.add_custom_data_layer()
		tile_set.set_custom_data_layer_name(tile_set.get_custom_data_layers_count() - 1, layer[0])
		tile_set.set_custom_data_layer_type(tile_set.get_custom_data_layers_count() - 1, layer[1])
	var variants: Array = data.variants.keys()
	variants.sort()
	for variant: String in variants:
		for number: int in data.variants[variant].size():
			var sprite: SpriteData = data.get_sprite(variant, number)
			if sprite == null or sprite.texture == null:
				continue
			var source := TileSetAtlasSource.new()
			source.texture = _get_texture(sprite.texture, texture_folder, "%s_%d" % [variant, number])
			source.texture_region_size = Vector2i(source.texture.get_size())
			# Each sprite is its own atlas: nothing to bleed from, and padding would alter its pixels.
			source.use_texture_padding = false
			source.create_tile(Vector2i.ZERO)
			# Custom data needs the source in the tile set.
			tile_set.add_source(source)
			var tile: TileData = source.get_tile_data(Vector2i.ZERO, 0)
			tile.texture_origin = get_texture_origin(source.texture_region_size, sprite.origin)
			tile.set_custom_data(VARIANT_DATA, variant)
			tile.set_custom_data(NUMBER_DATA, number)
			tile.set_custom_data(Z_DATA, sprite.z)
	return tile_set


## Where the tile set of Map/Tile set [param set_name] from [param asset_root]'s client is saved: e.g.
## "res://maps/tilesets/cw/tile_woodMarble.tres".
static func get_tile_set_path(asset_root: String, set_name: String) -> String:
	return "%s/%s/%s.tres" % [SCENE_FOLDER, Assets.get_client_name(asset_root), set_name]


## Where the padded textures of Map/Tile set [param set_name] are saved within [param asset_root] (with the
## client's other data, which isn't tracked).
static func get_texture_folder(asset_root: String, set_name: String) -> String:
	return "%s/map/tile/%s/tile_map" % [asset_root, set_name]


## The texture origin that draws a [param size] sprite (an even size) with its WZ [param origin] on its cell's
## top-left corner, Godot centering it on the cell.
static func get_texture_origin(size: Vector2i, origin: Vector2i) -> Vector2i:
	@warning_ignore("integer_division")
	return (CELL_SIZE - size) / 2 + origin


## [param image] with a transparent column and / or row added on the right and bottom if its width or height
## is odd, or null when both are even.
static func get_padded_image(image: Image) -> Image:
	var size := Vector2i(image.get_width(), image.get_height())
	var padded: Vector2i = size + Vector2i(size.x % 2, size.y % 2)
	if padded == size:
		return null
	var result := Image.create_empty(padded.x, padded.y, false, Image.FORMAT_RGBA8)
	var source: Image = image.duplicate()
	source.convert(Image.FORMAT_RGBA8)
	result.blit_rect(source, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
	return result


## Which tile map layers a tile at ([param x], [param y]) belongs in: their offset from the grid
## (Vector2i(-1, -1) when it's on neither the grid nor half a cell off it).
static func get_grid_offset(x: int, y: int) -> Vector2i:
	var offset := Vector2i(posmod(x, CELL_SIZE.x), posmod(y, CELL_SIZE.y))
	if (offset.x != 0 and offset.x != HALF_CELL.x) or (offset.y != 0 and offset.y != HALF_CELL.y):
		return Vector2i(-1, -1)
	return offset


## Maps each (variant, number) of [param tile_set] to its source id.
static func get_sources(tile_set: TileSet) -> Dictionary:
	var sources: Dictionary = { }
	for index: int in tile_set.get_source_count():
		var id: int = tile_set.get_source_id(index)
		var source := tile_set.get_source(id) as TileSetAtlasSource
		if source == null or not source.has_tile(Vector2i.ZERO):
			continue
		var tile: TileData = source.get_tile_data(Vector2i.ZERO, 0)
		sources[[tile.get_custom_data(VARIANT_DATA), tile.get_custom_data(NUMBER_DATA)]] = id
	return sources


## [param texture], or (for an odd size) its padded copy: saved to [param folder] as [param file_name] and
## loaded back when a folder is given.
static func _get_texture(texture: Texture2D, folder: String, file_name: String) -> Texture2D:
	var padded: Image = get_padded_image(texture.get_image())
	if padded == null:
		return texture
	var result := ImageTexture.create_from_image(padded)
	if folder.is_empty():
		return result
	var path: String = "%s/%s.res" % [folder, file_name]
	DirAccess.make_dir_recursive_absolute(folder)
	if ResourceSaver.save(result, path) != OK:
		push_error("Couldn't save %s." % path)
		return result
	return load(path) as Texture2D
