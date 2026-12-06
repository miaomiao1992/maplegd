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


## Takes every waiting network event: connections, messages for the sessions, disconnects. Each one is printed:
## a client that drops out (a crash, a freeze past ENet's timeout, a pulled cable) leaves no other trace, and a
## packet that arrives unreadable is dropped rather than answered, so both are worth a line in the log.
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
				print("Connected: %s." % _describe(peer))
			ENetConnection.EVENT_RECEIVE:
				var message: Dictionary = MessageCodec.decode(peer.get_packet())
				if not _sessions.has(peer):
					continue
				if message.is_empty():
					print("Unreadable packet from %s; dropped." % _describe(peer))
					continue
				_sessions[peer].send_to_server(message)
			ENetConnection.EVENT_DISCONNECT:
				var session: ClientSession = _sessions.get(peer)
				print("Disconnected: %s." % _describe(peer))
				if session != null:
					_sessions.erase(peer)
					_login.disconnect_client(session)


## Who [param peer] is, for the log: its character, else its account, else its address.
func _describe(peer: ENetPacketPeer) -> String:
	var session: ClientSession = _sessions.get(peer)
	var address: String = "%s:%d" % [peer.get_remote_address(), peer.get_remote_port()]
	if session == null:
		return address
	if session.character != null:
		return "%s (%s)" % [session.character.stats.character_name, address]
	if not session.account_name.is_empty():
		return "%s (%s)" % [session.account_name, address]
	return address


## Sends every session's queued messages to its peer.
func flush() -> void:
	for peer: ENetPacketPeer in _sessions:
		for message: Dictionary in _sessions[peer].take_from_server():
			peer.send(NetworkConnection.CHANNEL, MessageCodec.encode(message), ENetPacketPeer.FLAG_RELIABLE)
	_host.flush()
