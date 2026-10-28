## Mystery Fashion Crates' shared rules and data (decomp/spec/items.md "Beauty, crates and stamps" 6): the crates'
## contents and rates, which items are crates, the failure reasons of an opening and the data flag a won item keeps
## while it can still be traded for Aurora Stamps. The opening itself is the server's ([ServerCrates]).
class_name Crates
extends RefCounted

## Failure reasons.
const NOT_A_CRATE: int = 1
const NO_ROOM: int = 2
## The won item's data flag: it can still be traded for Aurora Stamps (CW: the server's attribute bits 0x10 and
## 0x200, cleared when worn).
const EXCHANGEABLE_KEY: String = "exchangeable"
## The Aurora Mystery Fashion Crate, and its prizes' data flag: they show the Aurora badge ("AuroraStamp"; the user,
## 2026-10-28: the other crates' prizes don't).
const AURORA_CRATE: int = 5222100
const AURORA_KEY: String = "aurora"
## The Mystery Fashion Crates' contents and rates (CW's are server data; tools/crate_lists.py).
const DATA_PATH: String = "res://server/data/crates.json"

static var _crates: Dictionary = { }


## Whether [param item_id] is a crate with known contents.
static func is_crate(item_id: int) -> bool:
	return get_crates().has(item_id)


## The crates' contents: crate item id → [{"item_id", "rate" (percent), "gender" (0 male, 1 female, 2 both)}] in
## the published order (cached).
static func get_crates() -> Dictionary:
	if _crates.is_empty():
		var file := FileAccess.open(DATA_PATH, FileAccess.READ)
		if file == null:
			push_warning("Missing crate lists: " + DATA_PATH)
			return _crates
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			for key: Variant in parsed:
				_crates[int(key)] = parsed[key]
	return _crates
