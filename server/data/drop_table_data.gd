## The server's drop tables: what each mob template drops. Classic World's are server-side and unpublished, so
## [member source] says where the values come from.
class_name DropTableData
extends Resource

## Where the tables come from, and how far to trust them.
@export_multiline var source: String = ""
@export var mobs: Dictionary[int, MobDropsData] = { }
## What each reactor template drops when it breaks (its id in [member MobDropsData.mob_id]).
@export var reactors: Dictionary[int, MobDropsData] = { }


## The drops of mob template [param mob_id], or null when it drops nothing.
func get_drops(mob_id: int) -> MobDropsData:
	return mobs.get(mob_id)


## The drops of reactor template [param reactor_id], or null when it drops nothing.
func get_reactor_drops(reactor_id: int) -> MobDropsData:
	return reactors.get(reactor_id)
