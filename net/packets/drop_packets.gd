## Drops' messages (drops.md): the enter, leave and owner types and the builders. The pickup results
## are in [MessagePackets].
## The ops stay in [Packet], the op registry.
class_name DropPackets
extends RefCounted

## [constant Packet.DROP_ENTER_FIELD] enter types: a new drop (arc and sound), or one already on the ground.
const ENTER_NEW: int = 1
const ENTER_EXISTING: int = 2
## [constant Packet.DROP_LEAVE_FIELD] types: expired (fades), picked up (flies to the character).
const LEAVE_EXPIRE: int = 0
const LEAVE_PICKED_UP: int = 2
## Picked up by the owner's pet (drops.md 5: character id and pet index): flies to the pet.
const LEAVE_PET: int = 5
## Drop owner types: the owner only, the party, anyone.
const OWN_OWNER: int = 0
const OWN_PARTY: int = 1
const OWN_FREE: int = 2


## A drop enters the field: an item (or [param meso] mesos when non-zero) landing at ([param x], [param y]),
## flying there from ([param from_x], [param from_y]) after [param delay_ms].
static func drop_enter_field(
	enter_type: int,
	drop_id: int,
	item_id: int,
	meso: int,
	owner_id: int,
	own_type: int,
	x: int,
	y: int,
	source_id: int,
	from_x: int,
	from_y: int,
	delay_ms: int,
) -> Dictionary:
	return {
		"op": Packet.DROP_ENTER_FIELD,
		"enter_type": enter_type,
		"id": drop_id,
		"item_id": item_id,
		"meso": meso,
		"owner_id": owner_id,
		"own_type": own_type,
		"x": x,
		"y": y,
		"source_id": source_id,
		"from_x": from_x,
		"from_y": from_y,
		"delay_ms": delay_ms,
	}


static func drop_leave_field(drop_id: int, leave_type: int, character_id: int = 0) -> Dictionary:
	return { "op": Packet.DROP_LEAVE_FIELD, "id": drop_id, "type": leave_type, "character_id": character_id }


static func drop_pickup(drop_id: int, x: int, y: int) -> Dictionary:
	return { "op": Packet.DROP_PICKUP, "id": drop_id, "x": x, "y": y }
