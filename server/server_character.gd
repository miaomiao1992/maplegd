## The server's record of a character: its stats (the authoritative copy of what the client shows), inventory,
## EXP and mesos. There is no database yet: a character is made from the client's starting stats when it
## connects.
class_name ServerCharacter
extends RefCounted

var id: int = 0
var stats: CharacterStats
var inventory := Inventory.new()
## Running item cooldowns: item id (or shared group id) → when it ends (server ms).
var cooldowns: Dictionary[int, int] = {}
## A Safety Charm was used for the last death (the revive restores HP and MP fully).
var charm_used: bool = false
## The key bindings (a new character gets the classic defaults; no presets yet).
var key_map: KeyMapData = KeyMapData.classic()
## When HP / MP regeneration was last granted (server ms), to refuse requests coming too fast.
var last_hp_regen_ms: int = -(1 << 30)
var last_mp_regen_ms: int = -(1 << 30)


func _init(character_id: int, starting_stats: CharacterStats) -> void:
	id = character_id
	stats = starting_stats.duplicate(true)
	stats.hp = stats.max_hp if starting_stats.hp < 0 else starting_stats.hp
	stats.mp = stats.max_mp if starting_stats.mp < 0 else starting_stats.mp


## Adds [param amount] EXP and raises the level for every full level's worth (the rest carries over; nothing
## past the cap). HP and MP refill on level up (assumed). Returns the names of the stats it changed.
func gain_exp(amount: int, table: ExpTableData) -> Array[String]:
	var changed: Array[String] = []
	if amount <= 0 or stats.level >= table.get_max_level():
		return changed
	stats.experience += amount
	changed.append("experience")
	var need: int = table.get_exp_to_next(stats.level)
	while need > 0 and stats.experience >= need:
		stats.experience -= need
		for key: String in CharacterGrowth.level_up(stats):
			if key not in changed:
				changed.append(key)
		stats.hp = stats.max_hp
		stats.mp = stats.max_mp
		need = table.get_exp_to_next(stats.level)
	if stats.level >= table.get_max_level():
		stats.experience = 0
	for key: String in ["hp", "mp"]:
		if "level" in changed and key not in changed:
			changed.append(key)
	return changed


## Takes [param amount] HP (never below 0); dying isn't handled yet.
func take_damage(amount: int) -> void:
	stats.hp = maxi(stats.hp - maxi(amount, 0), 0)


## Spends [param hp_cost] HP and [param mp_cost] MP (a skill's cost; never below 0).
func spend(hp_cost: int, mp_cost: int) -> void:
	stats.hp = maxi(stats.hp - maxi(hp_cost, 0), 0)
	stats.mp = maxi(stats.mp - maxi(mp_cost, 0), 0)


## The values of [param keys] (stat names), for a stat change message.
func get_stat_values(keys: Array[String]) -> Dictionary:
	var values: Dictionary = {}
	for key: String in keys:
		var value: Variant = stats.get(key)
		values[key] = value.duplicate() if value is Dictionary else value
	return values
