@tool
## A portal converted from a map's "portal/<id>" node.
class_name PortalData
extends Resource

## Index of the portal within its map.
@export var id: int
## Portal name (WZ "pn"); "sp" marks spawn points.
@export var portal_name: String
## Portal type (WZ "pt").
@export var type: int
@export var x: int
@export var y: int
## Destination map id (WZ "tm"); 999999999 when the portal leads nowhere.
@export var target_map: int
## Name of the destination portal (WZ "tn").
@export var target_portal_name: String
## Server script name, if any (WZ "script").
@export var script_name: String
## Every other portal property, keyed by its WZ name.
@export var properties: Dictionary = { }
