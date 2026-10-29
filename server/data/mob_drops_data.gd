## What one mob template drops when killed: mesos and items, each with its own chance (rolled independently).
class_name MobDropsData
extends Resource

@export var mob_id: int = 0
## The chance (0..1) to drop mesos, and the amount's range.
@export_range(0.0, 1.0, 0.0000001) var meso_chance: float = 0.0
@export var meso_min: int = 0
@export var meso_max: int = 0
## Where the meso values come from: "osmlib" (chance and a single amount), "osmlib+community" (OSMLib's chance,
## the range CW players reported), "community" (the reported range, always dropping), or "observed".
@export var meso_source: String = ""
@export var items: Array[DropEntryData] = []
## Reactors: at least this many drops, the missing ones mesos (Cosmic's reactor scripts; 0 for mobs).
@export var min_items: int = 0
