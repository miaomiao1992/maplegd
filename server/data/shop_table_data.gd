## The NPC shops' goods: per shop NPC template, the items it sells in list order. Classic World's shop lists are
## server-side, so [member source] says where they come from.
class_name ShopTableData
extends Resource

## Where the lists come from, and how far to trust them.
@export_multiline var source: String = ""
## NPC template id → its goods, in list order.
@export var shops: Dictionary[int, Array] = { }


## The goods of shop NPC [param npc_id] ([ShopItemData]s), empty when it has no shop.
func get_goods(npc_id: int) -> Array:
	return shops.get(npc_id, [])


## Whether NPC [param npc_id] runs a shop.
func has_shop(npc_id: int) -> bool:
	return shops.has(npc_id)
