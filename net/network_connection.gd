## The client's line to a server process over ENet (Phase 5 step 2): one reliable, ordered channel carrying
## [MessageCodec] messages. Joining waits (up to [constant JOIN_TIMEOUT_MS]) for the connection and the server's
## JOINED answer, so the field starts with its character id as it does in process.
class_name NetworkConnection
extends ServerConnection

## The default server port.
const DEFAULT_PORT: int = 8484
## The channel every message travels on.
const CHANNEL: int = 0
const CHANNEL_COUNT: int = 1
## How long joining may take before giving up.
const JOIN_TIMEOUT_MS: int = 5000
const POLL_STEP_MS: int = 10

var _host := ENetConnection.new()
var _peer: ENetPacketPeer
var _connected: bool = false
var _outgoing: Array[Dictionary] = []
var _incoming: Array[Dictionary] = []


## Connects to [param address] ("host:port", or "host" for [constant DEFAULT_PORT]).
func _init(address: String) -> void:
	var parts: PackedStringArray = address.split(":")
	var port: int = int(parts[1]) if parts.size() > 1 else DEFAULT_PORT
	if _host.create_host(1, CHANNEL_COUNT) != OK:
		push_error("Couldn't create the network client.")
		return
	_peer = _host.connect_to_host(parts[0], port, CHANNEL_COUNT)


func join(starting_stats: CharacterStats, equipment: Array[int], items: Dictionary[int, int]) -> void:
	send(LoginPackets.join(starting_stats.to_data(), equipment, items))
	var waited: int = 0
	while not is_joined() and waited < JOIN_TIMEOUT_MS and _peer != null:
		_poll()
		OS.delay_msec(POLL_STEP_MS)
		waited += POLL_STEP_MS
	if not is_joined():
		push_error("The server didn't accept the join.")


func send(message: Dictionary) -> void:
	if not _connected:
		_outgoing.append(message)
		return
	_peer.send(CHANNEL, MessageCodec.encode(message), ENetPacketPeer.FLAG_RELIABLE)


func receive() -> Array[Dictionary]:
	var messages: Array[Dictionary] = _incoming
	_incoming = []
	return messages


func tick(_elapsed_ms: int) -> void:
	_poll()


## The round trip to the server (ENet's estimate, ms), 0 while not connected.
func get_ping_ms() -> int:
	return int(_peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)) if _peer != null else 0


func close() -> void:
	if _host == null:
		return
	if _peer != null:
		_peer.peer_disconnect()
		_host.flush()
	_host.destroy()
	_host = null
	_peer = null
	_connected = false
	character_id = 0


## Handles every network event waiting: the connection (sends what was queued), messages (JOINED sets the
## character), a disconnect.
func _poll() -> void:
	if _peer == null:
		return
	while true:
		var event: Array = _host.service()
		var type: int = int(event[0])
		if type == ENetConnection.EVENT_NONE or type == ENetConnection.EVENT_ERROR:
			break
		match type:
			ENetConnection.EVENT_CONNECT:
				_connected = true
				for message: Dictionary in _outgoing:
					send(message)
				_outgoing.clear()
			ENetConnection.EVENT_RECEIVE:
				var message: Dictionary = MessageCodec.decode((event[1] as ENetPacketPeer).get_packet())
				if int(message.get("op", -1)) == Packet.JOINED:
					character_id = int(message["character_id"])
				elif not message.is_empty():
					_incoming.append(message)
			ENetConnection.EVENT_DISCONNECT:
				_connected = false
				character_id = 0
				push_warning("Disconnected from the server.")
	_host.flush()
