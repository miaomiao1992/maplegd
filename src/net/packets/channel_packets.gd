## Channel change's messages (login-and-channels.md "Channel change"): the refusal reasons and the builders.
## The ops stay in [Packet], the op registry.
class_name ChannelPackets
extends RefCounted

## [constant Packet.CHANNEL_CHANGE_REFUSED] reasons (login-and-channels.md "Channel change" 5): 1 can't move
## there, 15 not on this map.
const REFUSED: int = 1
const REFUSED_ON_MAP: int = 15


static func change_channel(channel: int) -> Dictionary:
	return { "op": Packet.CHANGE_CHANNEL, "channel": channel }


static func channel_change_refused(reason: int) -> Dictionary:
	return { "op": Packet.CHANNEL_CHANGE_REFUSED, "reason": reason }


## [param chase]: where the character stands (x, y), overriding the portal on arrival (field.md "Entering a map" 2).
static func channel_changed(channel: int, map_id: int, portal_name: String, chase: Vector2i) -> Dictionary:
	return {
		"op": Packet.CHANNEL_CHANGED,
		"channel": channel,
		"map_id": map_id,
		"portal_name": portal_name,
		"x": chase.x,
		"y": chase.y,
	}
