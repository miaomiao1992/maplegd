## CWvsContext::OnMessage's messages: the types (pickups, EXP, SP, fame and mesos gained), the pickup
## results and the builders.
## The ops stay in [Packet], the op registry.
class_name MessagePackets
extends RefCounted

## [constant Packet.MESSAGE] types.
const DROP_PICKUP: int = 0
const INC_EXP: int = 3
## SP gained ("job" and "sp"; decomp/spec/exp.md 16).
const INC_SP: int = 4
## Fame and mesos gained or lost (quest rewards and costs; the chat log, gray).
const INC_FAME: int = 5
const INC_MESO: int = 6
## Pickup result types ([constant DROP_PICKUP]; drops.md 25): mesos, an item, "can't get any more items",
## "can't pick up", and mesos refused at the meso cap (SP 4791).
const PICKUP_MESOS: int = 1
const PICKUP_ITEM: int = 0
const PICKUP_INVENTORY_FULL: int = -1
const PICKUP_UNAVAILABLE: int = -2
const PICKUP_MESO_CAP: int = 5


## [param in_chat]: the base line goes to the chat log instead of the side messages (quest rewards; exp.md 4).
## [param party]: the party bonus ("Bonus EXP for PARTY", exp.md 4), 0 for none.
static func inc_exp(amount: int, white: bool, in_chat: bool = false, party: int = 0) -> Dictionary:
	return { "op": Packet.MESSAGE, "type": INC_EXP, "exp": amount, "white": white, "in_chat": in_chat, "party": party }


static func inc_meso(amount: int) -> Dictionary:
	return { "op": Packet.MESSAGE, "type": INC_MESO, "amount": amount }


static func inc_fame(amount: int) -> Dictionary:
	return { "op": Packet.MESSAGE, "type": INC_FAME, "amount": amount }


static func inc_sp(job: int, sp: int) -> Dictionary:
	return { "op": Packet.MESSAGE, "type": INC_SP, "job": job, "sp": sp }


static func pickup_result(result: int, item_id: int = 0, count: int = 0) -> Dictionary:
	return { "op": Packet.MESSAGE, "type": DROP_PICKUP, "result": result, "item_id": item_id, "count": count }
