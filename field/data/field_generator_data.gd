## Instanced maps (Map/Map/FieldGenerator.img; decomp/spec/field.md "Ships and instanced maps" 1): each entry makes
## the ids base + term · i (i < count) copies of its template map, the KPQ stages and the 2nd-job tests live. The
## client reads every instance as its template (art, field type, minimap, names, quest map checks); messages keep
## the instance id.
class_name FieldGeneratorData
extends Resource

## {"template", "base", "term", "count"} per entry.
@export var entries: Array[Dictionary] = []


## The template map instance [param map_id] copies, or [param map_id] itself when it isn't an instance.
func get_template(map_id: int) -> int:
	var entry: Dictionary = get_entry(map_id)
	return int(entry["template"]) if not entry.is_empty() else map_id


## The entry whose instance range holds [param map_id], or an empty one.
func get_entry(map_id: int) -> Dictionary:
	for entry: Dictionary in entries:
		var base: int = int(entry["base"])
		var term: int = maxi(int(entry["term"]), 1)
		if map_id >= base and map_id < base + term * int(entry["count"]) and (map_id - base) % term == 0:
			return entry
	return { }
