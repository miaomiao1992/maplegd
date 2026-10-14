## General map settings converted from a map's "info" node.
class_name MapInfoData
extends Resource

## Background music path inside Sound (WZ "bgm"), e.g. "Bgm01/CavaBien".
@export var bgm: String
## Map to return to on death or scroll (WZ "returnMap").
@export var return_map: int
## Map to be sent to on login/reconnect (WZ "forcedReturn").
@export var forced_return: int
@export var town: bool
## True when the whole map is underwater (WZ "swim").
@export var swim: bool
## True when the whole map allows flying (WZ "fly").
@export var fly: bool
## Field movement-speed multiplier, 0 when unset (WZ "fs").
@export var field_speed: float
@export var mob_rate: float = 1.0
## True when the view-range fields below are present (any WZ "VR*" key exists).
@export var has_view_range: bool
@export var view_range_left: int
@export var view_range_top: int
@export var view_range_right: int
@export var view_range_bottom: int
## Bit flags restricting skills/actions in the map (WZ "fieldLimit").
@export var field_limit: int
## Every other info property, keyed by its WZ name.
@export var properties: Dictionary = {}
