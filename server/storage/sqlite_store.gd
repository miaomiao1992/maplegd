## The [CharacterStore] in a SQLite file (the godot-sqlite extension; Phase 5 step 3). Characters and accounts keep
## their data as an encoded blob ([MessageCodec]: plain values only) beside the columns a listing or a lookup needs.
class_name SqliteStore
extends CharacterStore

## The schema version this code writes; an older file is upgraded on open.
const SCHEMA_VERSION: int = 1
const SCHEMA: Array[String] = [
	"CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value INTEGER)",
	"CREATE TABLE IF NOT EXISTS accounts (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL UNIQUE COLLATE"
	+ " NOCASE, password_hash TEXT NOT NULL, salt TEXT NOT NULL, created_at INTEGER NOT NULL, data BLOB,"
	+ " gm INTEGER NOT NULL DEFAULT 0, beta INTEGER NOT NULL DEFAULT 0)",
	"CREATE TABLE IF NOT EXISTS characters (id INTEGER PRIMARY KEY AUTOINCREMENT, account_id INTEGER NOT NULL,"
	+ " world INTEGER NOT NULL, name TEXT NOT NULL UNIQUE COLLATE NOCASE, level INTEGER NOT NULL DEFAULT 1,"
	+ " job INTEGER NOT NULL DEFAULT 0, map_id INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL, data BLOB)",
	"CREATE INDEX IF NOT EXISTS characters_account ON characters (account_id, world)",
	"CREATE TABLE IF NOT EXISTS houses (account_id INTEGER NOT NULL, world INTEGER NOT NULL, data BLOB,"
	+ " PRIMARY KEY (account_id, world))",
	"CREATE TABLE IF NOT EXISTS reports (id INTEGER PRIMARY KEY AUTOINCREMENT, reporter_id INTEGER NOT NULL,"
	+ " reported TEXT NOT NULL, reason INTEGER NOT NULL, created_at INTEGER NOT NULL, data BLOB)",
]

var _db: Object


## Opens (or creates) the database at [param path] (a res://, user:// or file path); false when it can't.
func open(path: String) -> bool:
	_db = ClassDB.instantiate("SQLite")
	if _db == null:
		push_error("The SQLite extension isn't loaded.")
		return false
	_db.set("path", ProjectSettings.globalize_path(path))
	_db.set("verbosity_level", 0)
	if not _db.call("open_db"):
		push_error("Couldn't open the database at %s." % path)
		return false
	for statement: String in SCHEMA:
		if not _db.call("query", statement):
			push_error("Couldn't set up the database: %s" % _db.get("error_message"))
			return false
	_add_gm_column()
	_add_beta_column()
	_query("INSERT OR IGNORE INTO meta (key, value) VALUES ('schema_version', ?)", [SCHEMA_VERSION])
	return true


func find_character(character_name: String) -> Dictionary:
	return _character_row(_select("SELECT * FROM characters WHERE name = ? COLLATE NOCASE", [character_name]))


func get_character(character_id: int) -> Dictionary:
	return _character_row(_select("SELECT * FROM characters WHERE id = ?", [character_id]))


func list_characters(account_id: int, world: int) -> Array[Dictionary]:
	var characters: Array[Dictionary] = []
	if _query("SELECT * FROM characters WHERE account_id = ? AND world = ? ORDER BY id", [account_id, world]):
		for row: Dictionary in _db.get("query_result"):
			characters.append(_character_row([row]))
	return characters


func create_character(account_id: int, world: int, character_name: String, data: Dictionary) -> int:
	if not find_character(character_name).is_empty():
		return 0
	var stats: Dictionary = data.get("stats", { })
	if not _query(
		"INSERT INTO characters (account_id, world, name, level, job, map_id, created_at, data) VALUES"
		+ " (?, ?, ?, ?, ?, ?, ?, ?)",
		[
			account_id,
			world,
			character_name,
			int(stats.get("level", 1)),
			int(stats.get("job", 0)),
			int(data.get("map_id", 0)),
			int(Time.get_unix_time_from_system()),
			MessageCodec.encode(data),
		],
	):
		return 0
	return int(_db.get("last_insert_rowid"))


func save_character(character_id: int, data: Dictionary) -> bool:
	var stats: Dictionary = data.get("stats", { })
	return _query(
		"UPDATE characters SET level = ?, job = ?, map_id = ?, data = ? WHERE id = ?",
		[
			int(stats.get("level", 1)),
			int(stats.get("job", 0)),
			int(data.get("map_id", 0)),
			MessageCodec.encode(data),
			character_id,
		],
	)


func delete_character(character_id: int) -> bool:
	return _query("DELETE FROM characters WHERE id = ?", [character_id])


func find_account(account_name: String) -> Dictionary:
	return _account_row(_select("SELECT * FROM accounts WHERE name = ? COLLATE NOCASE", [account_name]))


## An account record from the first of [param rows]: its data carries the gm and beta columns as "gm" and "beta".
func _account_row(rows: Array) -> Dictionary:
	if rows.is_empty():
		return { }
	var row: Dictionary = rows[0]
	var data: Dictionary = _decode(row.get("data"))
	data["gm"] = int(row.get("gm", 0)) != 0
	data["beta"] = int(row.get("beta", 0)) != 0
	return {
		"id": int(row["id"]),
		"name": str(row["name"]),
		"password_hash": str(row["password_hash"]),
		"salt": str(row["salt"]),
		"data": data,
	}


func get_account(account_id: int) -> Dictionary:
	return _account_row(_select("SELECT * FROM accounts WHERE id = ?", [account_id]))


func create_account(account_name: String, password_hash: String, salt: String) -> int:
	if not find_account(account_name).is_empty():
		return 0
	if not _query(
		"INSERT INTO accounts (name, password_hash, salt, created_at, data) VALUES (?, ?, ?, ?, ?)",
		[account_name, password_hash, salt, int(Time.get_unix_time_from_system()), MessageCodec.encode({ })],
	):
		return 0
	return int(_db.get("last_insert_rowid"))


func save_account(account_id: int, data: Dictionary) -> bool:
	# The GM and beta flags are their own columns, so editing them in the database isn't undone by the next save.
	var kept: Dictionary = data.duplicate()
	kept.erase("gm")
	kept.erase("beta")
	return _query("UPDATE accounts SET data = ? WHERE id = ?", [MessageCodec.encode(kept), account_id])


func set_account_gm(account_id: int, gm: bool) -> bool:
	return _query("UPDATE accounts SET gm = ? WHERE id = ?", [1 if gm else 0, account_id])


## Older files: the accounts table gets its gm column, filled from the flag their data used to hold.
func _add_gm_column() -> void:
	for column: Dictionary in _select("PRAGMA table_info(accounts)"):
		if str(column.get("name", "")) == "gm":
			return
	_query("ALTER TABLE accounts ADD COLUMN gm INTEGER NOT NULL DEFAULT 0")
	for row: Dictionary in _select("SELECT id, data FROM accounts"):
		if bool(_decode(row.get("data")).get("gm", false)):
			set_account_gm(int(row["id"]), true)


## Older files: the accounts table gets its beta column (set by hand in the database; the user, 2026-10-27).
func _add_beta_column() -> void:
	for column: Dictionary in _select("PRAGMA table_info(accounts)"):
		if str(column.get("name", "")) == "beta":
			return
	_query("ALTER TABLE accounts ADD COLUMN beta INTEGER NOT NULL DEFAULT 0")


func list_houses(world: int) -> Array[Dictionary]:
	var houses: Array[Dictionary] = []
	for row: Dictionary in _select("SELECT data FROM houses WHERE world = ?", [world]):
		houses.append(_decode(row.get("data")))
	return houses


func save_house(account_id: int, world: int, data: Dictionary) -> bool:
	if data.is_empty():
		return _query("DELETE FROM houses WHERE account_id = ? AND world = ?", [account_id, world])
	return _query(
		"INSERT OR REPLACE INTO houses (account_id, world, data) VALUES (?, ?, ?)",
		[account_id, world, MessageCodec.encode(data)],
	)


func save_report(report: Dictionary) -> bool:
	return _query(
		"INSERT INTO reports (reporter_id, reported, reason, created_at, data) VALUES (?, ?, ?, ?, ?)",
		[
			int(report.get("reporter_id", 0)),
			str(report.get("reported", "")),
			int(report.get("reason", 0)),
			int(Time.get_unix_time_from_system()),
			MessageCodec.encode(report),
		],
	)


## Every row of [param table] as stored, its data decoded ([StoreCopy] moves them to another store).
func dump_table(table: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for row: Dictionary in _select("SELECT * FROM %s" % table):
		var copied: Dictionary = row.duplicate()
		if copied.has("data"):
			copied["data"] = _decode(copied["data"])
		rows.append(copied)
	return rows


func close() -> void:
	if _db != null:
		_db.call("close_db")
		_db = null


## Runs [param statement] with [param bindings]; false (and an error) when it fails.
func _query(statement: String, bindings: Array = []) -> bool:
	if _db == null:
		return false
	if not _db.call("query_with_bindings", statement, bindings):
		push_error("Database error: %s" % _db.get("error_message"))
		return false
	return true


## The rows [param statement] selects (empty when none or on an error).
func _select(statement: String, bindings: Array = []) -> Array:
	return (_db.get("query_result") as Array).duplicate() if _query(statement, bindings) else []


## A character record from the first of [param rows], or an empty dictionary.
func _character_row(rows: Array) -> Dictionary:
	if rows.is_empty():
		return { }
	var row: Dictionary = rows[0]
	return {
		"id": int(row["id"]),
		"account_id": int(row["account_id"]),
		"world": int(row["world"]),
		"name": str(row["name"]),
		"level": int(row["level"]),
		"job": int(row["job"]),
		"map_id": int(row["map_id"]),
		"data": _decode(row.get("data")),
	}


func _decode(blob: Variant) -> Dictionary:
	return MessageCodec.decode(PackedByteArray(blob)) if blob is PackedByteArray else { }
