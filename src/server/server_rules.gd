## Server rules a world can switch, read once at start from [constant RULES_FILE] (the project's
## server_rules.cfg) by [method load_file]; a missing file or key keeps the defaults here.
## [member randomize_hp_mp] ([code][hp_mp] randomize[/code]): max HP / MP gains rolled in their ranges (CW: an AP
## into HP / MP, a warrior's 2nd-job grant); off, every roll takes the range's highest value (a rule private servers
## often use, e.g. a modified v83 server).
## [br][member worlds] ([code][worlds] enabled[/code]): the ids of the worlds the dedicated server runs, in the world
## list's order (80 Windia, 81 Zenith; Windia alone by default). [member world_channels] ([code][worlds]
## channels[/code]): a world id → its channel count, over [constant WorldServer.WORLD_CHANNELS].
## [br][member crate_date] ([code][crates] date[/code]): the date the Mystery Fashion Crates are stocked for
## ("YYYY-MM-DD"), since Nexon swaps the plain crate's 50 pieces every two weeks ([Crates]). Empty, the default,
## takes each crate's newest list.
class_name ServerRules
extends RefCounted

const RULES_FILE: String = "res://server_rules.cfg"

static var randomize_hp_mp: bool = true
static var worlds: Array[int] = [WorldServer.DEFAULT_ID]
static var world_channels: Dictionary[int, int] = { }
static var crate_date: String = ""
static var _loaded: bool = false


## Reads [param path] once (later calls do nothing); unknown or missing values keep their defaults.
static func load_file(path: String = RULES_FILE) -> void:
	if _loaded:
		return
	_loaded = true
	var file := ConfigFile.new()
	if file.load(path) == OK:
		randomize_hp_mp = bool(file.get_value("hp_mp", "randomize", randomize_hp_mp))
		var enabled: Variant = file.get_value("worlds", "enabled", worlds)
		if enabled is Array and not (enabled as Array).is_empty():
			worlds = []
			for world_id: Variant in enabled:
				if int(world_id) not in worlds:
					worlds.append(int(world_id))
		var counts: Variant = file.get_value("worlds", "channels", { })
		if counts is Dictionary:
			for world_id: Variant in counts:
				world_channels[int(world_id)] = maxi(int(counts[world_id]), 1)
		crate_date = str(file.get_value("crates", "date", crate_date))
	# The crate lists are shared rules, so the date reaches them rather than being read where they are opened.
	Crates.set_date(crate_date)


## A max HP / MP gain in [param low] .. [param high]: rolled with [param random], or [param high] when the rule is
## off (or there is no generator).
static func roll_hp_mp(random: RandomNumberGenerator, low: int, high: int) -> int:
	if not randomize_hp_mp or random == null:
		return high
	return random.randi_range(low, high)
