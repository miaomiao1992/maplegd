@tool
## The Cash Shop's catalog (decomp/spec/login-and-channels.md "The Cash Shop window"; Etc/Commodity.img,
## Etc/CashShopCategory.img, Etc/CashPackage.img).
class_name CashShopData
extends Resource

## Entry tags by "Class" (live: 2 HOT, 0 NEW; 1 sale and 3 event are M).
const TAGS: Dictionary[int, String] = { 0: "new", 1: "sale", 2: "hot", 3: "event" }
## The converted catalog under the asset root.
const CATALOG_PATH: String = "%s/etc/cash_shop.tres"

static var _catalog: CashShopData

## The category bar's tabs in order: {"name", "subs": [{"name", "sns" (listed commodity SNs, in order), "scope"
## (category codes: SN / 100000 % 1000)}]}.
@export var categories: Array[Dictionary] = []
## Commodity SN → its fields ("ItemId", "Count", "Price", "originalPrice", "discount", "Period", "Priority",
## "Gender", "OnSale", "Class", "ReqLEV", "Limit", "termStart", "termEnd", …).
@export var commodities: Dictionary = { }
## Package item id (9100000-9109999) → the commodity SNs it holds.
@export var packages: Dictionary = { }


## The converted catalog (cached).
static func get_catalog() -> CashShopData:
	if _catalog == null:
		_catalog = load(CATALOG_PATH % Assets.root) as CashShopData
	return _catalog


## Commodity [param sn]'s category code (SN / 100000 % 1000).
static func get_category_code(sn: int) -> int:
	@warning_ignore("integer_division")
	return sn / 100000 % 1000


## The sold commodities of sub-tab [param sub] ({"sns", "scope"}) at [param now] (a YYYYMMDDHH number, UTC):
## its listed SNs, then the ones in its scopes (by SN), ordered by "Priority", highest first, keeping that order
## for equal ones (live 2026-10-24: the Main tab).
func get_sub_entries(sub: Dictionary, now: int = -1) -> Array[int]:
	if now < 0:
		now = get_now()
	var entries: Array[int] = []
	for sn: Variant in sub.get("sns", []):
		if is_on_sale(int(sn), now) and not entries.has(int(sn)):
			entries.append(int(sn))
	var scopes: Array = sub.get("scope", [])
	if not scopes.is_empty():
		var scoped: Array[int] = []
		for sn: Variant in commodities:
			if get_category_code(int(sn)) in scopes and is_on_sale(int(sn), now) and not entries.has(int(sn)):
				scoped.append(int(sn))
		scoped.sort()
		entries.append_array(scoped)
	# A stable sort by priority: the position breaks ties.
	var order: Dictionary[int, int] = { }
	for index: int in entries.size():
		order[entries[index]] = index
	entries.sort_custom(
		func(a: int, b: int) -> bool:
			var priority_a: int = get_priority(a)
			var priority_b: int = get_priority(b)
			return priority_a > priority_b if priority_a != priority_b else order[a] < order[b],
	)
	return entries


func get_priority(sn: int) -> int:
	return int((commodities.get(sn, { }) as Dictionary).get("Priority", 0))


## Whether commodity [param sn] is sold at [param now] (YYYYMMDDHH, UTC): "OnSale" ≠ 0 and within its "termStart" /
## "termEnd" (0: open; the hours are read as UTC, M).
func is_on_sale(sn: int, now: int = -1) -> bool:
	if not commodities.has(sn):
		return false
	var commodity: Dictionary = commodities[sn]
	if int(commodity.get("OnSale", 0)) == 0:
		return false
	if now < 0:
		now = get_now()
	var start: int = int(commodity.get("termStart", 0))
	var end: int = int(commodity.get("termEnd", 0))
	return (start == 0 or now >= start) and (end == 0 or now < end)


## The current time as a term number (YYYYMMDDHH, UTC).
static func get_now() -> int:
	var date: Dictionary = Time.get_datetime_dict_from_system(true)
	return int(date["year"]) * 1000000 + int(date["month"]) * 10000 + int(date["day"]) * 100 + int(date["hour"])


## Whether [param item_id] is a package (its contents in [member packages]).
func is_package(item_id: int) -> bool:
	return packages.has(item_id)
