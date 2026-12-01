@tool
## An object placement converted from a map's "<layer>/obj/<id>" node.
class_name MapObjectData
extends Resource

## Object set name (WZ "oS"), i.e. the Map/Obj image the animation lives in.
@export var object_set_name: String
## Path of the animation inside the set (WZ "l0/l1/l2").
@export var animation_path: String
@export var x: int
@export var y: int
## Draw order within the layer (WZ "z").
@export var z: int
## Secondary draw order (WZ "zM").
@export var z_m: int
## True when mirrored horizontally (WZ "f").
@export var flipped: bool
## Every other object property (e.g. "r", "reactor", "name"), keyed by its WZ name.
@export var properties: Dictionary = { }
