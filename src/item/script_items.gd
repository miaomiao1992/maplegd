## Script items' shared rules (decomp/spec/items.md "Special consumables" 5): the Use items 2430000-2439999 and the
## Cash coupons 5680000-5689999 the clone runs ([ScriptItemTable]). Running them is the server's
## ([ServerScriptItems]).
class_name ScriptItems
extends RefCounted

const USE_FIRST: int = 2430000
const USE_LAST: int = 2439999
const CASH_FIRST: int = 5680000
const CASH_LAST: int = 5689999


## Whether [param item] is a script item the clone runs.
static func is_script_item(item: ItemData) -> bool:
	if item == null or not ScriptItemTable.ITEMS.has(item.id):
		return false
	return (item.id >= USE_FIRST and item.id <= USE_LAST) or (item.id >= CASH_FIRST and item.id <= CASH_LAST)
