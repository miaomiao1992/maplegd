## A client-side Field (field/field.gd) on a real CW map, connected to the
## in-memory ServerHarness (never the user's database), stepped by hand: the
## GameClock autoload is paused and each step emits its ticked signal, so one
## step is exactly one 30 ms game tick on the client and the server.
##
## Usage:
##   var client := ClientFixture.new(self)        # self: the GutTest
##   await client.start("Hero", ServerHarness.HENESYS)
##   client.step(10)
##   client.field.mobs, client.field.drops, client.field.hud ...
##   client.free_field()                         # in after_each
extends RefCounted

const ServerHarness := preload("res://test/fixtures/server_harness.gd")
const UiFixtures := preload("res://test/ui/ui_fixtures.gd")
const ASSET_ROOT: String = "res://assets_cw"

var test: GutTest
var harness: ServerHarness
var field: Field
var connection: LocalConnection
## Every message the client sent, in order (op + fields).
var sent: Array[Dictionary] = []


func _init(owner_test: GutTest) -> void:
	test = owner_test


## Builds the Field for a character named [param character_name] in
## [param map_id] and runs [param warm_up] ticks so it has entered the map.
func start(
	character_name: String,
	map_id: int,
	stats: CharacterStats = null,
	warm_up: int = 10,
) -> void:
	UiFixtures.redirect_options()
	# A level up or job change asks for an automatic screenshot, which a window
	# run would save to the player's screenshot folder: off for tests.
	GameOptions.get_options().set_value("shot_auto", 0)
	GameClock.process_mode = Node.PROCESS_MODE_DISABLED
	harness = ServerHarness.new()
	if stats == null:
		stats = ServerHarness.make_stats(character_name)
	connection = RecordingConnection.new(harness.server, sent)
	connection.join(stats, [] as Array[int], { } as Dictionary[int, int])
	field = Field.new()
	field.asset_root = ASSET_ROOT
	field.map_id = map_id
	field.player_stats = stats
	field.show_debug = false
	field.connection = connection
	test.add_child(field)
	step(warm_up)
	await test.wait_process_frames(2)


## Runs [param ticks] game ticks (the client's and, through the connection,
## the server's).
func step(ticks: int = 1) -> void:
	for tick: int in ticks:
		GameClock.ticked.emit()


## Steps until [param condition] holds, at most [param max_ticks] ticks;
## returns whether it held.
func step_until(condition: Callable, max_ticks: int = 200) -> bool:
	for tick: int in max_ticks:
		if condition.call():
			return true
		step()
	return bool(condition.call())


## The client's own session on the server.
func own_session() -> ClientSession:
	for session: ClientSession in harness.world.get_all_sessions():
		if session.character != null and session.character.id == connection.character_id:
			return session
	return null


## The messages the client sent with op [param op].
func sent_with_op(op: int) -> Array[Dictionary]:
	return ServerHarness.with_op(sent, op)


## Another character in [param map_id] on the same server (a ClientSession the
## test drives directly).
func join_other(character_name: String, map_id: int) -> ClientSession:
	return harness.join(character_name, map_id)


## Frees the Field and puts the clock and the options back.
func free_field() -> void:
	if is_instance_valid(field):
		field.free()
	GameClock.process_mode = Node.PROCESS_MODE_INHERIT
	UiFixtures.restore_options()


## A LocalConnection that also records what the client sends.
class RecordingConnection:
	extends LocalConnection

	var _log: Array[Dictionary]


	func _init(server: GameServer, sent_log: Array[Dictionary]) -> void:
		super(server)
		_log = sent_log


	func send(message: Dictionary) -> void:
		_log.append(message.duplicate(true))
		super(message)
