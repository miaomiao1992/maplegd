## SqliteStore (server/storage/sqlite_store.gd, the CharacterStore): accounts with their own GM
## column, characters with their listing columns, houses, reports, and data blobs that keep plain
## values. Runs against a temporary file under user://gut_tmp/server/.
extends "res://test/fixtures/cw_test.gd"

const TMP_DIR: String = "user://gut_tmp/server"
const DB_PATH: String = "user://gut_tmp/server/store.db"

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


func make_data(level: int, job: int, map_id: int) -> Dictionary:
	return {
		"stats": { "character_name": "x", "level": level, "job": job },
		"map_id": map_id,
		"inventory": { 2: { 1: [2000000, 5] } },
		"position": Vector2i(10, -20),
	}


## Counts the rows of [param table] through the SQLite extension itself.
func count_rows(table: String) -> int:
	store.close()
	var db: Object = ClassDB.instantiate("SQLite")
	db.set("path", ProjectSettings.globalize_path(DB_PATH))
	db.set("verbosity_level", 0)
	db.call("open_db")
	db.call("query", "SELECT COUNT(*) AS n FROM %s" % table)
	var rows: Array = db.get("query_result")
	db.call("close_db")
	store.open(DB_PATH)
	return int(rows[0]["n"])


func test_is_a_character_store() -> void:
	assert_true(store is CharacterStore)


func test_create_and_find_accounts() -> void:
	var account_id: int = store.create_account("Alice", "hash", "salt")
	assert_eq(account_id, 1)
	assert_eq(store.create_account("alice", "other", "salt"), 0, "names are unique in any case")
	var account: Dictionary = store.find_account("ALICE")
	assert_eq(
		account,
		{ "id": 1, "name": "Alice", "password_hash": "hash", "salt": "salt", "data": { "gm": false, "beta": false } },
	)
	assert_eq(store.get_account(account_id), account)
	assert_eq(store.get_account(99), { })
	assert_eq(store.find_account("Bob"), { })
	assert_eq(store.create_account("Bob", "h", "s"), 2)


func test_account_data_round_trip() -> void:
	var account_id: int = store.create_account("Alice", "hash", "salt")
	var data: Dictionary = { "maple_points": 500, "last_selected": { 0: 3 }, "storage": { "slots": 8 } }
	assert_true(store.save_account(account_id, data))
	var expected: Dictionary = data.duplicate(true)
	expected["gm"] = false
	expected["beta"] = false
	assert_eq(store.get_account(account_id)["data"], expected)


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


func test_create_and_find_characters() -> void:
	var data: Dictionary = make_data(12, 100, 10001000)
	var character_id: int = store.create_character(3, 0, "Hero", data)
	assert_eq(character_id, 1)
	assert_eq(store.create_character(4, 0, "HERO", data), 0, "names are unique in any case")
	var record: Dictionary = store.find_character("hero")
	assert_eq(
		record,
		{
			"id": 1,
			"account_id": 3,
			"world": 0,
			"name": "Hero",
			"level": 12,
			"job": 100,
			"map_id": 10001000,
			"data": data,
		},
	)
	assert_eq(store.get_character(character_id), record)
	assert_typeof(record["data"]["position"], TYPE_VECTOR2I, "the blob keeps plain values")
	assert_eq(store.get_character(42), { })
	assert_eq(store.find_character("Nobody"), { })


func test_listing_defaults_without_stats() -> void:
	var character_id: int = store.create_character(1, 0, "Blank", { })
	var record: Dictionary = store.get_character(character_id)
	assert_eq([record["level"], record["job"], record["map_id"]], [1, 0, 0])


func test_list_characters_by_account_and_world_oldest_first() -> void:
	store.create_character(1, 0, "First", make_data(1, 0, 1))
	store.create_character(2, 0, "Other", make_data(1, 0, 1))
	store.create_character(1, 1, "Elsewhere", make_data(1, 0, 1))
	store.create_character(1, 0, "Second", make_data(1, 0, 1))
	var names: Array = store.list_characters(1, 0).map(
		func(record: Dictionary) -> String:
			return record["name"],
	)
	assert_eq(names, ["First", "Second"])
	assert_eq(store.list_characters(1, 1).size(), 1)
	assert_eq(store.list_characters(9, 0), [])


func test_save_character_updates_listing_columns() -> void:
	var character_id: int = store.create_character(1, 0, "Hero", make_data(1, 0, 1))
	var data: Dictionary = make_data(30, 110, 10002000)
	data["delete_reserved_at"] = 1700000000
	assert_true(store.save_character(character_id, data))
	var record: Dictionary = store.get_character(character_id)
	assert_eq([record["level"], record["job"], record["map_id"]], [30, 110, 10002000])
	assert_eq(record["data"], data)
	assert_eq(record["name"], "Hero")


func test_delete_character() -> void:
	var character_id: int = store.create_character(1, 0, "Hero", make_data(1, 0, 1))
	assert_true(store.delete_character(character_id))
	assert_eq(store.get_character(character_id), { })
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
	store.create_character(account_id, 0, "Hero", make_data(5, 0, 1))
	store.close()
	var reopened := SqliteStore.new()
	assert_true(reopened.open(DB_PATH))
	assert_true(reopened.find_account("Alice")["data"]["gm"])
	assert_eq(reopened.find_character("Hero")["level"], 5)
	reopened.close()


func test_closed_store_does_nothing() -> void:
	store.close()
	assert_false(store.save_character(1, { }))
	assert_eq(store.find_character("Hero"), { })
	assert_eq(store.list_characters(1, 0), [])
	assert_eq(store.create_account("Alice", "h", "s"), 0)
	store.open(DB_PATH)
