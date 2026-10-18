@tool
## An item that isn't an avatar part (Item/Consume, Etc, Install, Special): its name, info and icons.
class_name ItemData
extends Resource

## Inventory tabs, by item id / 1,000,000; Classic World adds Decoration (tab 6), which holds the cash (NX)
## equipment.
enum Tab {
	EQUIP = 1,
	USE = 2,
	SETUP = 3,
	ETC = 4,
	CASH = 5,
	DECO = 6,
}

## Stack size when the item doesn't say (v83's default; Classic World's isn't traced).
const DEFAULT_SLOT_MAX: int = 100

@export var id: int = 0
## The item's name (String/<category>.img).
@export var item_name: String = ""
## The "info" properties (e.g. "slotMax", "price"), keyed by WZ name.
@export var info: Dictionary = {}
## The inventory icon, and the icon drawn on the ground ("iconRaw"; animated for mesos).
@export var icon: SpriteAnimationData
@export var icon_raw: SpriteAnimationData


## The inventory tab item [param item_id] goes in; [param cash] is its "cash" flag (cash equipment goes in
## [constant Tab.DECO]).
static func get_tab(item_id: int, cash: bool = false) -> Tab:
	@warning_ignore("integer_division", "int_as_enum_without_cast")
	var tab: Tab = clampi(item_id / 1000000, Tab.EQUIP, Tab.CASH) as Tab
	return Tab.DECO if cash and tab == Tab.EQUIP else tab


## How many fit in one slot.
func get_slot_max() -> int:
	return int(info.get("slotMax", DEFAULT_SLOT_MAX)) if ItemData.get_tab(id) != Tab.EQUIP else 1
