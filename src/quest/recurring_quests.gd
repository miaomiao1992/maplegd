## The recurring quest pools (characters.md "Citizenship" 8; Quest/RecurringQuestGroup.img, built into
## res://server/data/recurring_quest_groups.json): the citizenship dailies and weeklies and the crafting weekly. The
## server picks what each group offers and writes it into the group's quest-ex record (qrID) under its key (qrKey),
## ids joined with "|"; a pool quest may start only while it is offered.
class_name RecurringQuests
extends RefCounted

const DATA_PATH: String = "res://server/data/recurring_quest_groups.json"
const SEPARATOR: String = "|"

static var _groups: Array = []
## quest id → its group.
static var _group_of: Dictionary[int, Dictionary] = { }


static func get_groups() -> Array:
	_load()
	return _groups


## [param quest_id]'s pool, {} when it is in none.
static func get_group(quest_id: int) -> Dictionary:
	_load()
	return _group_of.get(quest_id, { })


## The quests [param group] offers now, from quest-ex [param ex].
static func get_offered(group: Dictionary, ex: Dictionary) -> PackedInt32Array:
	var values: Dictionary = QuestRecords.parse_ex(str(ex.get(int(group["qr_id"]), "")))
	var offered := PackedInt32Array()
	for id: String in str(values.get(str(group["qr_key"]), "")).split(SEPARATOR, false):
		offered.append(int(id))
	return offered


## Whether [param quest_id] may start: always outside the pools, inside only while offered.
static func is_offered(quest_id: int, ex: Dictionary) -> bool:
	var group: Dictionary = get_group(quest_id)
	return group.is_empty() or quest_id in get_offered(group, ex)


static func _load() -> void:
	if not _groups.is_empty():
		return
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is not Dictionary:
		return
	_groups = (parsed as Dictionary).get("groups", [])
	for group: Variant in _groups:
		var pool: Dictionary = group
		# JSON numbers load as floats: the id lists become ints (Array.has doesn't match 1 with 1.0).
		for key: String in ["list", "do_not_repeat"]:
			pool[key] = (pool[key] as Array).map(
				func(id: Variant) -> int:
					return int(id),
			)
		for quest_id: int in pool["list"]:
			_group_of[quest_id] = pool
