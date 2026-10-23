## The server's side of the network (Phase 5 step 2): an ENet host whose peers each get a [ClientSession] in the
## [GameServer] once they join. [method receive] hands their messages to the sessions; [method flush] sends what the
## sessions queued. A peer that leaves takes its character out.
class_name NetworkHost
extends RefCounted

var _host := ENetConnection.new()
var _server: GameServer
var _sessions: Dictionary[ENetPacketPeer, ClientSession] = {}


func _init(server: GameServer) -> void:
	_server = server


## Listens on [param port] for at most [param max_peers] clients; false when it can't.
func start(port: int, max_peers: int = 64) -> bool:
	return _host.create_host_bound("*", port, max_peers, NetworkConnection.CHANNEL_COUNT) == OK


## Takes every waiting network event: joins, messages for the sessions, disconnects.
func receive() -> void:
	while true:
		var event: Array = _host.service()
		var type: int = int(event[0])
		if type == ENetConnection.EVENT_NONE or type == ENetConnection.EVENT_ERROR:
			break
		var peer: ENetPacketPeer = event[1]
		match type:
			ENetConnection.EVENT_RECEIVE:
				_on_message(peer, MessageCodec.decode(peer.get_packet()))
			ENetConnection.EVENT_DISCONNECT:
				var session: ClientSession = _sessions.get(peer)
				if session != null:
					_sessions.erase(peer)
					_server.disconnect_client(session)


## Sends every session's queued messages to its peer.
func flush() -> void:
	for peer: ENetPacketPeer in _sessions:
		for message: Dictionary in _sessions[peer].take_from_server():
			peer.send(NetworkConnection.CHANNEL, MessageCodec.encode(message), ENetPacketPeer.FLAG_RELIABLE)
	_host.flush()


## How many clients are joined.
func get_session_count() -> int:
	return _sessions.size()


## A peer's message: the first must be JOIN (it makes the character; a stand-in for logging in, Phase 5 step 4),
## every later one goes to its session.
func _on_message(peer: ENetPacketPeer, message: Dictionary) -> void:
	var session: ClientSession = _sessions.get(peer)
	if session != null:
		session.send_to_server(message)
		return
	if int(message.get("op", -1)) != Packet.JOIN:
		return
	var equipment: Array[int] = []
	equipment.assign(message.get("equipment", []))
	var items: Dictionary[int, int] = {}
	items.assign(message.get("items", {}))
	session = _server.connect_client(CharacterStats.from_data(message.get("stats", {})), equipment, items)
	_sessions[peer] = session
	peer.send(NetworkConnection.CHANNEL, MessageCodec.encode(Packet.joined(session.character.id)),
			ENetPacketPeer.FLAG_RELIABLE)
