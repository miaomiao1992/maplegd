## The server run in this process ([method GameServer.get_local]): offline development, tests and replays. Every
## message makes the trip a network would ([method MessageCodec.round_trip]), so the client and server never share
## an object and anything that couldn't be sent is caught here first.
class_name LocalConnection
extends ServerConnection

## The database of the in-process login (the login screen offline; unknown accounts are registered).
const LOCAL_DATABASE: String = "user://local.db"

static var _local_login: LoginServer

var _server: GameServer
var _session: ClientSession
## The login server this connection started at (null for a direct join).
var _login: LoginServer


func _init(server: GameServer = null) -> void:
	_server = server if server != null else GameServer.get_local()


## A connection that starts at the in-process login server, like a network client at the login screen.
static func open_login() -> LocalConnection:
	var connection := LocalConnection.new()
	connection._login = get_local_login()
	connection._session = connection._login.connect_client()
	return connection


## The in-process login server, made on first use with its database ([constant LOCAL_DATABASE]).
static func get_local_login() -> LoginServer:
	if _local_login == null:
		var server: GameServer = GameServer.get_local()
		if server.store == null:
			var store := SqliteStore.new()
			if store.open(LOCAL_DATABASE):
				server.world.store = store
		_local_login = LoginServer.new(server.world)
		_local_login.auto_register = true
	return _local_login


func join(starting_stats: CharacterStats, equipment: Array[int], items: Dictionary[int, int]) -> void:
	if _session != null:
		return
	_session = _server.connect_client(starting_stats, equipment, items)
	_session.local = true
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
	if _login != null:
		_login.tick()
	# Every channel runs (a channel change moves the session to another one).
	if _server.world != null:
		_server.world.tick(elapsed_ms)
	else:
		_server.tick(elapsed_ms)


func close() -> void:
	if _session != null and _login != null:
		_login.disconnect_client(_session)
	elif _session != null:
		var channel: GameServer = (
			_server.world.channels[_session.channel]
			if (_server.world != null and _session.channel >= 0 and _session.channel < _server.world.channels.size())
			else _server
		)
		channel.disconnect_client(_session)
		_session = null
		character_id = 0
