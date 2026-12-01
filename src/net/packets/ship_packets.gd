## The ship's messages (field.md "Ships and instanced maps" 3): the states and the builders.
## The ops stay in [Packet], the op registry.
class_name ShipPackets
extends RefCounted

## Ship states: docked, away.
const DOCKED: int = 0
const AWAY: int = 2


static func ship_request() -> Dictionary:
	return { "op": Packet.SHIP_REQUEST }


static func ship_state(state: int) -> Dictionary:
	return { "op": Packet.SHIP_STATE, "state": state, "value": 0 }


## The ship arriving (12, 6) or leaving (8, 2).
static func ship_move(arriving: bool) -> Dictionary:
	return { "op": Packet.SHIP_MOVE, "target": 12 if arriving else 8, "value": 6 if arriving else 2 }
