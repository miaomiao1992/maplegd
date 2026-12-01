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


## The server address to use ("" for the in-process server).
static func get_server_address() -> String:
	for argument: String in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if argument.begins_with(SERVER_ARGUMENT):
			return argument.trim_prefix(SERVER_ARGUMENT)
	if not OS.has_feature("template"):
		return ""
	var path: String = OS.get_executable_path().get_base_dir().path_join(FILE_NAME)
	var file := ConfigFile.new()
	if file.load(path) != OK:
		file.set_value(SECTION, ADDRESS_KEY, DEFAULT_ADDRESS)
		file.save(path)
		return DEFAULT_ADDRESS
	return str(file.get_value(SECTION, ADDRESS_KEY, DEFAULT_ADDRESS)).strip_edges()
