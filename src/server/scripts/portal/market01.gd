## Henesys Market's Free Market portal: remembers the map and goes to the Free Market Entrance. A stand-in from
## v40b (Development v40 Beta Edition, scripts/portal/market01.js, AGPL-3.0); CW's script is server-side.
extends PortalScript

const FREE_MARKET_ENTRANCE: int = 80002000


func enter() -> void:
	session.character.saved_locations["free_market"] = get_map_id()
	warp(FREE_MARKET_ENTRANCE, "out00")


static func get_teleports(_from_map: int) -> Array[int]:
	return [FREE_MARKET_ENTRANCE]
