@tool
## A tile placed in a map layer, drawn from its [MapLayer]'s tile set with the sprite origin on the node's
## position.
class_name MapTile
extends Node2D

## Tile variant within the layer's tile set (WZ "u"), e.g. "bsc" or "enH0".
@export var variant: String:
	set(value):
		variant = value
		_update_sprite()
## Sprite number within the variant (WZ "no").
@export var number: int:
	set(value):
		number = value
		_update_sprite()
## Secondary draw order (WZ "zM").
@export var z_m: int

var _sprite: SpriteData


func _ready() -> void:
	_update_sprite()


func _draw() -> void:
	if _sprite != null and _sprite.texture != null:
		draw_texture(_sprite.texture, -Vector2(_sprite.origin))


## The draw order of the tile's sprite (its WZ "z"), 0 when it has none.
func get_sprite_z() -> int:
	return _sprite.z if _sprite != null else 0


## The tile as [MapTileData].
func to_data() -> MapTileData:
	var data := MapTileData.new()
	data.x = roundi(position.x)
	data.y = roundi(position.y)
	data.variant = variant
	data.number = number
	data.z_m = z_m
	return data


func _update_sprite() -> void:
	if not is_inside_tree():
		return
	var layer := get_parent().get_parent() as MapLayer if get_parent() != null else null
	var tile_set: MapTileSetData = layer.get_tile_set() if layer != null else null
	_sprite = tile_set.get_sprite(variant, number) if tile_set != null else null
	queue_redraw()
