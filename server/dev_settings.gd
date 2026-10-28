## An admin's dev-tool switches ([ServerDevTools]), kept on the character while it is online (never saved): rate
## multipliers for its kills, the drop-everything override, godmode, sure scrolls, the frozen pet fullness and
## crafting anywhere or instantly.
class_name DevSettings
extends RefCounted

## The switches the client may set, by name: their kind and limits.
const RATE_MAX: float = 1000.0
const RATES: Array[String] = ["exp_rate", "meso_rate", "drop_rate"]
const FLAGS: Array[String] = ["drop_all", "god_mode", "sure_scrolls", "freeze_pet", "craft_anywhere", "instant_craft"]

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
## Crafting works away from the crafting tools (the user, 2026-10-28).
var craft_anywhere: bool = false
## Crafts finish at once, every item of the count, with no gauge, animation or craft sound (the user, 2026-10-28).
var instant_craft: bool = false
## Final stat values that replace the computed ones ([member CharacterStats.overrides]): name → value.
var stat_overrides: Dictionary = { }
## The attack speed every swing uses (0-12), -1 for the weapon's own.
## The swings' speed override ([constant WeaponAttack.SPEED_OVERRIDE_OFF] for none; saved as
## "attack_speed_override", so the old "attack_speed" key, where -1 meant none, is left behind).
var attack_speed: int = WeaponAttack.SPEED_OVERRIDE_OFF
## No EXP at all (/toggleexp).
var no_exp: bool = false
## How long a killed mob takes to come back on the admin's map (ms; every spawn point, bosses included, and the
## spawn check), -1 for the map's own timing.
var respawn_ms: int = -1
## The longest respawn override (an hour).
const RESPAWN_MAX_MS: int = 3600000


func to_dictionary() -> Dictionary:
	var values: Dictionary = { }
	for key: String in RATES + FLAGS:
		values[key] = get(key)
	values["stat_overrides"] = stat_overrides.duplicate()
	values["attack_speed_override"] = attack_speed
	values["respawn_ms"] = respawn_ms
	return values


## Takes the known switches of [param values]; rates are kept within 0 .. [constant RATE_MAX].
func apply(values: Dictionary) -> void:
	for key: String in RATES:
		if values.has(key):
			set(key, clampf(float(values[key]), 0.0, RATE_MAX))
	for key: String in FLAGS:
		if values.has(key):
			set(key, bool(values[key]))
	if values.has("stat_overrides") and values["stat_overrides"] is Dictionary:
		stat_overrides.clear()
		for key: Variant in values["stat_overrides"]:
			if str(key) in CharacterStats.OVERRIDABLE:
				stat_overrides[str(key)] = int(values["stat_overrides"][key])
	if values.has("attack_speed_override"):
		var speed: int = int(values["attack_speed_override"])
		attack_speed = (
			WeaponAttack.SPEED_OVERRIDE_OFF
			if speed < WeaponAttack.MIN_OVERRIDE_SPEED
			else mini(speed, WeaponAttack.MAX_OVERRIDE_SPEED)
		)
	if values.has("respawn_ms"):
		respawn_ms = clampi(int(values["respawn_ms"]), -1, RESPAWN_MAX_MS)
