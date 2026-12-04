## Map transfer's messages (field.md "Portals and map transfer", "Death and revive"): the transfer targets,
## the refusal reasons and the builders.
## The ops stay in [Packet], the op registry.
class_name TransferPackets
extends RefCounted

## The transfer request's target for a portal transfer, and for reviving in town.
const BY_PORTAL: int = -1
const REVIVE: int = 0
## [constant Packet.TRANSFER_IGNORED] reasons.
const CLOSED: int = 1
const CANNOT_GO: int = 2
const TEXT: int = 3
const CANNOT_TELEPORT: int = 4
const TEXT_2: int = 5


## Moves the character to map [param map_id] (at [param portal_name], "" for the spawn point).
## Moves the character to ([param x], [param y]) of the map it is in. With [param fade] the client brings the map
## back behind a black fade instead of the teleport effect, which is how a fall below the map reads to the one who
## fell.
static func position_teleport(x: int, y: int, fade: bool = false) -> Dictionary:
	return { "op": Packet.POSITION_TELEPORT, "x": x, "y": y, "fade": fade }


static func field_ready() -> Dictionary:
	return { "op": Packet.FIELD_READY }


## Moves the character to [param map_id] at [param portal_name], or at the portal with id [param portal_id] when one
## is given (a random spawn point for /goto), or at the spot [param at] (the dev tools' map viewer).
static func set_field(map_id: int, portal_name: String = "", portal_id: int = -1, at: Variant = null) -> Dictionary:
	var message: Dictionary = { "op": Packet.SET_FIELD, "map_id": map_id, "portal_name": portal_name }
	if portal_id >= 0:
		message["portal_id"] = portal_id
	if at is Vector2i:
		message["x"] = (at as Vector2i).x
		message["y"] = (at as Vector2i).y
	return message


static func revive_in_town() -> Dictionary:
	return { "op": Packet.TRANSFER_FIELD, "target": REVIVE, "portal_name": "" }


## Uses portal [param portal_name] of the current map, the character at ([param x], [param y]).
static func transfer_field(portal_name: String, x: int, y: int) -> Dictionary:
	return { "op": Packet.TRANSFER_FIELD, "target": BY_PORTAL, "portal_name": portal_name, "x": x, "y": y }


static func script_portal(portal_name: String, x: int, y: int) -> Dictionary:
	return { "op": Packet.SCRIPT_PORTAL, "portal_name": portal_name, "x": x, "y": y }


## A refused transfer: [param reason] (the reasons above) and, for reasons 3 and 5, [param text].
static func transfer_ignored(reason: int, text: String = "") -> Dictionary:
	return { "op": Packet.TRANSFER_IGNORED, "reason": reason, "text": text }


static func teleport_report(from: PortalData, to: PortalData, collision: bool) -> Dictionary:
	return {
		"op": Packet.TELEPORT_REPORT,
		"from": from.portal_name,
		"to": to.portal_name,
		"from_x": from.x,
		"from_y": from.y,
		"to_x": to.x,
		"to_y": to.y,
		"collision": collision,
	}


## [param at]: where the character appears ({"x", "y", "action", "foothold"}; empty when unknown).
static func enter_field(map_id: int, at: Dictionary = { }) -> Dictionary:
	return { "op": Packet.ENTER_FIELD, "map_id": map_id, "at": at }
