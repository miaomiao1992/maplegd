## SqliteStore (server/storage/sqlite_store.gd on TableStore and the StoreSchema tables): accounts with their own GM
## column, characters split into their tables and read back unchanged, houses, reports, and the upgrade of a
## version 1 file (one data blob per account and character). Runs against a temporary file under user://gut_tmp/server/.
extends "res://test/fixtures/cw_test.gd"

const TMP_DIR: String = "user://gut_tmp/server"
const DB_PATH: String = "user://gut_tmp/server/store.db"
## Version 1's tables (before the split).
const V1_SCHEMA: Array[String] = [
	"CREATE TABLE meta (key TEXT PRIMARY KEY, value INTEGER)",
	"CREATE TABLE accounts (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL UNIQUE COLLATE NOCASE,"
	+ " password_hash TEXT NOT NULL, salt TEXT NOT NULL, created_at INTEGER NOT NULL, data BLOB,"
	+ " gm INTEGER NOT NULL DEFAULT 0, beta INTEGER NOT NULL DEFAULT 0)",
	"CREATE TABLE characters (id INTEGER PRIMARY KEY AUTOINCREMENT, account_id INTEGER NOT NULL,"
	+ " world INTEGER NOT NULL, name TEXT NOT NULL UNIQUE COLLATE NOCASE, level INTEGER NOT NULL DEFAULT 1,"
	+ " job INTEGER NOT NULL DEFAULT 0, map_id INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL, data BLOB)",
	"INSERT INTO meta (key, value) VALUES ('schema_version', 1)",
]

var store: SqliteStore


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	DirAccess.remove_absolute(DB_PATH)
	store = SqliteStore.new()
	assert_true(store.open(DB_PATH), "the store opens")


func after_each() -> void:
	store.close()
	DirAccess.remove_absolute(DB_PATH)


func after_all() -> void:
	DirAccess.remove_absolute(TMP_DIR)


## A character with something in every table.
func make_character(level: int = 30, job: int = 110) -> ServerCharacter:
	var stats := CharacterStats.new()
	stats.character_name = "Hero"
	stats.level = level
	stats.job = job
	stats.meso = 123_456_789_012
	stats.experience = 4567
	stats.hp = 300
	stats.mp = -1
	stats.skills.assign({ 1001004: 20, 1100000: 3 })
	stats.sp.assign({ 1: 2, 2: 5 })
	stats.profession_exp.assign({ 92000000: 40 })
	var character := ServerCharacter.new(7, stats)
	character.inventory.tabs[ItemData.Tab.EQUIP] = {
		-11: [1302000, 1, { "PAD": 17, "tuc": 7 }],
		3: [1040002, 1, { "PDD": 3 }],
	}
	character.inventory.tabs[ItemData.Tab.USE] = { 1: [2000000, 100], 5: [2000001, 3] }
	character.inventory.slot_counts[ItemData.Tab.ETC] = 40
	character.quests.started.assign({ 1000: "", 2001: "003001" })
	character.quests.completed.assign({ 2001: 1700000000, 1500: 1690000000 })
	character.quests.ex.assign({ 7000: "a=1;b=2" })
	character.key_settings = KeySettingsData.classic()
	character.key_settings.active = 1
	character.key_settings.pet_potions.assign([2000000, 2000001])
	character.storage = {
		"slots": 8,
		"mesos": 500,
		"items": { ItemData.Tab.USE: [[2000002, 7]], ItemData.Tab.EQUIP: [[1302001, 1, { "PAD": 20 }]] },
	}
	character.saved_locations.assign({ "free_market": 100000000 })
	character.social = {
		"buddies": [{ "id": 9, "name": "Pal", "group": "Default", "memo": "hi", "requested": false }],
		"incoming": [{ "id": 10, "name": "Asker" }],
		"capacity": 20,
		"groups": ["Default", "Party"],
		"blacklist": [{ "name": "Rude", "memo": "spam" }],
		"invisible": true,
		"next_mail_id": 3,
	}
	character.mail.assign(
		[
			{
				"id": 1,
				"type": 1,
				"sender": "GM",
				"title": "Gift",
				"body": "For you",
				"received": 1700000000,
				"expires": 1702592000,
				"item_id": 1302000,
				"count": 1,
				"mesos": 0,
				"exp": 0,
				"stats": { "PAD": 18 },
			},
			{
				"id": 2,
				"type": 2,
				"sender": "GM",
				"title": "Mesos",
				"body": "",
				"received": 1700000001,
				"expires": 1702592001,
				"item_id": 0,
				"count": 0,
				"mesos": 1000,
				"exp": 0,
			},
		],
	)
	character.buy_back.assign(
		[{ "entry": [2000000, 5], "price": 25 }, { "entry": [1302000, 1, { "PAD": 15 }], "price": 1 }]
	)
	character.buy_back_day = 19700
	character.appearance = { "skin": 1, "face": 20000, "hair": 30030 }
	character.item_pouch = false
	character.portable_storage_ready = 1_700_000_000_000
	character.pet_slot = 2
	return character


## Counts the rows of [param table] through the SQLite extension itself.
func count_rows(table: String) -> int:
	return int(run_raw(["SELECT COUNT(*) AS n FROM %s" % table])[0]["n"])


## Runs [param statements] on the file directly (the store closed meanwhile); the last one's rows.
func run_raw(statements: Array, bindings: Array = []) -> Array:
	store.close()
	var db: Object = ClassDB.instantiate("SQLite")
	db.set("path", ProjectSettings.globalize_path(DB_PATH))
	db.set("verbosity_level", 0)
	db.call("open_db")
	for statement: String in statements:
		db.call("query_with_bindings", statement, bindings if statement.contains("?") else [])
	var rows: Array = (db.get("query_result") as Array).duplicate()
	db.call("close_db")
	store.open(DB_PATH)
	return rows


func test_is_a_character_store() -> void:
	assert_true(store is CharacterStore)


func test_create_and_find_accounts() -> void:
	var account_id: int = store.create_account("Alice", "hash", "salt")
	assert_eq(account_id, 1)
	assert_eq(store.create_account("alice", "other", "salt"), 0, "names are unique in any case")
	var account: Dictionary = store.find_account("ALICE")
	assert_eq([account["id"], account["name"], account["password_hash"], account["salt"]], [1, "Alice", "hash", "salt"])
	assert_eq(account["data"]["gm"], false)
	assert_eq(account["data"]["beta"], false)
	assert_eq(store.get_account(account_id), account)
	assert_eq(store.get_account(99), { })
	assert_eq(store.find_account("Bob"), { })
	assert_eq(store.create_account("Bob", "h", "s"), 2)


func test_account_data_round_trip() -> void:
	var account_id: int = store.create_account("Alice", "hash", "salt")
	var data: Dictionary = {
		"maple_points": 500,
		"last_world": 0,
		"last_selected": { 0: 3, 1: 8 },
		"journal_character": 3,
		"report_day": 19700,
		"report_used": 2,
		"cash_locker": [
			{
				"serial": 99_000_000_001,
				"item_id": 5000000,
				"sn": 60000001,
				"count": 1,
				"expire": 0,
				"data": { "name": "Kitty" },
			},
			{ "serial": 99_000_000_002, "item_id": 5010000, "sn": 60000002, "count": 1, "expire": 1700000000000 },
		],
		"cash_bought": { "60000001": 1 },
		"future_key": { "slots": 8 },
	}
	assert_true(store.save_account(account_id, data))
	var expected: Dictionary = data.duplicate(true)
	expected["gm"] = false
	expected["beta"] = false
	assert_eq(store.get_account(account_id)["data"], expected)
	assert_eq(count_rows("cash_locker"), 2, "the locker has its own rows")
	assert_true(store.save_account(account_id, { "maple_points": 1 }))
	assert_eq(count_rows("cash_locker"), 0, "a save rewrites the rows")
	assert_eq(store.get_account(account_id)["data"]["maple_points"], 1)


## The GM flag is its own column: a save never writes or undoes it.
func test_gm_flag_is_its_own_column() -> void:
	var account_id: int = store.create_account("Alice", "hash", "salt")
	store.save_account(account_id, { "gm": true })
	assert_false(store.get_account(account_id)["data"]["gm"], "a save can't grant GM")
	assert_true(store.set_account_gm(account_id, true))
	assert_true(store.get_account(account_id)["data"]["gm"])
	store.save_account(account_id, { "gm": false, "maple_points": 1 })
	assert_true(store.find_account("alice")["data"]["gm"], "a save can't take GM away")
	store.set_account_gm(account_id, false)
	assert_false(store.get_account(account_id)["data"]["gm"])


func test_character_round_trip() -> void:
	var data: Dictionary = make_character().to_data(10002000)
	data["future_key"] = Vector2i(10, -20)
	var character_id: int = store.create_character(3, 0, "Hero", data)
	assert_eq(character_id, 1)
	assert_eq(store.create_character(4, 0, "HERO", data), 0, "names are unique in any case")
	var record: Dictionary = store.find_character("hero")
	assert_eq(
		[record["id"], record["account_id"], record["world"], record["name"], record["level"], record["job"]],
		[1, 3, 0, "Hero", 30, 110],
	)
	assert_eq(record["map_id"], 10002000)
	assert_eq(record["data"], data)
	assert_typeof(record["data"]["future_key"], TYPE_VECTOR2I, "an unknown key keeps its plain value")
	assert_eq(store.get_character(character_id), record)
	assert_eq(
		ServerCharacter.from_data(1, record["data"]).to_data(10002000),
		ServerCharacter.from_data(1, data).to_data(10002000),
		"the loaded character is the same",
	)
	assert_eq(count_rows("inventory_items"), 4, "the items have their own rows")
	assert_eq(store.get_character(42), { })
	assert_eq(store.find_character("Nobody"), { })


func test_new_character_round_trip() -> void:
	var data: Dictionary = ServerCharacter.new(0, CharacterStats.new()).to_data(10000)
	var character_id: int = store.create_character(1, 0, "Fresh", data)
	var loaded: Dictionary = store.get_character(character_id)["data"]
	data["stats"]["character_name"] = "Fresh"
	assert_eq(loaded, data)


func test_listing_defaults_without_stats() -> void:
	var character_id: int = store.create_character(1, 0, "Blank", { })
	var record: Dictionary = store.get_character(character_id)
	assert_eq([record["level"], record["job"], record["map_id"]], [1, 0, 0])
	assert_eq(record["data"]["stats"]["strength"], CharacterStats.new().strength, "a missing stat keeps its default")


func test_list_characters_by_account_and_world_oldest_first() -> void:
	store.create_character(1, 0, "First", { })
	store.create_character(2, 0, "Other", { })
	store.create_character(1, 1, "Elsewhere", { })
	store.create_character(1, 0, "Second", { })
	var names: Array = store.list_characters(1, 0).map(
		func(record: Dictionary) -> String:
			return record["name"],
	)
	assert_eq(names, ["First", "Second"])
	assert_eq(store.list_characters(1, 1).size(), 1)
	assert_eq(store.list_characters(9, 0), [])


func test_save_character_rewrites_its_rows() -> void:
	var character_id: int = store.create_character(1, 0, "Hero", make_character(1, 0).to_data(1))
	var other_id: int = store.create_character(1, 0, "Other", make_character().to_data(1))
	var character: ServerCharacter = make_character(31, 111)
	character.inventory.tabs[ItemData.Tab.USE].erase(5)
	character.quests.completed.erase(1500)
	var data: Dictionary = character.to_data(10002000)
	assert_true(store.save_character(character_id, data))
	var record: Dictionary = store.get_character(character_id)
	assert_eq([record["level"], record["job"], record["map_id"]], [31, 111, 10002000])
	assert_eq(record["data"], data)
	assert_eq(record["name"], "Hero")
	assert_eq(
		store.get_character(other_id)["data"]["quests"]["completed"].size(),
		2,
		"another character keeps its rows",
	)


func test_delete_character() -> void:
	var character_id: int = store.create_character(1, 0, "Hero", make_character().to_data(1))
	assert_true(store.delete_character(character_id))
	assert_eq(store.get_character(character_id), { })
	assert_eq(count_rows("inventory_items"), 0, "its rows go too")
	assert_eq(store.create_character(1, 0, "Hero", { }), 2, "the name is free again")


func test_houses_per_account_and_world() -> void:
	assert_true(store.save_house(1, 0, { "owner": 1, "furniture": [[1, 2]] }))
	store.save_house(2, 0, { "owner": 2 })
	store.save_house(1, 1, { "owner": 1, "world": 1 })
	assert_eq(store.list_houses(0).size(), 2)
	store.save_house(1, 0, { "owner": 1, "furniture": [] })
	var houses: Array[Dictionary] = store.list_houses(0)
	assert_eq(houses.size(), 2, "replaced, not added")
	assert_true(houses.has({ "owner": 1, "furniture": [] }))
	assert_true(store.save_house(1, 0, { }), "an empty house removes it")
	assert_eq(store.list_houses(0), [{ "owner": 2 }])
	assert_eq(store.list_houses(1), [{ "owner": 1, "world": 1 }])
	assert_eq(store.list_houses(5), [])


func test_reports_are_kept() -> void:
	var report: Dictionary = {
		"reporter_id": 1,
		"reporter": "Hero",
		"reported": "Rude",
		"reason": 3,
		"details": "spam",
		"records": [{ "sender": "Rude", "text": "buy", "kind": 0 }],
		"channel": 0,
		"map_id": 10001000,
	}
	assert_true(store.save_report(report))
	assert_true(store.save_report({ }))
	assert_eq(count_rows("reports"), 2)


func test_data_survives_reopening() -> void:
	var account_id: int = store.create_account("Alice", "hash", "salt")
	store.set_account_gm(account_id, true)
	store.create_character(account_id, 0, "Hero", make_character(5).to_data(1))
	store.close()
	var reopened := SqliteStore.new()
	assert_true(reopened.open(DB_PATH))
	assert_true(reopened.find_account("Alice")["data"]["gm"])
	assert_eq(reopened.find_character("Hero")["level"], 5)
	reopened.close()


## A version 1 file: each account's and character's blob becomes its rows, and the blob columns go.
func test_upgrades_version_1_blobs() -> void:
	store.close()
	DirAccess.remove_absolute(DB_PATH)
	var character_data: Dictionary = make_character().to_data(10002000)
	var account_data: Dictionary = { "maple_points": 900, "last_selected": { 0: 1 }, "gm": true }
	var db: Object = ClassDB.instantiate("SQLite")
	db.set("path", ProjectSettings.globalize_path(DB_PATH))
	db.set("verbosity_level", 0)
	db.call("open_db")
	for statement: String in V1_SCHEMA:
		db.call("query", statement)
	db.call(
		"query_with_bindings",
		"INSERT INTO accounts (name, password_hash, salt, created_at, data) VALUES ('Alice', 'h', 's', 1, ?)",
		[MessageCodec.encode(account_data)],
	)
	db.call(
		"query_with_bindings",
		"INSERT INTO characters (account_id, world, name, level, job, map_id, created_at, data)"
		+ " VALUES (1, 0, 'Hero', 30, 110, 10002000, 1, ?)",
		[MessageCodec.encode(character_data)],
	)
	db.call("close_db")
	assert_true(store.open(DB_PATH), "the version 1 file opens")
	var account: Dictionary = store.find_account("alice")
	assert_eq(account["data"]["maple_points"], 900)
	assert_eq(account["data"]["last_selected"], { 0: 1 })
	assert_true(account["data"]["gm"], "the oldest files' GM flag in the data moves to the column")
	assert_eq(store.find_character("hero")["data"], character_data)
	var columns: Array = run_raw(["PRAGMA table_info(characters)"]).map(
		func(column: Dictionary) -> String:
			return column["name"],
	)
	assert_false(columns.has("data"), "the blob column goes")
	assert_eq(run_raw(["SELECT value FROM meta WHERE key = 'schema_version'"])[0]["value"], StoreSchema.VERSION)
	store.close()
	assert_true(store.open(DB_PATH), "an upgraded file opens again")


func test_closed_store_does_nothing() -> void:
	store.close()
	assert_false(store.save_character(1, { }))
	assert_eq(store.find_character("Hero"), { })
	assert_eq(store.list_characters(1, 0), [])
	assert_eq(store.create_account("Alice", "h", "s"), 0)
	store.open(DB_PATH)
