## The [CharacterStore] in PostgreSQL (the hosted server; the docker-compose setup in docker/). The same tables as
## [SqliteStore], with the records' data as readable jsonb ([JsonValue]) so a client such as HeidiSQL can show and
## edit it; names are unique in any case (an index on lower(name)). The gm and beta flags are their own columns,
## set by editing the database.
class_name PostgresStore
extends CharacterStore

const SCHEMA: Array[String] = [
	"CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value BIGINT)",
	"CREATE TABLE IF NOT EXISTS accounts (id BIGSERIAL PRIMARY KEY, name TEXT NOT NULL, password_hash TEXT NOT NULL,"
	+ " salt TEXT NOT NULL, created_at BIGINT NOT NULL, data JSONB NOT NULL DEFAULT '{}',"
	+ " gm BOOLEAN NOT NULL DEFAULT FALSE, beta BOOLEAN NOT NULL DEFAULT FALSE)",
	"CREATE UNIQUE INDEX IF NOT EXISTS accounts_name ON accounts (lower(name))",
	"CREATE TABLE IF NOT EXISTS characters (id BIGSERIAL PRIMARY KEY, account_id BIGINT NOT NULL, world INTEGER NOT NULL,"
	+ " name TEXT NOT NULL, level INTEGER NOT NULL DEFAULT 1, job INTEGER NOT NULL DEFAULT 0,"
	+ " map_id INTEGER NOT NULL DEFAULT 0, created_at BIGINT NOT NULL, data JSONB NOT NULL DEFAULT '{}')",
	"CREATE UNIQUE INDEX IF NOT EXISTS characters_name ON characters (lower(name))",
	"CREATE INDEX IF NOT EXISTS characters_account ON characters (account_id, world)",
	"CREATE TABLE IF NOT EXISTS houses (account_id BIGINT NOT NULL, world INTEGER NOT NULL, data JSONB NOT NULL,"
	+ " PRIMARY KEY (account_id, world))",
	"CREATE TABLE IF NOT EXISTS reports (id BIGSERIAL PRIMARY KEY, reporter_id BIGINT NOT NULL, reported TEXT NOT NULL,"
	+ " reason INTEGER NOT NULL, created_at BIGINT NOT NULL, data JSONB NOT NULL)",
]
## The tables with an id sequence (moved past copied ids by [method sync_sequences]).
const SEQUENCED_TABLES: Array[String] = ["accounts", "characters", "reports"]

var _client := PostgresClient.new()


## Connects to [param url] ("postgres://user:password@host:port/database") and sets up the tables; false when it
## can't (the reason is printed).
func open(url: String) -> bool:
	var parts: Dictionary = parse_url(url)
	if parts.is_empty():
		push_error("Not a postgres:// URL: %s" % url)
		return false
	if not _client.connect_to(parts["host"], parts["port"], parts["user"], parts["password"], parts["database"]):
		push_error(_client.last_error)
		return false
	for statement: String in SCHEMA:
		if not _execute(statement):
			return false
	return true


## [param url]'s parts {"user", "password", "host", "port", "database"} (percent-decoded), or {} when it isn't a
## postgres:// or postgresql:// URL.
static func parse_url(url: String) -> Dictionary:
	var rest: String = ""
	for scheme: String in ["postgres://", "postgresql://"]:
		if url.begins_with(scheme):
			rest = url.trim_prefix(scheme)
	if rest.is_empty() or not rest.contains("@") or not rest.contains("/"):
		return { }
	var at: int = rest.rfind("@")
	var credentials: String = rest.substr(0, at)
	var location: String = rest.substr(at + 1)
	var slash: int = location.find("/")
	var host_port: String = location.substr(0, slash)
	var colon: int = credentials.find(":")
	var host_colon: int = host_port.rfind(":")
	return {
		"user": (credentials.substr(0, colon) if colon >= 0 else credentials).uri_decode(),
		"password": credentials.substr(colon + 1).uri_decode() if colon >= 0 else "",
		"host": host_port.substr(0, host_colon) if host_colon >= 0 else host_port,
		"port": int(host_port.substr(host_colon + 1)) if host_colon >= 0 else 5432,
		"database": location.substr(slash + 1).uri_decode(),
	}


func find_character(character_name: String) -> Dictionary:
	return _character_row(_select("SELECT * FROM characters WHERE lower(name) = lower($1)", [character_name]))


func get_character(character_id: int) -> Dictionary:
	return _character_row(_select("SELECT * FROM characters WHERE id = $1", [character_id]))


func list_characters(account_id: int, world: int) -> Array[Dictionary]:
	var characters: Array[Dictionary] = []
	for row: Dictionary in _select(
		"SELECT * FROM characters WHERE account_id = $1 AND world = $2 ORDER BY id",
		[account_id, world],
	):
		characters.append(_character_row([row]))
	return characters


func create_character(account_id: int, world: int, character_name: String, data: Dictionary) -> int:
	if not find_character(character_name).is_empty():
		return 0
	var stats: Dictionary = data.get("stats", { })
	var rows: Array[Dictionary] = _select(
		"INSERT INTO characters (account_id, world, name, level, job, map_id, created_at, data) VALUES"
		+ " ($1, $2, $3, $4, $5, $6, $7, $8) RETURNING id",
		[
			account_id,
			world,
			character_name,
			int(stats.get("level", 1)),
			int(stats.get("job", 0)),
			int(data.get("map_id", 0)),
			int(Time.get_unix_time_from_system()),
			data,
		],
	)
	return int(rows[0]["id"]) if not rows.is_empty() else 0


func save_character(character_id: int, data: Dictionary) -> bool:
	var stats: Dictionary = data.get("stats", { })
	return _execute(
		"UPDATE characters SET level = $1, job = $2, map_id = $3, data = $4 WHERE id = $5",
		[int(stats.get("level", 1)), int(stats.get("job", 0)), int(data.get("map_id", 0)), data, character_id],
	)


func delete_character(character_id: int) -> bool:
	return _execute("DELETE FROM characters WHERE id = $1", [character_id])


func find_account(account_name: String) -> Dictionary:
	return _account_row(_select("SELECT * FROM accounts WHERE lower(name) = lower($1)", [account_name]))


func get_account(account_id: int) -> Dictionary:
	return _account_row(_select("SELECT * FROM accounts WHERE id = $1", [account_id]))


func create_account(account_name: String, password_hash: String, salt: String) -> int:
	if not find_account(account_name).is_empty():
		return 0
	var rows: Array[Dictionary] = _select(
		"INSERT INTO accounts (name, password_hash, salt, created_at, data) VALUES ($1, $2, $3, $4, $5) RETURNING id",
		[account_name, password_hash, salt, int(Time.get_unix_time_from_system()), { }],
	)
	return int(rows[0]["id"]) if not rows.is_empty() else 0


func save_account(account_id: int, data: Dictionary) -> bool:
	# The GM and beta flags are their own columns, so editing them in the database isn't undone by the next save.
	var kept: Dictionary = data.duplicate()
	kept.erase("gm")
	kept.erase("beta")
	return _execute("UPDATE accounts SET data = $1 WHERE id = $2", [kept, account_id])


func set_account_gm(account_id: int, gm: bool) -> bool:
	return _execute("UPDATE accounts SET gm = $1 WHERE id = $2", [gm, account_id])


func list_houses(world: int) -> Array[Dictionary]:
	var houses: Array[Dictionary] = []
	for row: Dictionary in _select("SELECT data FROM houses WHERE world = $1", [world]):
		houses.append(_as_dictionary(row.get("data")))
	return houses


func save_house(account_id: int, world: int, data: Dictionary) -> bool:
	if data.is_empty():
		return _execute("DELETE FROM houses WHERE account_id = $1 AND world = $2", [account_id, world])
	return _execute(
		"INSERT INTO houses (account_id, world, data) VALUES ($1, $2, $3)"
		+ " ON CONFLICT (account_id, world) DO UPDATE SET data = EXCLUDED.data",
		[account_id, world, data],
	)


func save_report(report: Dictionary) -> bool:
	return _execute(
		"INSERT INTO reports (reporter_id, reported, reason, created_at, data) VALUES ($1, $2, $3, $4, $5)",
		[
			int(report.get("reporter_id", 0)),
			str(report.get("reported", "")),
			int(report.get("reason", 0)),
			int(Time.get_unix_time_from_system()),
			report,
		],
	)


func close() -> void:
	_client.close()


## Copying from another store ([StoreCopy]): writes a row with its own id (and every column), as the source had it.
func insert_raw(table: String, row: Dictionary) -> bool:
	var columns: Array = row.keys()
	var placeholders: PackedStringArray = []
	var values: Array = []
	for index: int in columns.size():
		placeholders.append("$%d" % (index + 1))
		values.append(row[columns[index]])
	return _execute(
		"INSERT INTO %s (%s) VALUES (%s)" % [table, ", ".join(PackedStringArray(columns)), ", ".join(placeholders)],
		values,
	)


## Moves each id sequence past the highest id in its table (after copying rows with their ids).
func sync_sequences() -> bool:
	for table: String in SEQUENCED_TABLES:
		if not _execute(
			"SELECT setval(pg_get_serial_sequence('%s', 'id'), COALESCE((SELECT MAX(id) FROM %s), 0) + 1, false)"
			% [table, table]
		):
			return false
	return true


## Whether [param table] has no rows.
func is_empty_table(table: String) -> bool:
	var rows: Array[Dictionary] = _select("SELECT COUNT(*) AS count FROM %s" % table)
	return not rows.is_empty() and int(rows[0]["count"]) == 0


func _execute(sql: String, params: Array = []) -> bool:
	var result: PostgresClient.Result = _client.query(sql, params)
	if not result.ok:
		push_error("Database error: %s" % result.error)
	return result.ok


func _select(sql: String, params: Array = []) -> Array[Dictionary]:
	var result: PostgresClient.Result = _client.query(sql, params)
	if not result.ok:
		push_error("Database error: %s" % result.error)
	return result.rows


## An account record from the first of [param rows]: its data carries the gm and beta columns as "gm" and "beta".
func _account_row(rows: Array[Dictionary]) -> Dictionary:
	if rows.is_empty():
		return { }
	var row: Dictionary = rows[0]
	var data: Dictionary = _as_dictionary(row.get("data"))
	data["gm"] = bool(row.get("gm", false))
	data["beta"] = bool(row.get("beta", false))
	return {
		"id": int(row["id"]),
		"name": str(row["name"]),
		"password_hash": str(row["password_hash"]),
		"salt": str(row["salt"]),
		"data": data,
	}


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
		"data": _as_dictionary(row.get("data")),
	}


static func _as_dictionary(value: Variant) -> Dictionary:
	return value if value is Dictionary else { }
