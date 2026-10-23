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

## Stack size when the item doesn't say (Classic World's default, as v83's).
const DEFAULT_SLOT_MAX: int = 100

@export var id: int = 0
## The item's name (String/<category>.img).
@export var item_name: String = ""
## Its String description ("desc"; "\n" breaks the line, "#c…#" highlights).
@export var description: String = ""
## The "info" properties (e.g. "slotMax", "price"), keyed by WZ name.
@export var info: Dictionary = {}
## A consumable's "spec" properties (its effect: "hp", "mp", "hpR", "mpR", "time", …).
@export var spec: Dictionary = {}
## The inventory icon, and the icon drawn on the ground ("iconRaw"; animated for mesos).
@export var icon: SpriteAnimationData
@export var icon_raw: SpriteAnimationData
## A chair's layers ("effect", "effect2") and their {"z" (−1 behind, else in front), "pos" (0 feet, 1 head)}.
@export var effects: Array[SpriteAnimationData] = []
## Chairs are Set-up items 301xxxx.
@export var effect_settings: Array[Dictionary] = []
## A summoning sack's monsters ("mob"): [mob id, prob (percent)] each (items.md "Special consumables" 2).
@export var summons: Array[Vector2i] = []


## The inventory tab item [param item_id] goes in; [param cash] is its "cash" flag (cash equipment goes in
## [constant Tab.DECO]).
static func get_tab(item_id: int, cash: bool = false) -> Tab:
	@warning_ignore("integer_division", "int_as_enum_without_cast")
	var tab: Tab = clampi(item_id / 1000000, Tab.EQUIP, Tab.CASH) as Tab
	return Tab.DECO if cash and tab == Tab.EQUIP else tab


## How many fit in one slot.
func get_slot_max() -> int:
	return int(info.get("slotMax", DEFAULT_SLOT_MAX)) if ItemData.get_tab(id) != Tab.EQUIP else 1


## Whether [param item_id] is a rechargeable (throwing stars 207xxxx, bullets 233xxxx): recharged at shops, sold
## by unit price (decomp/spec/npcs.md "Shops" 3, "Formulas").
static func is_rechargeable(item_id: int) -> bool:
	@warning_ignore("integer_division")
	return item_id / 10000 in [207, 233]


## The item's sell price per unit (WZ "price"; 0 when it has none).
func get_price() -> int:
	return int(info.get("price", 0))


## The item's price per unit of a rechargeable stack (WZ "unitPrice").
func get_unit_price() -> float:
	return float(info.get("unitPrice", 0.0))


## What selling [param quantity] fetches (npcs.md "Formulas": price + ceil(quantity × unitPrice); normal items
## have no unit price, so it is the per-unit price times the quantity).
func get_sell_price(quantity: int) -> int:
	if ItemData.is_rechargeable(id):
		return get_price() + ceili(quantity * get_unit_price())
	return get_price() * quantity


## Whether [param item_id] is a chair (Set-up 301xxxx).
static func is_chair(item_id: int) -> bool:
	@warning_ignore("integer_division")
	return item_id / 10000 == 301
