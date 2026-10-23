## The headless server process (Phase 5): a [GameServer] behind a [NetworkHost], run every 30 ms tick of real time.
## Start it with: Godot --headless --path . res://net/server_main.tscn -- --port=8484
extends Node

## The game data the server reads.
const ASSET_ROOT: String = "res://assets_cw"

var _server := GameServer.new()
var _host: NetworkHost
var _last_ms: int = 0
var _carry_ms: int = 0


func _ready() -> void:
	Assets.root = ASSET_ROOT
	var port: int = NetworkConnection.DEFAULT_PORT
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--port="):
			port = int(argument.trim_prefix("--port="))
	_host = NetworkHost.new(_server)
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
		_server.tick(GameClock.TICK_MS)
		_host.flush()
