## Housing's messages ([ServerHousing]); the actions are in [Housing].
## The ops stay in [Packet], the op registry.
class_name HousingPackets
extends PacketBuilder


static func housing(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.HOUSING, action, extra)


static func housing_event(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.HOUSING_EVENT, action, extra)
