@tool
## A tile placement converted from a map's "<layer>/tile/<id>" node.
class_name MapTileData
extends Resource

@export var x: int
@export var y: int
## Tile variant name within the layer's tile set (WZ "u"), e.g. "bsc" or "enH0".
@export var variant: String
## Sprite number within the variant (WZ "no").
@export var number: int
## Secondary draw order (WZ "zM").
@export var z_m: int
