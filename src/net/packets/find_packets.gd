## Find's messages (social.md "Whispers and find"): where a character is ("kind", also a buddy location's) and
## the builders.
## The ops stay in [Packet], the op registry.
class_name FindPackets
extends RefCounted

## A find answer's "kind": not found, on a map, on another channel, in the Cash Shop.
const NOT_FOUND: int = 0
const MAP: int = 1
const OTHER_CHANNEL: int = 2
const CASH_SHOP: int = 3


static func find(target: String) -> Dictionary:
	return { "op": Packet.FIND, "target": target }


static func find_result(target: String, kind: int, map_id: int = 0, channel: int = -1) -> Dictionary:
	return { "op": Packet.FIND_RESULT, "target": target, "kind": kind, "map_id": map_id, "channel": channel }
