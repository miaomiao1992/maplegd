## What one mob template drops when killed: mesos and items, each with its own chance (rolled independently).
class_name MobDropsData
extends Resource

@export var mob_id: int = 0
## The chance (0..1) to drop mesos, and the amount's range.
@export var meso_chance: float = 0.0
@export var meso_min: int = 0
@export var meso_max: int = 0
## Item drops: item id → chance (0..1). Each drops one of the item.
@export var items: Dictionary[int, float] = {}
