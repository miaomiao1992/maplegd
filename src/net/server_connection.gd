## The client's line to the server (Phase 5 step 2): it sends messages, hands over the ones that arrived and knows
## the character it plays. Two kinds: [LocalConnection] runs the server in this process (offline development, tests,
## replays) and [NetworkConnection] talks to a server process over ENet. The client never touches server objects.
@abstract
class_name ServerConnection
extends RefCounted

## The character this connection plays (0 until the server has accepted the join).
var character_id: int = 0


## Joins the server with a character made from [param starting_stats] wearing [param equipment] (item ids) and
## holding [param items] (item id → count). A stand-in for logging in (Phase 5 step 4).
@abstract func join(starting_stats: CharacterStats, equipment: Array[int], items: Dictionary[int, int]) -> void


## Sends [param message] to the server.
@abstract func send(message: Dictionary) -> void


## The messages that arrived since the last call, oldest first.
@abstract func receive() -> Array[Dictionary]


## Advances the connection by [param elapsed_ms]: the local server runs, the network one is polled.
@abstract func tick(elapsed_ms: int) -> void


## Whether the server has accepted the join.
func is_joined() -> bool:
	return character_id != 0


## Ends the connection (the server takes the character out).
@abstract func close() -> void
