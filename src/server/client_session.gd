## One client's connection to the server: two message queues (in-process for now; a network transport will
## replace only this), the character it plays and the field it is in.
class_name ClientSession
extends RefCounted

var character: ServerCharacter
## The logged-in account (0 before login, or for a direct connect) and the world and channel it chose.
var account_id: int = 0
var world: int = -1
var channel: int = -1
## The account's own data (last world, last selected characters, GM flag).
var account_data: Dictionary = { }
## The logged-in account's name ("" before login or for a direct connect).
var account_name: String = ""
## A session of the in-process server (offline play), not a network client.
var local: bool = false
## The field the character is in, or null.
var field: ServerField
## The map the server last sent the client to (SET_FIELD), which its next ENTER_FIELD must name; -1 for none.
var pending_map_id: int = -1
## When the map's time limit runs out (server ms), 0 for none.
var time_limit_end_ms: int = 0
## True while the character moves to another channel (leaving one and entering the next).
var migrating: bool = false
## True from a login until its first field entry sends the welcome line (not after a channel change or the Cash
## Shop).
var welcome_pending: bool = false
## The craft in progress ([ServerCrafting]): "key", "additive", "left", "started_ms"; empty when none.
var crafting: Dictionary = { }
## True while the character is in the Cash Shop ([ServerCashShop]; out of every field).
var in_cash_shop: bool = false

var _to_server: Array[Dictionary] = []
var _to_client: Array[Dictionary] = []


## Queues [param message] from the client for the server.
func send_to_server(message: Dictionary) -> void:
	_to_server.append(message)


## Queues [param message] from the server for the client.
func send_to_client(message: Dictionary) -> void:
	_to_client.append(message)
	# Whatever sets or resets the character's stats, the others in the map see the ones they can (remote-players.md 16).
	var op: int = int(message.get("op", -1))
	if field != null and (op == Packet.TEMPORARY_STAT_SET or op == Packet.TEMPORARY_STAT_RESET):
		field.relay_temporary_stats(self, message)


## The messages the client sent since the last call, oldest first.
func take_from_client() -> Array[Dictionary]:
	var messages: Array[Dictionary] = _to_server
	_to_server = []
	return messages


## The messages the server sent since the last call, oldest first.
func take_from_server() -> Array[Dictionary]:
	var messages: Array[Dictionary] = _to_client
	_to_client = []
	return messages
