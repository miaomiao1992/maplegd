## Storage's messages (npcs.md "Storage"): the request types, the result codes and their builders.
## The ops stay in [Packet], the op registry.
class_name StoragePackets
extends RefCounted

## [constant Packet.STORAGE_REQUEST] types.
const GET: int = 0
const PUT: int = 1
const SORT: int = 2
const MESOS: int = 3
const CLOSE: int = 4
## [constant Packet.STORAGE_RESULT] codes (CW numbering, npcs.md "Storage" 10).
const GOT: int = 9
const INVENTORY_FULL: int = 10
const NO_MESOS: int = 11
const ONE_OF_A_KIND: int = 12
const PUT_DONE: int = 13
const SORTED: int = 15
const NO_FEE: int = 16
const FULL: int = 17
const MESOS_DONE: int = 19
const MESO_LIMIT: int = 21
const CANT_STORE_MESOS: int = 22
const OPENED: int = 24
const UNKNOWN_ERROR: int = 14


## A storage result [param code]; with [param contents] (from [method ServerStorage.get_contents]: "npc_id",
## "slots", "mesos", "items" per tab) for the codes that carry them.
static func storage_result(code: int, contents: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": Packet.STORAGE_RESULT, "code": code }
	message.merge(contents)
	return message


## Takes the item at [param index] of the stored [param tab] items ([param quantity] of a stack).
static func storage_get(tab: int, index: int, quantity: int) -> Dictionary:
	return { "op": Packet.STORAGE_REQUEST, "type": GET, "tab": tab, "index": index, "quantity": quantity }


## Stores [param quantity] from [param tab] slot [param slot] ([param item_id]).
static func storage_put(tab: int, slot: int, item_id: int, quantity: int) -> Dictionary:
	return {
		"op": Packet.STORAGE_REQUEST,
		"type": PUT,
		"tab": tab,
		"slot": slot,
		"item_id": item_id,
		"quantity": quantity,
	}


static func storage_sort() -> Dictionary:
	return { "op": Packet.STORAGE_REQUEST, "type": SORT }


## Moves mesos: [param amount] > 0 withdraws, < 0 deposits.
static func storage_mesos(amount: int) -> Dictionary:
	return { "op": Packet.STORAGE_REQUEST, "type": MESOS, "amount": amount }


static func storage_close() -> Dictionary:
	return { "op": Packet.STORAGE_REQUEST, "type": CLOSE }
