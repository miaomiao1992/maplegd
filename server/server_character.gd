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
## Running skill cooldowns: skill id → when it ends (server ms).
var skill_cooldowns: Dictionary[int, int] = {}
## The NPC conversation going on, or null.
var conversation: NpcScript
## The quest records (the server's copy).
var quests := QuestRecords.new()
## Stacks sold to shops today (see [member buy_back_day]), newest last: {"entry": the inventory entry sold, "price":
## what it paid}.
var buy_back: Array[Dictionary] = []
## The UTC day [member buy_back] belongs to: it empties when the day ends (live, the user 2026-10-23).
var buy_back_day: int = 0
## The NPC whose shop / storage is open (0 for none).
## Where the character is (the client reports it with each movement flush).
var x: int = 0
var y: int = 0
var shop_npc: int = 0
var storage_npc: int = 0
## The character's storage ([method ServerStorage.make_storage]); the account's once accounts exist.
var storage: Dictionary = ServerStorage.make_storage()
## Maps to come back to, by purpose (e.g. "free_market": the map the character entered the Free Market from).
var saved_locations: Dictionary[String, int] = {}
## A rolled Final Attack proc waiting for the triggering action to end: [due server ms, skill id, duration ms], or
## empty.
var pending_final_attack: Array = []
## When Recovery heals next (server ms).
var next_recovery_ms: int = 0
## Until when (server ms) Critical / Nimble Recovery can't heal again, by skill id.
var recovery_until_ms: Dictionary[int, int] = {}
## A Safety Charm was used for the last death (the revive restores HP and MP fully).
var charm_used: bool = false
## The chair the character sits on (0 for none or a map seat): its recoveryHP / recoveryMP add to the regen.
var chair_id: int = 0
## When Poison next drains HP (server ms).
var next_poison_ms: int = 0
## The key settings (a new character gets the classic defaults).
var key_settings: KeySettingsData = KeySettingsData.classic()
## When HP / MP regeneration was last granted (server ms), to refuse requests coming too fast.
var last_hp_regen_ms: int = -(1 << 30)
var last_mp_regen_ms: int = -(1 << 30)


func _init(character_id: int, starting_stats: CharacterStats) -> void:
	id = character_id
	stats = starting_stats.duplicate(true)
	# Left at -1, HP and MP start full at the totals (equipment and passives) the first [method refresh_stats]
	# works out, once the starting equipment is worn (P4-14).
	stats.hp = starting_stats.hp
	stats.mp = starting_stats.mp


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
		stats.hp = get_max_hp()
		stats.mp = get_max_mp()
		need = table.get_exp_to_next(stats.level)
	if stats.level >= table.get_max_level():
		stats.experience = 0
	for key: String in ["hp", "mp"]:
		if "level" in changed and key not in changed:
			changed.append(key)
	return changed


## Works out the stats' totals again from what the character wears, its level, skills and buffs
## ([method CharacterStats.compute_worn]).
func refresh_stats() -> void:
	stats.compute_worn(inventory.tabs)


## The max HP and MP the server caps at: the totals with equipment, passives and buffs, worked out afresh (a level
## or AP may have just raised the base).
func get_max_hp() -> int:
	refresh_stats()
	return stats.total_max_hp


func get_max_mp() -> int:
	refresh_stats()
	return stats.total_max_mp


## Takes [param amount] damage (HP never below 0). Under Magic Guard trunc(amount × n / 100) of it, at most the
## MP left, comes off MP instead (decomp/spec/buffs.md "Formulas"). Returns the stats it changed.
func take_damage(amount: int) -> Array[String]:
	amount = maxi(amount, 0)
	var guard: int = stats.temporary.get_n(TemporaryStats.MAGIC_GUARD)
	@warning_ignore("integer_division")
	var mp_loss: int = mini(amount * guard / 100, stats.mp) if guard > 0 else 0
	stats.hp = maxi(stats.hp - (amount - mp_loss), 0)
	stats.mp -= mp_loss
	var changed: Array[String] = ["hp"]
	if mp_loss > 0:
		changed.append("mp")
	return changed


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
