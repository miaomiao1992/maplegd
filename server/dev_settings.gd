## An admin's dev-tool switches ([ServerDevTools]), kept on the character while it is online (never saved): rate
## multipliers for its kills, the drop-everything override, godmode, sure scrolls and the frozen pet fullness.
class_name DevSettings
extends RefCounted

## The switches the client may set, by name: their kind and limits.
const RATE_MAX: float = 1000.0
const RATES: Array[String] = ["exp_rate", "meso_rate", "drop_rate"]
const FLAGS: Array[String] = ["drop_all", "god_mode", "sure_scrolls", "freeze_pet"]

## EXP from kills, mesos dropped and item drop chances, multiplied.
var exp_rate: float = 1.0
var meso_rate: float = 1.0
var drop_rate: float = 1.0
## Killed mobs drop everything they can (quest items still only while needed).
var drop_all: bool = false
## No damage taken, no MP spent.
var god_mode: bool = false
## Every scroll succeeds.
var sure_scrolls: bool = false
## The summoned pet's fullness doesn't drop.
var freeze_pet: bool = false


func to_dictionary() -> Dictionary:
	var values: Dictionary = {}
	for key: String in RATES + FLAGS:
		values[key] = get(key)
	return values


## Takes the known switches of [param values]; rates are kept within 0 .. [constant RATE_MAX].
func apply(values: Dictionary) -> void:
	for key: String in RATES:
		if values.has(key):
			set(key, clampf(float(values[key]), 0.0, RATE_MAX))
	for key: String in FLAGS:
		if values.has(key):
			set(key, bool(values[key]))
