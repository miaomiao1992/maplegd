## The Free Market Entrance's exit: back to the map the character came from, at its "market00" portal (Henesys
## Market when none was saved). A stand-in from v40b (Development v40 Beta Edition, scripts/portal/market00.js,
## AGPL-3.0); CW's script is server-side.
extends PortalScript

const HENESYS_MARKET: int = 10001040


func enter() -> void:
	var saved: int = session.character.saved_locations.get("free_market", HENESYS_MARKET)
	session.character.saved_locations.erase("free_market")
	warp(saved, "market00")


## The Free Market Entrance's way out leads wherever the character came in from; the viewer shows the default.
static func get_teleports(_from_map: int) -> Array[int]:
	return [HENESYS_MARKET]
