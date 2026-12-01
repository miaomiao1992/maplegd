## The database's tables, shared by [SqliteStore] and [PostgresStore] (each turns a column kind into its own type).
## A character is a [code]characters[/code] row plus its rows in the character tables, an account an
## [code]accounts[/code] row plus its rows in the account tables ([CharacterRows] converts them). Column kinds:
## "serial" (the id primary key), "int" (64-bit), "text", "bool", "json" (a plain value: an item's own stats, a
## house), each NOT NULL with a default (0, '', false, NULL for json); a "?" suffix makes it nullable without one.
class_name StoreSchema
extends RefCounted

## The schema version this code writes. 1: characters and accounts kept their data in one "data" blob; 2: the tables
## below (an older store is upgraded on open).
const VERSION: int = 2

## The tables keyed by character_id, read and written with their character.
const CHARACTER_TABLES: Array[String] = [
	"character_skills",
	"character_sp",
	"character_profession_exp",
	"inventory_items",
	"inventory_slots",
	"storage_items",
	"quests",
	"quest_ex",
	"key_bindings",
	"quick_slots",
	"saved_locations",
	"buddies",
	"buddy_requests",
	"buddy_groups",
	"blacklist",
	"mail",
	"buy_back",
]
## The tables keyed by account_id, read and written with their account.
const ACCOUNT_TABLES: Array[String] = ["account_last_selected", "cash_locker", "cash_bought"]

## Table name → {"columns": [[name, kind], ...], "key": the primary key's columns (none with a serial id)}.
const TABLES: Dictionary[String, Dictionary] = {
	"meta": { "columns": [["key", "text"], ["value", "int"]], "key": ["key"] },
	"accounts": {
		"columns": [
			["id", "serial"],
			["name", "text"],
			["password_hash", "text"],
			["salt", "text"],
			["created_at", "int"],
			["gm", "bool"],
			["beta", "bool"],
			["maple_points", "int"],
			["last_world", "int?"],
			["journal_character", "int?"],
			["report_day", "int?"],
			["report_used", "int?"],
			# Anything else the server keeps on the account (a key no column holds yet).
			["extra", "json"],
		],
	},
	"account_last_selected": {
		"columns": [["account_id", "int"], ["world", "int"], ["character_id", "int"]],
		"key": ["account_id", "world"],
	},
	"cash_locker": {
		"columns": [
			["account_id", "int"],
			["position", "int"],
			["serial", "int"],
			["item_id", "int"],
			["sn", "int"],
			["count", "int"],
			["expire", "int"],
			["data", "json"],
		],
		"key": ["account_id", "position"],
	},
	"cash_bought": { "columns": [["account_id", "int"], ["sn", "int"], ["count", "int"]], "key": ["account_id", "sn"] },
	"characters": {
		"columns": [
			["id", "serial"],
			["account_id", "int"],
			["world", "int"],
			["name", "text"],
			["created_at", "int"],
			["level", "int"],
			["job", "int"],
			["map_id", "int"],
			# The spawn point (portal id) it logs back in at; NULL for the map's default.
			["spawn_portal", "int?"],
			["gender", "int"],
			["skin", "int?"],
			["face", "int?"],
			["hair", "int?"],
			["experience", "int"],
			["meso", "int"],
			["fame", "int"],
			["strength", "int"],
			["dexterity", "int"],
			["intelligence", "int"],
			["luck", "int"],
			["hp", "int"],
			["mp", "int"],
			["max_hp", "int"],
			["max_mp", "int"],
			["ap", "int"],
			["hp_mp_ap", "int"],
			["ap_max_hp", "int"],
			["ap_max_mp", "int"],
			["buy_back_day", "int"],
			["item_pouch", "bool"],
			["portable_storage_ready", "int"],
			["pet_slot", "int"],
			["storage_slots", "int"],
			["storage_mesos", "int"],
			# The key map presets: how many (a preset with no bindings has no rows), the active one, and whether the
			# controller map was saved (without it a character keeps the default pad bindings).
			["key_presets", "int"],
			["key_preset", "int"],
			["has_controller_keys", "bool"],
			["pet_hp_potion", "int"],
			["pet_mp_potion", "int"],
			["buddy_capacity", "int?"],
			["buddy_invisible", "bool"],
			["next_mail_id", "int?"],
			# Anything else the server keeps on the character (a key no column or table holds yet).
			["extra", "json"],
		],
	},
	"character_skills": {
		"columns": [["character_id", "int"], ["skill_id", "int"], ["level", "int"]],
		"key": ["character_id", "skill_id"],
	},
	## SP by job advancement (stats.sp).
	"character_sp": {
		"columns": [["character_id", "int"], ["book", "int"], ["points", "int"]],
		"key": ["character_id", "book"],
	},
	"character_profession_exp": {
		"columns": [["character_id", "int"], ["skill_id", "int"], ["exp", "int"]],
		"key": ["character_id", "skill_id"],
	},
	## Slot: 1-based, negative for worn equipment; data: the item's own stats (equipment, pets), NULL for none.
	"inventory_items": {
		"columns": [
			["character_id", "int"],
			["tab", "int"],
			["slot", "int"],
			["item_id", "int"],
			["quantity", "int"],
			["data", "json"],
		],
		"key": ["character_id", "tab", "slot"],
	},
	## Tabs with more slots than the starting 30.
	"inventory_slots": {
		"columns": [["character_id", "int"], ["tab", "int"], ["slots", "int"]],
		"key": ["character_id", "tab"],
	},
	"storage_items": {
		"columns": [
			["character_id", "int"],
			["tab", "int"],
			["position", "int"],
			["item_id", "int"],
			["quantity", "int"],
			["data", "json"],
		],
		"key": ["character_id", "tab", "position"],
	},
	## Progress: the started record's string (NULL when not started); completed_at: Unix seconds (NULL when not
	## completed). A repeatable quest can have both.
	"quests": {
		"columns": [["character_id", "int"], ["quest_id", "int"], ["progress", "text?"], ["completed_at", "int?"]],
		"key": ["character_id", "quest_id"],
	},
	"quest_ex": {
		"columns": [["character_id", "int"], ["quest_id", "int"], ["value", "text"]],
		"key": ["character_id", "quest_id"],
	},
	## Preset: the key map preset (0-based), -1 for the controller map; key: the scan code (or pad code).
	"key_bindings": {
		"columns": [["character_id", "int"], ["preset", "int"], ["key", "int"], ["type", "int"], ["action", "int"]],
		"key": ["character_id", "preset", "key"],
	},
	"quick_slots": {
		"columns": [["character_id", "int"], ["position", "int"], ["key", "int"]],
		"key": ["character_id", "position"],
	},
	"saved_locations": {
		"columns": [["character_id", "int"], ["purpose", "text"], ["map_id", "int"]],
		"key": ["character_id", "purpose"],
	},
	"buddies": {
		"columns": [
			["character_id", "int"],
			["position", "int"],
			["buddy_id", "int"],
			["name", "text"],
			["group_name", "text"],
			["memo", "text"],
			["requested", "bool"],
		],
		"key": ["character_id", "position"],
	},
	"buddy_requests": {
		"columns": [["character_id", "int"], ["position", "int"], ["requester_id", "int"], ["name", "text"]],
		"key": ["character_id", "position"],
	},
	"buddy_groups": {
		"columns": [["character_id", "int"], ["position", "int"], ["name", "text"]],
		"key": ["character_id", "position"],
	},
	"blacklist": {
		"columns": [["character_id", "int"], ["position", "int"], ["name", "text"], ["memo", "text"]],
		"key": ["character_id", "position"],
	},
	"mail": {
		"columns": [
			["character_id", "int"],
			["mail_id", "int"],
			["type", "int"],
			["sender", "text"],
			["title", "text"],
			["body", "text"],
			["received", "int"],
			["expires", "int"],
			["item_id", "int"],
			["count", "int"],
			["mesos", "int"],
			["exp", "int"],
			["stats", "json"],
		],
		"key": ["character_id", "mail_id"],
	},
	## The day's stacks sold to shops, oldest first.
	"buy_back": {
		"columns": [
			["character_id", "int"],
			["position", "int"],
			["item_id", "int"],
			["quantity", "int"],
			["data", "json"],
			["price", "int"],
		],
		"key": ["character_id", "position"],
	},
	"houses": { "columns": [["account_id", "int"], ["world", "int"], ["data", "json"]], "key": ["account_id", "world"] },
	"reports": {
		"columns": [
			["id", "serial"],
			["reporter_id", "int"],
			["reported", "text"],
			["reason", "int"],
			["created_at", "int"],
			["data", "json"],
		],
	},
}

## Indexes (the same SQL in both databases).
const INDEXES: Array[String] = [
	"CREATE UNIQUE INDEX IF NOT EXISTS accounts_name ON accounts (lower(name))",
	"CREATE UNIQUE INDEX IF NOT EXISTS characters_name ON characters (lower(name))",
	"CREATE INDEX IF NOT EXISTS characters_account ON characters (account_id, world)",
]


## [param table]'s columns as name → kind.
static func get_kinds(table: String) -> Dictionary[String, String]:
	var kinds: Dictionary[String, String] = { }
	for column: Array in TABLES[table]["columns"]:
		kinds[str(column[0])] = str(column[1])
	return kinds


## [param table]'s column names, in order.
static func get_columns(table: String) -> Array[String]:
	var names: Array[String] = []
	for column: Array in TABLES[table]["columns"]:
		names.append(str(column[0]))
	return names


## The tables with a serial id.
static func get_sequenced_tables() -> Array[String]:
	var tables: Array[String] = []
	for table: String in TABLES:
		if get_kinds(table).values().has("serial"):
			tables.append(table)
	return tables
