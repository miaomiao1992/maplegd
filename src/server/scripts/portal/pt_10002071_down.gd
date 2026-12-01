## The cave entrance at the bottom of the Tree Tunnel north of Ellinia (CW script "pt_10002071_down", type 8): the way
## into Forgotten Hollow, to Forgotten Entrance III's "east00" portal, which leads back here. CW's script is
## server-side; live it follows Arwen's event quests, which the clone leaves out, so it is open to everyone (by
## choice).
extends PortalScript

const FORGOTTEN_ENTRANCE_3: int = 10006060
const ARRIVAL: String = "east00"


func enter() -> void:
	warp(FORGOTTEN_ENTRANCE_3, ARRIVAL)


static func get_teleports(_from_map: int) -> Array[int]:
	return [FORGOTTEN_ENTRANCE_3]
