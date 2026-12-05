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
## The Aurora Mystery Fashion Crate, and its prizes' data flag: they show the Aurora badge ("AuroraStamp"; live: the
## other crates' prizes don't).
const AURORA_CRATE: int = 5222100
const AURORA_KEY: String = "aurora"
## The Mystery Fashion Crates' contents and rates (CW's are server data; tools/crate_lists.py).
const DATA_PATH: String = "res://server/data/crates.json"

## Every crate's configurations as the file has them, oldest first: crate id -> [{"from", "items"}] (cached).
static var _configurations: Dictionary = { }
## The configurations in force on [member _date], crate id -> items (cached; cleared when the date changes).
static var _crates: Dictionary = { }
static var _date: String = ""


## Opens the crates as they were on [param on_date] ("YYYY-MM-DD"), or, with "", as each is stocked now. Nexon
## swaps the plain crate's 50 pieces every two weeks and leaves the others alone, so only that one has more than
## one configuration. The dedicated server sets this from its "[crates] date" rule ([ServerRules]); the client
## never needs it, since every crate is listed whatever the date.
static func set_date(on_date: String) -> void:
	if on_date == _date:
		return
	_date = on_date
	_crates.clear()


## The date [method set_date] is holding the crates to.
static func get_date() -> String:
	return _date


## The configuration of [param configurations] (oldest first) in force on [param on_date]: the newest that went on
## sale by then, or, for a date before any of them, the oldest. An undated configuration is always on sale.
static func pick_configuration(configurations: Array, on_date: String) -> Dictionary:
	if configurations.is_empty():
		return { }
	var chosen: Dictionary = { }
	for entry: Variant in configurations:
		var from: String = str((entry as Dictionary).get("from", ""))
		if on_date.is_empty() or from.is_empty() or from <= on_date:
			chosen = entry
	return chosen if not chosen.is_empty() else configurations[0]


## Whether [param item_id] is a crate with known contents.
static func is_crate(item_id: int) -> bool:
	return get_crates().has(item_id)


## The crates' contents on [method get_date]: crate item id → [{"item_id", "rate" (percent), "gender" (0 male,
## 1 female, 2 both)}] in the published order (cached).
static func get_crates() -> Dictionary:
	if _crates.is_empty():
		for key: Variant in get_configurations():
			var chosen: Dictionary = pick_configuration(get_configurations()[key], _date)
			if not chosen.is_empty():
				_crates[int(key)] = chosen.get("items", [])
	return _crates


## Every crate's configurations, oldest first: crate item id → [{"from" (a date, "" for always), "items"}].
static func get_configurations() -> Dictionary:
	if _configurations.is_empty():
		var file := FileAccess.open(DATA_PATH, FileAccess.READ)
		if file == null:
			push_warning("Missing crate lists: " + DATA_PATH)
			return _configurations
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			for key: Variant in parsed:
				_configurations[int(key)] = parsed[key]
	return _configurations
