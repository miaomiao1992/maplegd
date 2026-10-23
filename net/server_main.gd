## The headless server process (Phase 5): a [GameServer] behind a [NetworkHost], run every 30 ms tick of real time,
## keeping its characters in a SQLite file. Start it with:
## Godot --headless --path . res://net/server_main.tscn -- --port=8484 --db=user://maplestory.db --auto-register
## (--auto-register: an unknown account name logging in makes a new account; for development).
extends Node

## The game data the server reads.
const ASSET_ROOT: String = "res://assets_cw"
## The database file when --db isn't given.
const DEFAULT_DATABASE: String = "user://maplestory.db"

var _server := GameServer.new()
var _login := LoginServer.new(_server)
var _host: NetworkHost
var _last_ms: int = 0
var _carry_ms: int = 0


func _ready() -> void:
	Assets.root = ASSET_ROOT
	var port: int = NetworkConnection.DEFAULT_PORT
	var database: String = DEFAULT_DATABASE
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--port="):
			port = int(argument.trim_prefix("--port="))
		elif argument.begins_with("--db="):
			database = argument.trim_prefix("--db=")
		elif argument == "--auto-register":
			_login.auto_register = true
	var store := SqliteStore.new()
	if not store.open(database):
		get_tree().quit(1)
		return
	_server.store = store
	print("Database: %s" % ProjectSettings.globalize_path(database))
	_host = NetworkHost.new(_login)
	if not _host.start(port):
		push_error("Couldn't listen on port %d." % port)
		get_tree().quit(1)
		return
	print("Server listening on port %d." % port)
	_last_ms = Time.get_ticks_msec()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	_carry_ms += now - _last_ms
	_last_ms = now
	while _carry_ms >= GameClock.TICK_MS:
		_carry_ms -= GameClock.TICK_MS
		_host.receive()
		_login.tick()
		_server.tick(GameClock.TICK_MS)
		_host.flush()


## Saves everyone before the process ends.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		for session: ClientSession in _server.sessions:
			_server.save_character(session)
		if _server.store != null:
			_server.store.close()
