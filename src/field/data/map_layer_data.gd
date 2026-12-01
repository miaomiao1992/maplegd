@tool
## One of a map's eight rendering layers ("0"-"7"): its tiles and objects.
class_name MapLayerData
extends Resource

## Tile set name for every tile of this layer (WZ "info/tS"), i.e. the Map/Tile image to use.
@export var tile_set_name: String
@export var tiles: Array[MapTileData] = []
@export var objects: Array[MapObjectData] = []
