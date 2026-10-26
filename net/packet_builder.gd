## The helpers [Packet] and the feature packet classes (res://net/packets/) build their messages with.
class_name PacketBuilder
extends RefCounted


## A message of [param op] with [param action], then [param extra]'s fields (the many builders of that shape).
static func _with_action(op: int, action: int, extra: Dictionary) -> Dictionary:
	var message: Dictionary = { "op": op, "action": action }
	message.merge(extra)
	return message
