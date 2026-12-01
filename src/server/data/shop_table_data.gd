## The NPC shops' goods: per shop NPC template, the items it sells in list order. Classic World's shop lists are
## server-side, so [member source] says where they come from.
class_name ShopTableData
extends Resource

## The clone's Classic World lists, built by the data tools.
const PATH: String = "res://server/data/shop_table_cw.tres"

static var _table: ShopTableData

## Where the lists come from, and how far to trust them.
@export_multiline var source: String = ""
## NPC template id → its goods, in list order.
@export var shops: Dictionary[int, Array] = { }


## The shop lists (cached).
static func get_table() -> ShopTableData:
	if _table == null:
		_table = load(PATH) as ShopTableData
	return _table


## Whether NPC [param npc_id] runs a shop in the cached lists ([method get_table]).
static func is_shop(npc_id: int) -> bool:
	return get_table() != null and get_table().has_shop(npc_id)


## The goods of shop NPC [param npc_id] ([ShopItemData]s), empty when it has no shop.
func get_goods(npc_id: int) -> Array:
	return shops.get(npc_id, [])


## Whether NPC [param npc_id] runs a shop.
func has_shop(npc_id: int) -> bool:
	return shops.has(npc_id)
