## A skill or item carried toward a key (decomp/spec/ui-windows.md "Binding by drag"): the skill window and the
## inventory start it, the key binding window and the quick slot take it, and the HUD draws a skill's icon at 50 %
## alpha at the cursor (the inventory draws its held item itself). [member on_end] lets the window that started it
## know it ended (taken by a key, [member taken], or dropped). A binding picked up off the quick slot
## ([member from_key]) shows its icon at the cursor too, and unbinds when dropped off any key.
class_name KeyDrag
extends RefCounted

## Use items a key can't hold (item id / 10000): scrolls, arrows, stars, skill books.
const UNBINDABLE_USE: Array[int] = [204, 206, 207, 228, 229]
## Crafting kits.
const UNBINDABLE_ITEMS: Array[int] = [2002005, 2002006, 2002007, 2002008, 2002009, 2002010]
const SETUP_CHAIRS: int = 301
const CASH_USE: int = 513
const CASH_EMOTION: int = 516
const CASH_EFFECT: int = 501
const CASH_COUPON: int = 568
## Skills whose id's thousands digit is one of these can't be bound (in CW every passive's is 0).
const UNBINDABLE_SKILL_DIGITS: Array[int] = [0, 9]

## The carried [type, id], empty when nothing is carried.
static var binding: Array = []
static var on_end: Callable = Callable()
## The carry came off a key (the quick slot).
static var from_key: bool = false
## While [member on_end] runs: whether a key took the carry.
static var taken: bool = false


## Starts carrying [param carried]; [param ended] runs when it ends; [param off_key] for a binding picked up off a
## key.
static func start(carried: Array, ended: Callable = Callable(), off_key: bool = false) -> void:
	end()
	binding = carried.duplicate()
	on_end = ended
	from_key = off_key


## A key takes the carry: ends it as taken and returns it.
static func take() -> Array:
	var carried: Array = binding.duplicate()
	taken = true
	end()
	taken = false
	return carried


## Ends the carry without telling its source (the source ended it itself).
static func clear() -> void:
	binding = []
	on_end = Callable()
	from_key = false


## Ends the carry (taken by a key, or dropped).
static func end() -> void:
	var ended: Callable = on_end
	binding = []
	on_end = Callable()
	from_key = false
	if ended.is_valid():
		ended.call()


static func is_carrying() -> bool:
	return not binding.is_empty()


## The binding item [param item_id] would make ([type, id]), empty when a key can't hold it.
static func item_binding(item_id: int) -> Array:
	@warning_ignore("integer_division")
	var family: int = item_id / 10000
	@warning_ignore("integer_division")
	var tab: int = item_id / 1000000
	if tab == ItemData.Tab.USE and family not in UNBINDABLE_USE and item_id not in UNBINDABLE_ITEMS:
		return [KeyMapData.Type.ITEM, item_id]
	if family == SETUP_CHAIRS or family == CASH_USE:
		return [KeyMapData.Type.ITEM, item_id]
	if family == CASH_EMOTION:
		return [3, item_id]
	if family == CASH_EFFECT:
		return [7, item_id]
	if family == CASH_COUPON:
		return [9, item_id]
	return []


## Whether skill [param skill_id] can go on a key once learned.
static func is_bindable_skill(skill_id: int) -> bool:
	@warning_ignore("integer_division")
	return skill_id / 1000 % 10 not in UNBINDABLE_SKILL_DIGITS
