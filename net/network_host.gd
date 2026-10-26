## The server's side of the network (Phase 5): an ENet host whose peers each get a [ClientSession] from the
## [LoginServer] as they connect. [method receive] hands their messages to the sessions; [method flush] sends what
## the sessions queued. A peer that leaves takes its character out and frees its account.
class_name NetworkHost
extends RefCounted

var _host := ENetConnection.new()
var _login: LoginServer
var _sessions: Dictionary[ENetPacketPeer, ClientSession] = { }


func _init(login: LoginServer) -> void:
	_login = login


## Listens on [param port] for at most [param max_peers] clients; false when it can't.
func start(port: int, max_peers: int = 64) -> bool:
	return _host.create_host_bound("*", port, max_peers, NetworkConnection.CHANNEL_COUNT) == OK


## Takes every waiting network event: connections, messages for the sessions, disconnects.
func receive() -> void:
	while true:
		var event: Array = _host.service()
		var type: int = int(event[0])
		if type == ENetConnection.EVENT_NONE or type == ENetConnection.EVENT_ERROR:
			break
		var peer: ENetPacketPeer = event[1]
		match type:
			ENetConnection.EVENT_CONNECT:
				_sessions[peer] = _login.connect_client()
			ENetConnection.EVENT_RECEIVE:
				var message: Dictionary = MessageCodec.decode(peer.get_packet())
				if _sessions.has(peer) and not message.is_empty():
					_sessions[peer].send_to_server(message)
			ENetConnection.EVENT_DISCONNECT:
				var session: ClientSession = _sessions.get(peer)
				if session != null:
					_sessions.erase(peer)
					_login.disconnect_client(session)


## Sends every session's queued messages to its peer.
func flush() -> void:
	for peer: ENetPacketPeer in _sessions:
		for message: Dictionary in _sessions[peer].take_from_server():
			peer.send(NetworkConnection.CHANNEL, MessageCodec.encode(message), ENetPacketPeer.FLAG_RELIABLE)
	_host.flush()


## How many clients are connected.
func get_session_count() -> int:
	return _sessions.size()
