## The server's record of a character: its stats (the authoritative copy of what the client shows), inventory,
## EXP and mesos. There is no database yet: a character is made from the client's starting stats when it
## connects.
class_name ServerCharacter
extends RefCounted

## The most mesos a character may carry, and a storage hold (npcs.md "Storage" 8; the same 64-bit cap).
const MESO_CAP: int = 499_999_999_999

var id: int = 0
var stats: CharacterStats
## An admin's dev-tool switches ([ServerDevTools]; never saved).
var dev := DevSettings.new()
var inventory := Inventory.new()
## Running item cooldowns: item id (or shared group id) → when it ends (server ms).
var cooldowns: Dictionary[int, int] = { }
## Running skill cooldowns: skill id → when it ends (server ms).
var skill_cooldowns: Dictionary[int, int] = { }
## The NPC conversation going on, or null.
var conversation: NpcScript
## The quest records (the server's copy).
var quests := QuestRecords.new()
## Stacks sold to shops today (see [member buy_back_day]), newest last: {"entry": the inventory entry sold, "price":
## what it paid}.
var buy_back: Array[Dictionary] = []
## The UTC day [member buy_back] belongs to: it empties when the day ends (live, the user 2026-10-23).
var buy_back_day: int = 0
## The map the character is in, or was saved in (0: none yet; a loaded character starts there).
var map_id: int = 0
## The look that isn't equipment: {"skin": 0-3, "face": id, "hair": id} (empty for a character made without one).
var appearance: Dictionary = { }
## The NPC whose shop / storage is open (0 for none).
## Where the character is (the client reports it with each movement flush).
var x: int = 0
var y: int = 0
## The stance (move action) and foothold of its last reported movement.
var action: int = 0
var foothold: int = 0
var shop_npc: int = 0
var storage_npc: int = 0
## The character's storage ([method ServerStorage.make_storage]); the account's once accounts exist.
var storage: Dictionary = ServerStorage.make_storage()
## Maps to come back to, by purpose (e.g. "free_market": the map the character entered the Free Market from).
var saved_locations: Dictionary[String, int] = { }
## The buddy list and blacklist ([ServerBuddies]): "buddies" [{"id", "name", "group", "memo", "requested"}],
## "incoming" requests [{"id", "name"}], "capacity", "groups" (the saved order), "blacklist" [{"name", "memo"}],
## "invisible" (appear offline).
var social: Dictionary = { }
## The Mailbox's mail ([ServerMail] records), oldest first.
var mail: Array[Dictionary] = []
## When Recovery heals next (server ms).
var next_recovery_ms: int = 0
## Until when (server ms) Critical / Nimble Recovery can't heal again, by skill id.
var recovery_until_ms: Dictionary[int, int] = { }
## A Safety Charm was used for the last death (the revive restores HP and MP fully).
var charm_used: bool = false
## The chair the character sits on (0 for none or a map seat): its recoveryHP / recoveryMP add to the regen.
var chair_id: int = 0
## The effect item (501xxxx) shown on the character, 0 for none ([ServerEffectItems]).
var effect_item: int = 0
## When Portable Storage may be used again (unix ms; [ServerStorage]).
var portable_storage_ready: int = 0
## The map seat it sits on (-1 for none).
var seat_id: int = -1
## When it last attacked, took damage or used a skill (server ms): party EXP needs it within 10 s.
var last_active_ms: int = -1000000
## When Poison next drains HP (server ms).
var next_poison_ms: int = 0
## The key settings (a new character gets the classic defaults).
var key_settings: KeySettingsData = KeySettingsData.classic()
## When HP / MP regeneration was last granted (server ms), to refuse requests coming too fast.
var last_hp_regen_ms: int = -(1 << 30)
var last_mp_regen_ms: int = -(1 << 30)
## The summoned pet's Cash slot (0 for none; [ServerPets]), where its owner's client says it is, when it next
## gets hungrier and when it last answered a command (server ms). A pet goes away on logout.
var pet_slot: int = 0
var pet_x: int = 0
var pet_y: int = 0
var pet_action: int = 0
var pet_foothold: int = 0
var next_hunger_ms: int = 0
var last_pet_command_ms: int = -(1 << 30)
## When the bought items' expiry is next checked (server ms; [method ServerCashShop.tick]).
var next_expiry_check_ms: int = 0
## The Item Pouch toggle: pets pick up (pets.md "Item Pouch").
var item_pouch: bool = true


func _init(character_id: int, starting_stats: CharacterStats) -> void:
	id = character_id
	stats = starting_stats.duplicate(true)
	# Left at -1, HP and MP start full at the totals (equipment and passives) the first [method refresh_stats]
	# works out, once the starting equipment is worn (P4-14).
	stats.hp = starting_stats.hp
	stats.mp = starting_stats.mp


## What the database keeps of the character (Phase 5 step 3), as plain data: its stats, inventory, quest records,
## key settings, storage, saved locations, the day's buy-back list and the map to log back into ([param saved_map];
## the caller picks it, e.g. a map's forcedReturn). Temporary stats and timers aren't kept (CW drops buffs on logout).
func to_data(saved_map: int) -> Dictionary:
	return {
		"stats": stats.to_data(),
		"inventory": inventory.tabs.duplicate(true),
		"inventory_slots": inventory.slot_counts.duplicate(),
		"quests": {
			"started": quests.started.duplicate(),
			"completed": quests.completed.duplicate(),
			"ex": quests.ex.duplicate(),
		},
		"keys": key_settings.to_data(),
		"storage": storage.duplicate(true),
		"saved_locations": saved_locations.duplicate(),
		"social": social.duplicate(true),
		"buy_back": buy_back.duplicate(true),
		"mail": mail.duplicate(true),
		"buy_back_day": buy_back_day,
		"map_id": saved_map,
		"appearance": appearance.duplicate(),
		"item_pouch": item_pouch,
		"portable_storage_ready": portable_storage_ready,
		# The pet out comes back at the next login (the server re-summons it on every field entry; audit P56-13).
		"pet_slot": pet_slot,
	}


## A character [param character_id] made from [param data] ([method to_data]'s form).
static func from_data(character_id: int, data: Dictionary) -> ServerCharacter:
	var character := ServerCharacter.new(character_id, CharacterStats.from_data(data.get("stats", { })))
	for tab: Variant in data.get("inventory", { }):
		var slots: Dictionary = { }
		for slot: Variant in data["inventory"][tab]:
			slots[int(slot)] = data["inventory"][tab][slot]
		character.inventory.tabs[int(tab)] = slots
	for tab: Variant in data.get("inventory_slots", { }):
		character.inventory.slot_counts[int(tab)] = int(data["inventory_slots"][tab])
	var quest_data: Dictionary = data.get("quests", { })
	character.quests.started.assign(quest_data.get("started", { }))
	character.quests.completed.assign(quest_data.get("completed", { }))
	character.quests.ex.assign(quest_data.get("ex", { }))
	if data.has("keys"):
		character.key_settings = KeySettingsData.from_data(data["keys"])
	if data.has("storage"):
		character.storage = data["storage"]
	character.saved_locations.assign(data.get("saved_locations", { }))
	character.social = (data.get("social", { }) as Dictionary).duplicate(true)
	character.portable_storage_ready = int(data.get("portable_storage_ready", 0))
	character.buy_back.assign(data.get("buy_back", []))
	character.mail.assign(data.get("mail", []))
	character.buy_back_day = int(data.get("buy_back_day", 0))
	character.map_id = int(data.get("map_id", 0))
	character.appearance = data.get("appearance", { })
	character.item_pouch = bool(data.get("item_pouch", true))
	character.pet_slot = int(data.get("pet_slot", 0))
	return character


## What other players see of the character: its body, head, face and hair, then the worn items (a cash cover
## replacing the normal item in its slot), as [category, item id] pairs.
func get_look() -> Array:
	var skin: int = int(appearance.get("skin", 0))
	var look: Array = [
		["", AvatarLook.BODY_ID + skin],
		["", AvatarLook.HEAD_ID + skin],
		["Face", int(appearance.get("face", 20000))],
		["Hair", int(appearance.get("hair", 30000))],
	]
	var covers: Dictionary = inventory.tabs.get(ItemData.Tab.DECO, { })
	for tab: int in [ItemData.Tab.EQUIP, ItemData.Tab.DECO]:
		var slots: Dictionary = inventory.tabs.get(tab, { })
		for slot: Variant in slots:
			if int(slot) >= 0:
				continue
			if tab == ItemData.Tab.EQUIP and covers.has(int(slot) - EquipSlots.CASH_OFFSET):
				continue
			var item_id: int = int((slots[slot] as Array)[0])
			# The pet's equip is drawn on the pet ([method ServerPets.get_remote_info]).
			if EquipSlots.get_slot(item_id) == EquipSlots.PET_EQUIP:
				continue
			look.append(EquipSlots.look_entry(slots[slot]))
	return look


## The enter message's character block for the others in the map.
func get_user_info() -> Dictionary:
	return {
		"character_id": id,
		"name": stats.character_name,
		"level": stats.level,
		"job": stats.job,
		"gender": stats.gender,
		"look": get_look(),
		"x": x,
		"y": y,
		"action": action,
		"foothold": foothold,
		"seat": seat_id,
		"chair": chair_id,
		"temporary": get_remote_temporary_stats(),
		"pet": ServerPets.get_remote_info(self),
		"effect_item": effect_item,
		"rings": get_ring_values(),
	}


## The worn Chat / Label Rings' styles others draw ({"chatBalloon", "nameTag"}; 0 for none; audit P56-09).
func get_ring_values() -> Dictionary:
	return {
		"chatBalloon": AvatarLook.get_ring_value(inventory.tabs, "chatBalloon"),
		"nameTag": AvatarLook.get_ring_value(inventory.tabs, "nameTag"),
	}


## The temporary stats others see (stat → [n, reason]; remote-players.md 16).
func get_remote_temporary_stats() -> Dictionary:
	var shown: Dictionary = { }
	for stat: int in Packet.REMOTE_TEMPORARY_STATS:
		if stats.temporary.has_stat(stat):
			shown[stat] = [stats.temporary.get_n(stat), stats.temporary.get_reason(stat)]
	return shown


## Adds [param amount] EXP and raises the level for every full level's worth (the rest carries over; nothing
## past the cap). HP and MP refill on level up (assumed). Returns the names of the stats it changed.
func gain_exp(amount: int, table: ExpTableData) -> Array[String]:
	var changed: Array[String] = []
	# A GM's /toggleexp stops every EXP gain.
	if amount <= 0 or stats.level >= table.get_max_level() or dev.no_exp:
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
	# An admin's godmode takes nothing.
	if dev.god_mode:
		return []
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


## Gives (or, negative, takes) [param amount] mesos: false, and nothing changes, when the total would drop below 0
## or pass [constant MESO_CAP]. The caller sends the change.
func add_mesos(amount: int) -> bool:
	var total: int = stats.meso + amount
	if total < 0 or total > MESO_CAP:
		return false
	stats.meso = total
	return true


## Spends [param hp_cost] HP and [param mp_cost] MP (a skill's cost; never below 0).
func spend(hp_cost: int, mp_cost: int) -> void:
	stats.hp = maxi(stats.hp - maxi(hp_cost, 0), 0)
	# An admin's godmode spends no MP.
	if not dev.god_mode:
		stats.mp = maxi(stats.mp - maxi(mp_cost, 0), 0)


## The values of [param keys] (stat names), for a stat change message.
func get_stat_values(keys: Array[String]) -> Dictionary:
	var values: Dictionary = { }
	for key: String in keys:
		var value: Variant = stats.get(key)
		values[key] = value.duplicate() if value is Dictionary else value
	return values
