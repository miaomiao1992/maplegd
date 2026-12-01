## Pets' messages ([ServerPets]); the actions are in [Pets].
## The ops stay in [Packet], the op registry.
class_name PetPackets
extends PacketBuilder


static func pet(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.PET, action, extra)


static func pet_event(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.PET_EVENT, action, extra)


static func set_pet_potion(kind: int, item_id: int) -> Dictionary:
	return { "op": Packet.SET_PET_POTION, "kind": kind, "item_id": item_id }
