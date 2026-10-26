## Server rules a world can switch, read once at start from [constant RULES_FILE] (the project's
## server_rules.cfg) by [method load_file]; a missing file or key keeps the defaults here.
## [member randomize_hp_mp] ([code][hp_mp] randomize[/code]): max HP / MP gains rolled in their ranges (CW: an AP
## into HP / MP, a warrior's 2nd-job grant); off, every roll takes the range's highest value (a rule private servers
## often use, e.g. a modified v83 server).
class_name ServerRules
extends RefCounted

const RULES_FILE: String = "res://server_rules.cfg"

static var randomize_hp_mp: bool = true
static var _loaded: bool = false


## Reads [param path] once (later calls do nothing); unknown or missing values keep their defaults.
static func load_file(path: String = RULES_FILE) -> void:
	if _loaded:
		return
	_loaded = true
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	randomize_hp_mp = bool(file.get_value("hp_mp", "randomize", randomize_hp_mp))


## A max HP / MP gain in [param low] .. [param high]: rolled with [param random], or [param high] when the rule is
## off (or there is no generator).
static func roll_hp_mp(random: RandomNumberGenerator, low: int, high: int) -> int:
	if not randomize_hp_mp or random == null:
		return high
	return random.randi_range(low, high)
