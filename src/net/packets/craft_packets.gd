## Crafting's messages (ui-windows.md 84); the actions and codes are in [Crafting].
## The ops stay in [Packet], the op registry.
class_name CraftPackets
extends PacketBuilder


static func craft(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.CRAFT, action, extra)


static func craft_result(action: int, code: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": Packet.CRAFT_RESULT, "action": action, "code": code }
	message.merge(extra)
	return message


static func profession(skill_id: int, level: int, points: int, leveled: bool) -> Dictionary:
	return { "op": Packet.PROFESSION, "skill_id": skill_id, "level": level, "exp": points, "leveled": leveled }
