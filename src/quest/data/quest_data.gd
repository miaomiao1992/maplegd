## One quest as Classic World stores it (Quest/QuestData/<id>.img; decomp/spec/quests.md "Data"): its QuestInfo, the
## start (Check/0) and complete (Check/1) conditions, what starting (Act/0) and completing (Act/1) give, and its Say
## lines, each as the image's own keys.
class_name QuestData
extends Resource

## A reward row's "gender" for either gender.
const ANY_GENDER: int = 2

@export var id: int
@export var quest_name: String = ""
## QuestInfo: "area", "parent", "selfStart", "autoStart", "timeLimit", "demandSummary", the "0" / "1" / "2"
## summaries …
@export var info: Dictionary = { }
## Check/0 and Check/1: "npc", "lvmin", "lvmax", "job" (index → job), "quest" (index → {"id", "state"}),
## "item" / "mob" (index → {"id", "count"}), "start" / "end", "interval", "dayByDay" …
@export var start_check: Dictionary = { }
@export var complete_check: Dictionary = { }
## Act/0 and Act/1: "exp", "money", "item" (index → {"id", "count", "prop", "job", "gender"}), "nextQuest", "pop",
## "skill" …
@export var start_act: Dictionary = { }
@export var complete_act: Dictionary = { }
## Say/0 (starting) and Say/1 (completing): numbered lines, then "yes", "no" and "stop" (key → lines).
@export var say: Dictionary = { }


## The NPC that starts it (0 for none).
func get_start_npc() -> int:
	return int(start_check.get("npc", 0))


## The NPC that completes it (0 for none).
func get_complete_npc() -> int:
	return int(complete_check.get("npc", 0))


## Whether a reward row [param entry] is for a character of [param job] and [param gender] ("gender" 2 = any; "job" a
## mask: bit 0 beginner, 1 warrior, 2 magician, 3 bowman, 4 thief, v83's meaning, assumed for CW).
static func fits_entry(entry: Dictionary, job: int, gender: int) -> bool:
	if entry.has("gender") and int(entry["gender"]) != ANY_GENDER and int(entry["gender"]) != gender:
		return false
	if entry.has("job"):
		@warning_ignore("integer_division")
		var branch: int = job / 100 % 10
		var mask: int = int(entry["job"])
		if mask > 0 and mask & (1 << branch) == 0:
			return false
	return true


## [param check]'s entries of [param key] (e.g. "item", "mob", "quest") as an Array of Dictionaries in index order.
static func get_entries(check: Dictionary, key: String) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var node: Variant = check.get(key, { })
	if node is not Dictionary:
		return entries
	var keys: Array = (node as Dictionary).keys().filter(
		func(k: Variant) -> bool:
			return str(k).is_valid_int(),
	)
	keys.sort_custom(
		func(a: Variant, b: Variant) -> bool:
			return int(str(a)) < int(str(b)),
	)
	for key_name: Variant in keys:
		var entry: Variant = node[key_name]
		if entry is Dictionary:
			entries.append(entry)
	return entries


## The numbered lines of a Say node (e.g. say["0"], or a "yes" / "stop/mob" node) in order.
static func get_lines(node: Variant) -> PackedStringArray:
	var lines := PackedStringArray()
	if node is not Dictionary:
		return lines
	var index: int = 0
	while (node as Dictionary).has(str(index)):
		lines.append(str(node[str(index)]))
		index += 1
	return lines
