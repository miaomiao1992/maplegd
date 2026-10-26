## Server rules a world can switch, set once at start ([method apply_args] reads the server's command line; the
## in-process server used offline keeps the defaults here).
## [member randomize_hp_mp]: max HP / MP gains rolled in their ranges (CW: an AP into HP / MP, a warrior's 2nd-job
## grant); off, every roll takes the range's highest value (a rule private servers often use, e.g. a modified v83
## server). Turned off with [code]--no-hp-mp-random[/code].
class_name ServerRules
extends RefCounted

const NO_HP_MP_RANDOM_ARG: String = "--no-hp-mp-random"

static var randomize_hp_mp: bool = true


## Applies the rules named in [param arguments] (the user command-line arguments).
static func apply_args(arguments: PackedStringArray) -> void:
	if NO_HP_MP_RANDOM_ARG in arguments:
		randomize_hp_mp = false


## A max HP / MP gain in [param low] .. [param high]: rolled with [param random], or [param high] when the rule is
## off (or there is no generator).
static func roll_hp_mp(random: RandomNumberGenerator, low: int, high: int) -> int:
	if not randomize_hp_mp or random == null:
		return high
	return random.randi_range(low, high)
