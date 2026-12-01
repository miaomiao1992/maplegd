@tool
## A ladder or rope converted from a map's "ladderRope/<id>" node.
class_name LadderRopeData
extends Resource

## Unique id of the ladder or rope within its map.
@export var id: int
## True for a ladder, false for a rope (WZ "l").
@export var is_ladder: bool
## True when a foothold sits at the top, so climbing past the top steps off onto it (WZ "uf").
@export var has_upper_foothold: bool
@export var x: int
## Top end (smaller y).
@export var y1: int
## Bottom end (larger y).
@export var y2: int
## Rendering layer (page, 0-7) objects are drawn in while climbing it.
@export var layer: int
