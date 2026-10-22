@tool
## A background or foreground layer converted from a map's "back/<id>" node.
class_name BackgroundData
extends Resource

## How a background repeats and scrolls (WZ "type").
enum Type {
	SINGLE = 0,
	TILED_HORIZONTAL = 1,
	TILED_VERTICAL = 2,
	TILED_BOTH = 3,
	SCROLLING_HORIZONTAL = 4,
	SCROLLING_VERTICAL = 5,
	SCROLLING_HORIZONTAL_TILED_VERTICAL = 6,
	SCROLLING_VERTICAL_TILED_HORIZONTAL = 7,
}

## Index of the background within its map; higher indices draw on top.
@export var id: int
## Background set name (WZ "bS"), i.e. the Map/Back image to take the sprite from.
@export var background_set_name: String
## Sprite number within the set (WZ "no").
@export var number: int
## True when the sprite comes from the set's animated ("ani") group instead of the static ("back") group.
@export var animated: bool
@export var x: int
@export var y: int
## Horizontal parallax factor (WZ "rx").
@export var rx: int
## Vertical parallax factor (WZ "ry").
@export var ry: int
## Horizontal tiling distance; 0 means the sprite width (WZ "cx").
@export var cx: int
## Vertical tiling distance; 0 means the sprite height (WZ "cy").
@export var cy: int
@export var type: Type
## Opacity, 0-255 (WZ "a").
@export var alpha: int = 255
## True when drawn in front of the map instead of behind it (WZ "front").
@export var front: bool
## True when mirrored horizontally (WZ "f").
@export var flipped: bool
## Flow mode (WZ "flowX" / "flowY" present, even as 0): the back keeps its type's parallax and also scrolls
## (decomp/spec/map-rendering.md 9) at [member flow_x] (or [member flow_y] when that is 0), on each axis whose
## value isn't 0.
@export var flow: bool
@export var flow_x: int
@export var flow_y: int
