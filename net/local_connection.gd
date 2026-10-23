## The server run in this process ([method GameServer.get_local]): offline development, tests and replays. Every
## message makes the trip a network would ([method MessageCodec.round_trip]), so the client and server never share
## an object and anything that couldn't be sent is caught here first.
class_name LocalConnection
extends ServerConnection

var _server: GameServer
var _session: ClientSession


func _init(server: GameServer = null) -> void:
	_server = server if server != null else GameServer.get_local()


func join(starting_stats: CharacterStats, equipment: Array[int], items: Dictionary[int, int]) -> void:
	if _session != null:
		return
	_session = _server.connect_client(starting_stats, equipment, items)
	character_id = _session.character.id


func send(message: Dictionary) -> void:
	if _session != null:
		_session.send_to_server(MessageCodec.round_trip(message))


func receive() -> Array[Dictionary]:
	var messages: Array[Dictionary] = []
	if _session == null:
		return messages
	for message: Dictionary in _session.take_from_server():
		messages.append(MessageCodec.round_trip(message))
	return messages


func tick(elapsed_ms: int) -> void:
	_server.tick(elapsed_ms)


func close() -> void:
	if _session != null:
		_server.disconnect_client(_session)
		_session = null
		character_id = 0
