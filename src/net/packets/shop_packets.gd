## NPC shops' messages (npcs.md "Shops"): the request types, the result codes and their builders.
## The ops stay in [Packet], the op registry.
class_name ShopPackets
extends RefCounted

## [constant Packet.SHOP_REQUEST] types.
const BUY: int = 0
const SELL: int = 1
const RECHARGE: int = 2
const CLOSE: int = 3
## Buys back a stack sold to this shop (its index in the shop's buy-back list).
const BUY_BACK: int = 4
## [constant Packet.SHOP_RESULT] codes the clone's server sends (CW numbering).
const OK: int = 0
const NO_STOCK: int = 1
const NO_MESOS: int = 2
const INVENTORY_FULL: int = 9
const TOO_MANY_MESOS: int = 13
const UNDER_LEVEL: int = 21
const OVER_LEVEL: int = 22
const UNKNOWN_ERROR: int = 28


## Shop [param npc_id] opens (or its lists change) with [param goods]: per row {"item_id", "price", "quantity" (the
## bundle), "unit_price" (stars and bullets), "max_per_slot", "level_limit"}; and [param buy_back], the stacks sold
## to it this session: per row {"item_id", "count", "price"} (what selling paid, and what buying back costs).
static func shop_open(npc_id: int, goods: Array, buy_back: Array = [], town_background: int = 0) -> Dictionary:
	return {
		"op": Packet.SHOP_OPEN,
		"npc_id": npc_id,
		"goods": goods,
		"buy_back": buy_back,
		"town_background": town_background,
	}


## Buys back row [param index] of the buy-back list.
static func shop_buy_back(index: int) -> Dictionary:
	return { "op": Packet.SHOP_REQUEST, "type": BUY_BACK, "index": index }


## Buys [param quantity] of row [param index] ([param item_id]).
static func shop_buy(index: int, item_id: int, quantity: int) -> Dictionary:
	return { "op": Packet.SHOP_REQUEST, "type": BUY, "index": index, "item_id": item_id, "quantity": quantity }


## Sells [param quantity] from [param tab] slot [param slot] ([param item_id]).
static func shop_sell(tab: int, slot: int, item_id: int, quantity: int) -> Dictionary:
	return {
		"op": Packet.SHOP_REQUEST,
		"type": SELL,
		"tab": tab,
		"slot": slot,
		"item_id": item_id,
		"quantity": quantity,
	}


## Recharges the stars or bullets in Use slot [param slot].
static func shop_recharge(slot: int) -> Dictionary:
	return { "op": Packet.SHOP_REQUEST, "type": RECHARGE, "slot": slot }


static func shop_close() -> Dictionary:
	return { "op": Packet.SHOP_REQUEST, "type": CLOSE }


## A shop result [param code] ([param level] for the level-limit codes).
static func shop_result(code: int, level: int = 0) -> Dictionary:
	return { "op": Packet.SHOP_RESULT, "code": code, "level": level }
