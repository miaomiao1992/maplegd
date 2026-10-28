## Converts a character's data ([method ServerCharacter.to_data]) and an account's data to the rows of the
## [StoreSchema] tables and back. A table's rows leave out their owner's id (character_id / account_id): the store
## adds it. A key no column or table holds yet goes to the "extra" column, so nothing is lost before it gets one.
class_name CharacterRows
extends RefCounted

## The stats kept in characters columns of the same name (stats.character_name is the name column).
const STAT_COLUMNS: Array[String] = [
	"level",
	"job",
	"gender",
	"experience",
	"meso",
	"fame",
	"strength",
	"dexterity",
	"intelligence",
	"luck",
	"hp",
	"mp",
	"max_hp",
	"max_mp",
	"ap",
	"hp_mp_ap",
	"ap_max_hp",
	"ap_max_mp",
]
## Top-level character data kept in characters columns of the same name.
const CHARACTER_COLUMNS: Array[String] = ["map_id", "buy_back_day", "portable_storage_ready", "pet_slot"]
const APPEARANCE_KEYS: Array[String] = ["skin", "face", "hair"]
## The key map preset of the controller's bindings.
const CONTROLLER_PRESET: int = -1
## Account data kept in accounts columns: data key → column.
const ACCOUNT_COLUMNS: Dictionary[String, String] = {
	"last_world": "last_world",
	"journal_character": "journal_character",
	"report_day": "report_day",
	"report_used": "report_used",
}
const POINTS_KEY: String = "maple_points"
const LOCKER_KEY: String = "cash_locker"
const BOUGHT_KEY: String = "cash_bought"
const LAST_SELECTED_KEY: String = "last_selected"
## The account flags that are columns set in the database (never written from the data).
const ACCOUNT_FLAGS: Array[String] = ["gm", "beta"]


## [param data]'s rows: {"characters": the characters columns (not id, account_id, world, name, created_at), each
## character table: [rows]}.
static func from_character(data: Dictionary) -> Dictionary:
	var rest: Dictionary = data.duplicate(true)
	var extra: Dictionary = { }
	var main: Dictionary = { }
	var tables: Dictionary = { }
	for table: String in StoreSchema.CHARACTER_TABLES:
		tables[table] = []

	var stats: Dictionary = _pop(rest, "stats", { })
	# A missing stat keeps a new character's value (the columns always load).
	var defaults: Dictionary = CharacterStats.new().to_data()
	for key: String in STAT_COLUMNS:
		main[key] = int(_pop(stats, key, defaults.get(key, 0)))
	stats.erase("character_name")
	var skills: Dictionary = _pop(stats, "skills", { })
	for skill_id: Variant in skills:
		tables["character_skills"].append({ "skill_id": int(skill_id), "level": int(skills[skill_id]) })
	var sp: Dictionary = _pop(stats, "sp", { })
	for book: Variant in sp:
		tables["character_sp"].append({ "book": int(book), "points": int(sp[book]) })
	var profession_exp: Dictionary = _pop(stats, "profession_exp", { })
	for skill_id: Variant in profession_exp:
		tables["character_profession_exp"].append({ "skill_id": int(skill_id), "exp": int(profession_exp[skill_id]) })
	_keep_rest(extra, "stats", stats)

	for key: String in CHARACTER_COLUMNS:
		if rest.has(key):
			main[key] = int(rest[key])
			rest.erase(key)
	main["item_pouch"] = bool(_pop(rest, "item_pouch", true))
	var spawn: int = int(_pop(rest, "spawn_portal", -1))
	main["spawn_portal"] = null
	if spawn >= 0:
		main["spawn_portal"] = spawn
	var appearance: Dictionary = _pop(rest, "appearance", { })
	for key: String in APPEARANCE_KEYS:
		main[key] = _int_or_null(appearance, key)
		appearance.erase(key)
	_keep_rest(extra, "appearance", appearance)

	var inventory: Dictionary = _pop(rest, "inventory", { })
	for tab: Variant in inventory:
		for slot: Variant in inventory[tab]:
			var row: Dictionary = _entry_row(inventory[tab][slot])
			row["tab"] = int(tab)
			row["slot"] = int(slot)
			tables["inventory_items"].append(row)
	var slot_counts: Dictionary = _pop(rest, "inventory_slots", { })
	for tab: Variant in slot_counts:
		tables["inventory_slots"].append({ "tab": int(tab), "slots": int(slot_counts[tab]) })

	var storage: Dictionary = _pop(rest, "storage", { })
	main["storage_slots"] = int(_pop(storage, "slots", StorageRules.DEFAULT_SLOTS))
	main["storage_mesos"] = int(_pop(storage, "mesos", 0))
	var storage_items: Dictionary = _pop(storage, "items", { })
	for tab: Variant in storage_items:
		var entries: Array = storage_items[tab]
		for position: int in entries.size():
			var row: Dictionary = _entry_row(entries[position])
			row["tab"] = int(tab)
			row["position"] = position
			tables["storage_items"].append(row)
	_keep_rest(extra, "storage", storage)

	var quests: Dictionary = _pop(rest, "quests", { })
	var quest_rows: Dictionary = { }
	var started: Dictionary = _pop(quests, "started", { })
	for quest_id: Variant in started:
		quest_rows.get_or_add(int(quest_id), _quest_row(int(quest_id)))["progress"] = str(started[quest_id])
	var completed: Dictionary = _pop(quests, "completed", { })
	for quest_id: Variant in completed:
		quest_rows.get_or_add(int(quest_id), _quest_row(int(quest_id)))["completed_at"] = int(completed[quest_id])
	tables["quests"].assign(quest_rows.values())
	var ex: Dictionary = _pop(quests, "ex", { })
	for quest_id: Variant in ex:
		tables["quest_ex"].append({ "quest_id": int(quest_id), "value": str(ex[quest_id]) })
	_keep_rest(extra, "quests", quests)

	var keys: Dictionary = _pop(rest, "keys", { })
	var presets: Array = _pop(keys, "presets", [])
	main["key_presets"] = presets.size()
	for preset: int in presets.size():
		_add_bindings(tables["key_bindings"], preset, presets[preset])
	main["has_controller_keys"] = keys.has("controller")
	_add_bindings(tables["key_bindings"], CONTROLLER_PRESET, _pop(keys, "controller", { }))
	main["key_preset"] = int(_pop(keys, "active", 0))
	var quick_slot_keys: Array = _pop(keys, "quick_slot_keys", [])
	for position: int in quick_slot_keys.size():
		tables["quick_slots"].append({ "position": position, "key": int(quick_slot_keys[position]) })
	var potions: Array = _pop(keys, "pet_potions", [0, 0])
	main["pet_hp_potion"] = int(potions[0]) if potions.size() > 0 else 0
	main["pet_mp_potion"] = int(potions[1]) if potions.size() > 1 else 0
	_keep_rest(extra, "keys", keys)

	var locations: Dictionary = _pop(rest, "saved_locations", { })
	for purpose: Variant in locations:
		tables["saved_locations"].append({ "purpose": str(purpose), "map_id": int(locations[purpose]) })

	var social: Dictionary = _pop(rest, "social", { })
	main["buddy_capacity"] = _int_or_null(social, "capacity")
	social.erase("capacity")
	main["buddy_invisible"] = bool(_pop(social, "invisible", false))
	main["next_mail_id"] = _int_or_null(social, "next_mail_id")
	social.erase("next_mail_id")
	var buddies: Array = _pop(social, "buddies", [])
	for position: int in buddies.size():
		var buddy: Dictionary = buddies[position]
		tables["buddies"].append(
			{
				"position": position,
				"buddy_id": int(buddy.get("id", 0)),
				"name": str(buddy.get("name", "")),
				"group_name": str(buddy.get("group", "")),
				"memo": str(buddy.get("memo", "")),
				"requested": bool(buddy.get("requested", false)),
			},
		)
	var incoming: Array = _pop(social, "incoming", [])
	for position: int in incoming.size():
		var request: Dictionary = incoming[position]
		tables["buddy_requests"].append(
			{ "position": position, "requester_id": int(request.get("id", 0)), "name": str(request.get("name", "")) },
		)
	var groups: Array = _pop(social, "groups", [])
	for position: int in groups.size():
		tables["buddy_groups"].append({ "position": position, "name": str(groups[position]) })
	var blacklist: Array = _pop(social, "blacklist", [])
	for position: int in blacklist.size():
		var blocked: Dictionary = blacklist[position]
		tables["blacklist"].append(
			{ "position": position, "name": str(blocked.get("name", "")), "memo": str(blocked.get("memo", "")) },
		)
	_keep_rest(extra, "social", social)

	for mail: Dictionary in _pop(rest, "mail", []):
		tables["mail"].append(
			{
				"mail_id": int(mail.get("id", 0)),
				"type": int(mail.get("type", 0)),
				"sender": str(mail.get("sender", "")),
				"title": str(mail.get("title", "")),
				"body": str(mail.get("body", "")),
				"received": int(mail.get("received", 0)),
				"expires": int(mail.get("expires", 0)),
				"item_id": int(mail.get("item_id", 0)),
				"count": int(mail.get("count", 0)),
				"mesos": int(mail.get("mesos", 0)),
				"exp": int(mail.get("exp", 0)),
				"stats": mail.get("stats"),
			},
		)
	var buy_back: Array = _pop(rest, "buy_back", [])
	for position: int in buy_back.size():
		var sold: Dictionary = buy_back[position]
		var row: Dictionary = _entry_row(sold.get("entry", [0, 0]))
		row["position"] = position
		row["price"] = int(sold.get("price", 0))
		tables["buy_back"].append(row)

	extra.merge(rest)
	main["extra"] = _dictionary_or_null(extra)
	tables["characters"] = main
	return tables


## The character data ([method ServerCharacter.to_data]'s form) of the characters row [param main] (with its name)
## and [param tables] (each character table's rows, in key order).
static func to_character(main: Dictionary, tables: Dictionary) -> Dictionary:
	var extra: Dictionary = (main.get("extra") as Dictionary).duplicate(true) if main.get("extra") is Dictionary else { }
	var stats: Dictionary = _pop(extra, "stats", { })
	stats["character_name"] = str(main.get("name", ""))
	for key: String in STAT_COLUMNS:
		stats[key] = int(main.get(key, 0))
	var skills: Dictionary[int, int] = { }
	for row: Dictionary in tables.get("character_skills", []):
		skills[int(row["skill_id"])] = int(row["level"])
	stats["skills"] = skills
	var sp: Dictionary[int, int] = { }
	for row: Dictionary in tables.get("character_sp", []):
		sp[int(row["book"])] = int(row["points"])
	stats["sp"] = sp
	var profession_exp: Dictionary[int, int] = { }
	for row: Dictionary in tables.get("character_profession_exp", []):
		profession_exp[int(row["skill_id"])] = int(row["exp"])
	stats["profession_exp"] = profession_exp

	var inventory: Dictionary = { }
	for tab: int in ItemData.Tab.values():
		inventory[tab] = { }
	for row: Dictionary in tables.get("inventory_items", []):
		(inventory.get_or_add(int(row["tab"]), { }) as Dictionary)[int(row["slot"])] = _row_entry(row)
	var slot_counts: Dictionary = { }
	for row: Dictionary in tables.get("inventory_slots", []):
		slot_counts[int(row["tab"])] = int(row["slots"])

	var storage: Dictionary = _pop(extra, "storage", { })
	storage["slots"] = int(main.get("storage_slots", StorageRules.DEFAULT_SLOTS))
	storage["mesos"] = int(main.get("storage_mesos", 0))
	var storage_items: Dictionary = { }
	for row: Dictionary in tables.get("storage_items", []):
		(storage_items.get_or_add(int(row["tab"]), []) as Array).append(_row_entry(row))
	storage["items"] = storage_items

	var quests: Dictionary = _pop(extra, "quests", { })
	var started: Dictionary = { }
	var completed: Dictionary = { }
	for row: Dictionary in tables.get("quests", []):
		if row.get("progress") != null:
			started[int(row["quest_id"])] = str(row["progress"])
		if row.get("completed_at") != null:
			completed[int(row["quest_id"])] = int(row["completed_at"])
	var ex: Dictionary = { }
	for row: Dictionary in tables.get("quest_ex", []):
		ex[int(row["quest_id"])] = str(row["value"])
	quests.merge({ "started": started, "completed": completed, "ex": ex }, true)

	var keys: Dictionary = _pop(extra, "keys", { })
	var presets: Array = []
	for preset: int in int(main.get("key_presets", 0)):
		presets.append({ })
	var controller: Dictionary = { }
	for row: Dictionary in tables.get("key_bindings", []):
		var preset: int = int(row["preset"])
		var binding: Array = [int(row["type"]), int(row["action"])]
		if preset == CONTROLLER_PRESET:
			controller[int(row["key"])] = binding
		elif preset >= 0 and preset < presets.size():
			presets[preset][int(row["key"])] = binding
	keys["presets"] = presets
	keys["active"] = int(main.get("key_preset", 0))
	var quick_slot_keys: Array = []
	for row: Dictionary in tables.get("quick_slots", []):
		quick_slot_keys.append(int(row["key"]))
	keys["quick_slot_keys"] = quick_slot_keys
	keys["pet_potions"] = [int(main.get("pet_hp_potion", 0)), int(main.get("pet_mp_potion", 0))]
	if bool(main.get("has_controller_keys", false)):
		keys["controller"] = controller

	var locations: Dictionary = { }
	for row: Dictionary in tables.get("saved_locations", []):
		locations[str(row["purpose"])] = int(row["map_id"])

	var social: Dictionary = _pop(extra, "social", { })
	var ensured: bool = main.get("buddy_capacity") != null
	if ensured:
		social["capacity"] = int(main["buddy_capacity"])
		social["invisible"] = bool(main.get("buddy_invisible", false))
	if main.get("next_mail_id") != null:
		social["next_mail_id"] = int(main["next_mail_id"])
	var lists: Dictionary = { "buddies": [], "incoming": [], "groups": [], "blacklist": [] }
	for row: Dictionary in tables.get("buddies", []):
		lists["buddies"].append(
			{
				"id": int(row["buddy_id"]),
				"name": str(row["name"]),
				"group": str(row["group_name"]),
				"memo": str(row["memo"]),
				"requested": bool(row["requested"]),
			},
		)
	for row: Dictionary in tables.get("buddy_requests", []):
		lists["incoming"].append({ "id": int(row["requester_id"]), "name": str(row["name"]) })
	for row: Dictionary in tables.get("buddy_groups", []):
		lists["groups"].append(str(row["name"]))
	for row: Dictionary in tables.get("blacklist", []):
		lists["blacklist"].append({ "name": str(row["name"]), "memo": str(row["memo"]) })
	for key: String in lists:
		if ensured or not (lists[key] as Array).is_empty():
			social[key] = lists[key]

	var mail: Array = []
	for row: Dictionary in tables.get("mail", []):
		var record: Dictionary = {
			"id": int(row["mail_id"]),
			"type": int(row["type"]),
			"sender": str(row["sender"]),
			"title": str(row["title"]),
			"body": str(row["body"]),
			"received": int(row["received"]),
			"expires": int(row["expires"]),
			"item_id": int(row["item_id"]),
			"count": int(row["count"]),
			"mesos": int(row["mesos"]),
			"exp": int(row["exp"]),
		}
		if row.get("stats") != null:
			record["stats"] = row["stats"]
		mail.append(record)
	var buy_back: Array = []
	for row: Dictionary in tables.get("buy_back", []):
		buy_back.append({ "entry": _row_entry(row), "price": int(row["price"]) })

	var appearance: Dictionary = _pop(extra, "appearance", { })
	for key: String in APPEARANCE_KEYS:
		if main.get(key) != null:
			appearance[key] = int(main[key])

	var data: Dictionary = extra
	data.merge(
		{
			"stats": stats,
			"inventory": inventory,
			"inventory_slots": slot_counts,
			"quests": quests,
			"keys": keys,
			"storage": storage,
			"saved_locations": locations,
			"social": social,
			"buy_back": buy_back,
			"mail": mail,
			"appearance": appearance,
			"item_pouch": bool(main.get("item_pouch", true)),
		},
		true,
	)
	for key: String in CHARACTER_COLUMNS:
		data[key] = int(main.get(key, 0))
	data["spawn_portal"] = int(main["spawn_portal"]) if main.get("spawn_portal") != null else -1
	return data


## An account's [param data]'s rows: {"accounts": the accounts columns (not id, name, password_hash, salt,
## created_at, gm, beta), each account table: [rows]}.
static func from_account(data: Dictionary) -> Dictionary:
	var rest: Dictionary = data.duplicate(true)
	for flag: String in ACCOUNT_FLAGS:
		rest.erase(flag)
	var main: Dictionary = { }
	var tables: Dictionary = { }
	for table: String in StoreSchema.ACCOUNT_TABLES:
		tables[table] = []
	main["maple_points"] = int(_pop(rest, POINTS_KEY, 0))
	for key: String in ACCOUNT_COLUMNS:
		main[ACCOUNT_COLUMNS[key]] = _int_or_null(rest, key)
		rest.erase(key)
	var last_selected: Dictionary = _pop(rest, LAST_SELECTED_KEY, { })
	for world: Variant in last_selected:
		tables["account_last_selected"].append({ "world": int(world), "character_id": int(last_selected[world]) })
	var locker: Array = _pop(rest, LOCKER_KEY, [])
	for position: int in locker.size():
		var record: Dictionary = locker[position]
		tables["cash_locker"].append(
			{
				"position": position,
				"serial": int(record.get("serial", 0)),
				"item_id": int(record.get("item_id", 0)),
				"sn": int(record.get("sn", 0)),
				"count": int(record.get("count", 0)),
				"expire": int(record.get("expire", 0)),
				"data": record.get("data"),
			},
		)
	var bought: Dictionary = _pop(rest, BOUGHT_KEY, { })
	for sn: Variant in bought:
		tables["cash_bought"].append({ "sn": int(sn), "count": int(bought[sn]) })
	main["extra"] = _dictionary_or_null(rest)
	tables["accounts"] = main
	return tables


## The account data of the accounts row [param main] (gm and beta included) and [param tables].
static func to_account(main: Dictionary, tables: Dictionary) -> Dictionary:
	var data: Dictionary = (main.get("extra") as Dictionary).duplicate(true) if main.get("extra") is Dictionary else { }
	data[POINTS_KEY] = int(main.get("maple_points", 0))
	for key: String in ACCOUNT_COLUMNS:
		if main.get(ACCOUNT_COLUMNS[key]) != null:
			data[key] = int(main[ACCOUNT_COLUMNS[key]])
	var last_selected: Dictionary = { }
	for row: Dictionary in tables.get("account_last_selected", []):
		last_selected[int(row["world"])] = int(row["character_id"])
	data[LAST_SELECTED_KEY] = last_selected
	var locker: Array = []
	for row: Dictionary in tables.get("cash_locker", []):
		var record: Dictionary = {
			"serial": int(row["serial"]),
			"item_id": int(row["item_id"]),
			"sn": int(row["sn"]),
			"count": int(row["count"]),
			"expire": int(row["expire"]),
		}
		if row.get("data") != null:
			record["data"] = row["data"]
		locker.append(record)
	data[LOCKER_KEY] = locker
	var bought: Dictionary = { }
	for row: Dictionary in tables.get("cash_bought", []):
		bought[str(row["sn"])] = int(row["count"])
	data[BOUGHT_KEY] = bought
	for flag: String in ACCOUNT_FLAGS:
		data[flag] = bool(main.get(flag, false))
	return data


## An item entry's row: [item id, count] or [item id, 1, its own stats].
static func _entry_row(entry: Array) -> Dictionary:
	return {
		"item_id": int(entry[0]) if entry.size() > 0 else 0,
		"quantity": int(entry[1]) if entry.size() > 1 else 0,
		"data": entry[2] if entry.size() > 2 else null,
	}


static func _row_entry(row: Dictionary) -> Array:
	var entry: Array = [int(row["item_id"]), int(row["quantity"])]
	if row.get("data") != null:
		entry.append(row["data"])
	return entry


static func _quest_row(quest_id: int) -> Dictionary:
	return { "quest_id": quest_id, "progress": null, "completed_at": null }


static func _add_bindings(rows: Array, preset: int, bindings: Dictionary) -> void:
	for key: Variant in bindings:
		var binding: Array = bindings[key]
		rows.append(
			{
				"preset": preset,
				"key": int(key),
				"type": int(binding[0]) if binding.size() > 0 else 0,
				"action": int(binding[1]) if binding.size() > 1 else 0,
			},
		)


## Removes [param key] from [param from] and returns its value ([param default] when absent).
static func _pop(from: Dictionary, key: String, default: Variant) -> Variant:
	var value: Variant = from.get(key, default)
	from.erase(key)
	return value


## Keeps what's left of the [param key] part in [param extra] (keys no column or table holds).
static func _keep_rest(extra: Dictionary, key: String, rest: Dictionary) -> void:
	if not rest.is_empty():
		extra[key] = rest


## [param from]'s [param key] as an int, or null when absent (a nullable column).
static func _int_or_null(from: Dictionary, key: String) -> Variant:
	if not from.has(key):
		return null
	return int(from[key])


static func _dictionary_or_null(value: Dictionary) -> Variant:
	if value.is_empty():
		return null
	return value
