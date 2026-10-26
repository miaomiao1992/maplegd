## An in-memory world for server tests: one or more channels with no
## database (store stays null, so nothing touches user://local.db), seeded
## generators, and helpers to connect characters and trade messages.
##
## Usage:
##   var harness := ServerHarness.new()
##   var session := harness.join("Tester", ServerHarness.HENESYS)
##   harness.send(session, Packet.some_request(...))
##   var replies := harness.step(session)
extends RefCounted

## Henesys (CW renumbered it): a town every test can enter.
const HENESYS: int = 10001000
const TICK_MS: int = 30
const NO_RULES_FILE: String = "res://test/fixtures/no_server_rules.cfg"

var server: GameServer
var world: WorldServer


## A world with [param channel_count] channels; channel 0 is [member server].
func _init(channel_count: int = 1, seed_value: int = 1) -> void:
	# Pin the switchable rules instead of reading the user's server_rules.cfg
	# (a missing file marks the rules loaded and keeps the defaults).
	ServerRules.load_file(NO_RULES_FILE)
	ServerRules.randomize_hp_mp = true
	server = GameServer.new()
	world = WorldServer.new(WorldServer.DEFAULT_ID, WorldServer.DEFAULT_NAME, channel_count, server)
	for channel: GameServer in world.channels:
		channel.random.seed = seed_value


## Starting stats for a new character named [param character_name].
static func make_stats(character_name: String, level: int = 1, job: int = 0) -> CharacterStats:
	var stats := CharacterStats.new()
	stats.character_name = character_name
	stats.level = level
	stats.job = job
	return stats


## A connected character that has entered [param map_id]; its welcome
## messages are discarded.
func join(
	character_name: String,
	map_id: int = HENESYS,
	stats: CharacterStats = null,
	equipment: Array[int] = [],
	items: Dictionary[int, int] = { },
	channel: int = 0,
) -> ClientSession:
	if stats == null:
		stats = make_stats(character_name)
	var game: GameServer = world.channels[channel]
	var session: ClientSession = game.connect_client(stats, equipment, items)
	session.local = true
	session.send_to_server(TransferPackets.enter_field(map_id, { }))
	game.tick(TICK_MS)
	session.take_from_server()
	return session


## Queues [param message] from [param session]'s client, as it would arrive
## over the wire.
func send(session: ClientSession, message: Dictionary) -> void:
	session.send_to_server(MessageCodec.round_trip(message))


## Runs every channel for [param elapsed_ms].
func tick(elapsed_ms: int = TICK_MS) -> void:
	world.tick(elapsed_ms)


## Runs one tick and returns what the server sent [param session] since the
## last call.
func step(session: ClientSession, elapsed_ms: int = TICK_MS) -> Array[Dictionary]:
	tick(elapsed_ms)
	return take(session)


## What the server sent [param session] since the last call, round-tripped.
static func take(session: ClientSession) -> Array[Dictionary]:
	var messages: Array[Dictionary] = []
	for message: Dictionary in session.take_from_server():
		messages.append(MessageCodec.round_trip(message))
	return messages


## The messages in [param messages] with op [param op].
static func with_op(messages: Array[Dictionary], op: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for message: Dictionary in messages:
		if int(message.get("op", -1)) == op:
			found.append(message)
	return found


## The first message with op [param op], or an empty dictionary.
static func first_op(messages: Array[Dictionary], op: int) -> Dictionary:
	var found: Array[Dictionary] = with_op(messages, op)
	return found[0] if not found.is_empty() else { }


## The ops of [param messages], in order.
static func ops(messages: Array[Dictionary]) -> Array[int]:
	var result: Array[int] = []
	for message: Dictionary in messages:
		result.append(int(message.get("op", -1)))
	return result
