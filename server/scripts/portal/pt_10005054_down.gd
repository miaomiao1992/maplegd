## The way down at the bottom of Sleepy Dungeon V (CW script "pt_10005054_down", type 8): into Forgotten Hollow, to
## Forgotten Dungeon Tunnel's "top00" portal, which leads back here. CW's script is server-side and what opens it
## live isn't known (before v2.0.0 it refused everyone): open to everyone, by choice.
extends PortalScript

const FORGOTTEN_DUNGEON_TUNNEL: int = 10006071
const ARRIVAL: String = "top00"


func enter() -> void:
	warp(FORGOTTEN_DUNGEON_TUNNEL, ARRIVAL)


static func get_teleports(_from_map: int) -> Array[int]:
	return [FORGOTTEN_DUNGEON_TUNNEL]
