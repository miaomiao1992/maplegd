## A map's minimap (Map/Map/MapN/<id>.img/miniMap; decomp/spec/ui-drawing.md "Minimap"): the picture and the world
## area it covers. A world point maps to ((world + center) >> mag) on the canvas.
class_name MinimapData
extends Resource

@export var canvas: SpriteData
## The covered area in world pixels, and the world point at the canvas' (0, 0) negated.
@export var width: int
@export var height: int
@export var center_x: int
@export var center_y: int
## The scale as a shift: 4 on every live map (1 / 16).
@export var mag: int
