## A server-side portal script: one file per script name at res://server/scripts/portal/<script>.gd (the portal's
## WZ "script") extending this class and overriding [method enter]. CW's portal scripts are server-side and
## unknown, so the scripts are stand-ins; [method todo] marks the ones whose behavior is a guess.
class_name PortalScript
extends RefCounted

var session: ClientSession
var server: GameServer
## The portal the character used.
var portal: PortalData
## True once the script answered the client (a warp or a refusal); otherwise the server unlocks it.
var answered: bool = false


## What using the portal does; override it.
func enter() -> void:
	pass


## The maps this script can carry the character to from map [param from_map] (the dev tools' map viewer,
## [MapGraph]); no gameplay reads it. A script that teleports lists its destinations; a cab between towns lists
## none, since a line from every town to every other says nothing about the world.
static func get_teleports(_from_map: int) -> Array[int]:
	return []


## Sends the character to map [param map_id], at [param portal_name] (the spawn point when empty).
func warp(map_id: int, portal_name: String = "") -> void:
	answered = true
	# A script portal's own sound, sent by the script as it moves the character (the Free Market's portals play it
	# live).
	session.send_to_client(UserEffectPackets.portal_sound_effect())
	server.set_field(session, map_id, portal_name)


## Refuses the use with [param text] (a transfer refusal with the server's text).
func refuse(text: String) -> void:
	answered = true
	session.send_to_client(TransferPackets.transfer_ignored(TransferPackets.TEXT, text))


## The map the character stands in.
func get_map_id() -> int:
	return session.field.map_id if session.field != null else 0


## Marks a script whose real behavior is unknown: refuses with a searchable "[TODO_PORTAL] <script>" text.
func todo() -> void:
	refuse("[TODO_PORTAL] %s" % portal.script_name)
