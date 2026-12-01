## Where an exported client connects (docs: docker/README.md): [constant FILE_NAME] beside the .exe, section
## "server", key "address" ("host:port", or "host" for [constant NetworkConnection.DEFAULT_PORT]). The first run of
## an exported build writes the file with [constant DEFAULT_ADDRESS]. A --server=host:port command-line argument wins
## over it. Run from the editor (no "template" feature) the client keeps the in-process server unless --server is
## given.
class_name ClientConfig
extends RefCounted

const FILE_NAME: String = "client.cfg"
const SECTION: String = "server"
const ADDRESS_KEY: String = "address"
const DEFAULT_ADDRESS: String = "127.0.0.1:8484"
const SERVER_ARGUMENT: String = "--server="
## Section and key of the Discord application id ([member DiscordPresenceNode.DEFAULT_APP_ID]).
const DISCORD_SECTION: String = "discord"
const APP_ID_KEY: String = "app_id"


## The server address to use ("" for the in-process server).
static func get_server_address() -> String:
	for argument: String in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if argument.begins_with(SERVER_ARGUMENT):
			return argument.trim_prefix(SERVER_ARGUMENT)
	if not OS.has_feature("template"):
		return ""
	var path: String = _path()
	var file := ConfigFile.new()
	if file.load(path) != OK:
		file.set_value(SECTION, ADDRESS_KEY, DEFAULT_ADDRESS)
		file.save(path)
		return DEFAULT_ADDRESS
	return str(file.get_value(SECTION, ADDRESS_KEY, DEFAULT_ADDRESS)).strip_edges()


## The Discord application id the client reports its Rich Presence to: `[discord] app_id=` in the file, so a
## server can point its players at its own Discord application (an empty value turns presence off), or
## [param fallback] where the file says nothing. Only an exported client reads the file.
static func get_discord_app_id(fallback: String) -> String:
	if not OS.has_feature("template"):
		return fallback
	var file := ConfigFile.new()
	if file.load(_path()) != OK:
		return fallback
	return str(file.get_value(DISCORD_SECTION, APP_ID_KEY, fallback)).strip_edges()


## The configuration file beside the executable.
static func _path() -> String:
	return OS.get_executable_path().get_base_dir().path_join(FILE_NAME)
