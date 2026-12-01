## The headless server process (Phase 5): its worlds' channels ([WorldServer]) and their [LoginServer] behind a
## [NetworkHost], run every 30 ms tick of real time, keeping its characters in a SQLite file. Start it with:
## Godot --headless --path . res://net/server_main.tscn -- --port=8484 --db=user://maplestory.db --channels=40
##     --auto-register
## (--db: a SQLite file, or a postgres://user:password@host:port/database URL for [PostgresStore]; the
## MAPLE_DATABASE_URL environment variable wins over it, so a container's password stays out of its command line;
## --channels: how many channels the first world has, live CW's 40 by default; --auto-register: an unknown account name
## logging in makes a new account; --rules=path: the rules file, res://server_rules.cfg by default, so an exported
## server can read one outside its pack; --stop-file=path: when that file appears, everyone is saved and the process
## ends, which is how a container's stop signal reaches it, as Godot can't catch signals). The rules (e.g. HP / MP randomization) are in it ([ServerRules]),
## and so are the worlds it runs ([code][worlds] enabled[/code]: Windia alone by default).
extends Node

## The game data the server reads.
const ASSET_ROOT: String = "res://assets_cw"
## The database file when --db isn't given.
const DEFAULT_DATABASE: String = "user://maplestory.db"
## The environment variable naming the database (a postgres:// URL or a SQLite path), over --db.
const DATABASE_URL_VARIABLE: String = "MAPLE_DATABASE_URL"
## How often the stop file is looked for (ms).
const STOP_CHECK_MS: int = 1000

## The most ticks one frame runs to catch up; a longer stall's backlog is dropped (the world runs late rather than
## spiraling into ever longer frames).
const MAX_CATCH_UP_TICKS: int = 10

## The server's worlds; the first is the one the world list opens on for a new account.
var _worlds: Array[WorldServer] = []
var _login: LoginServer
var _host: NetworkHost
var _last_ms: int = 0
var _carry_ms: int = 0
var _stop_file: String = ""
var _next_stop_check_ms: int = 0


func _ready() -> void:
	Assets.root = ASSET_ROOT
	var missing: String = AssetCheck.report(ASSET_ROOT)
	if not missing.is_empty():
		# A server without the converted client has no maps, mobs or items to run: stop with one clear line.
		printerr(missing)
		get_tree().quit(1)
		return
	var port: int = NetworkConnection.DEFAULT_PORT
	var database: String = DEFAULT_DATABASE
	var channel_count: int = 0
	var auto_register: bool = false
	var rules: String = ServerRules.RULES_FILE
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--rules="):
			rules = argument.trim_prefix("--rules=")
		elif argument.begins_with("--stop-file="):
			_stop_file = argument.trim_prefix("--stop-file=")
	ServerRules.load_file(rules)
	print("Rules: %s" % rules)
	# /shutdown and /forceshutdown stop the process (the clients were told to quit first).
	ServerCommands.on_shutdown = func(_saved: bool) -> void:
		_end_process()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--port="):
			port = int(argument.trim_prefix("--port="))
		elif argument.begins_with("--db="):
			database = argument.trim_prefix("--db=")
		elif argument.begins_with("--channels="):
			channel_count = int(argument.trim_prefix("--channels="))
		elif argument == "--auto-register":
			auto_register = true
	if not OS.get_environment(DATABASE_URL_VARIABLE).is_empty():
		database = OS.get_environment(DATABASE_URL_VARIABLE)
	var store: CharacterStore = _open_store(database)
	if store == null:
		get_tree().quit(1)
		return
	var channel_counts: Dictionary[int, int] = ServerRules.world_channels.duplicate()
	if channel_count > 0:
		channel_counts[ServerRules.worlds[0]] = channel_count
	_worlds = WorldServer.make_worlds(ServerRules.worlds, channel_counts, store)
	_login = LoginServer.new(_worlds[0])
	_login.auto_register = auto_register
	print("Database: %s" % _describe(database))
	for world: WorldServer in _worlds:
		print("World %s (%d): %d channels." % [world.world_name, world.id, world.channels.size()])
	_host = NetworkHost.new(_login)
	if not _host.start(port):
		push_error("Couldn't listen on port %d." % port)
		get_tree().quit(1)
		return
	print("Server listening on port %d." % port)
	_last_ms = Time.get_ticks_msec()


func _process(_delta: float) -> void:
	if _host == null:
		return
	var now: int = Time.get_ticks_msec()
	if not _stop_file.is_empty() and now >= _next_stop_check_ms:
		_next_stop_check_ms = now + STOP_CHECK_MS
		if FileAccess.file_exists(_stop_file):
			_stop()
			return
	_carry_ms += now - _last_ms
	_last_ms = now
	var ticks: int = 0
	while _carry_ms >= GameClock.TICK_MS:
		if ticks == MAX_CATCH_UP_TICKS:
			_carry_ms %= GameClock.TICK_MS
			break
		ticks += 1
		_carry_ms -= GameClock.TICK_MS
		_host.receive()
		_login.tick()
		for world: WorldServer in _worlds:
			world.tick(GameClock.TICK_MS)
		_host.flush()


## The stop file appeared: everyone is saved and the process ends (the file stays: whoever made it clears it).
func _stop() -> void:
	print("Stopping: saved %d characters." % _worlds[0].save_all_worlds())
	_worlds[0].store.close()
	_worlds.clear()
	_host = null
	_end_process()


## Ends the process (everything is saved by then). Godot 4.8-beta1's Linux export template corrupts its heap while
## shutting down (it aborts even on a bare --quit), so there the process ends itself at once instead of running the
## engine's teardown.
func _end_process() -> void:
	if OS.has_feature("template") and OS.get_name() == "Linux":
		OS.kill(OS.get_process_id())
	get_tree().quit()


## Saves everyone (characters and accounts, like /saveall) before the process ends.
func _notification(what: int) -> void:
	if (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE) and not _worlds.is_empty():
		_worlds[0].save_all_worlds()
		if _worlds[0].store != null:
			_worlds[0].store.close()


## The store [param database] names: a [PostgresStore] for a postgres:// URL, else a [SqliteStore] file; null
## (after an error) when it can't be opened.
static func _open_store(database: String) -> CharacterStore:
	if not PostgresStore.parse_url(database).is_empty():
		var postgres := PostgresStore.new()
		return postgres if postgres.open(database) else null
	var sqlite := SqliteStore.new()
	return sqlite if sqlite.open(database) else null


## [param database] for the log, without a URL's password.
static func _describe(database: String) -> String:
	var parts: Dictionary = PostgresStore.parse_url(database)
	if parts.is_empty():
		return ProjectSettings.globalize_path(database)
	return "postgres://%s@%s:%d/%s" % [parts["user"], parts["host"], parts["port"], parts["database"]]
