## The [CharacterStore] in PostgreSQL (the hosted server; the docker-compose setup in docker/), on the [StoreSchema]
## tables ([TableStore]). A json column is readable jsonb ([JsonValue]) so a client such as HeidiSQL can show and edit
## it; names are unique in any case (an index on lower(name)). The gm and beta flags are set by editing the database.
class_name PostgresStore
extends TableStore

const KIND_TYPES: Dictionary[String, String] = {
	"serial": "BIGSERIAL PRIMARY KEY",
	"int": "BIGINT NOT NULL DEFAULT 0",
	"int?": "BIGINT",
	"text": "TEXT NOT NULL DEFAULT ''",
	"text?": "TEXT",
	"bool": "BOOLEAN NOT NULL DEFAULT FALSE",
	"json": "JSONB",
}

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
	return _set_up()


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


func close() -> void:
	_client.close()


## Moves each id sequence past the highest id in its table (after copying rows with their ids).
func sync_sequences() -> bool:
	for table: String in StoreSchema.get_sequenced_tables():
		if not _execute(
			"SELECT setval(pg_get_serial_sequence('%s', 'id'), COALESCE((SELECT MAX(id) FROM %s), 0) + 1, false)"
			% [table, table]
		):
			return false
	return true


func _execute(sql: String, params: Array = []) -> bool:
	var result: PostgresClient.Result = _client.query(_numbered(sql), params)
	if not result.ok:
		push_error("Database error: %s" % result.error)
	return result.ok


func _select(sql: String, params: Array = []) -> Array[Dictionary]:
	var result: PostgresClient.Result = _client.query(_numbered(sql), params)
	if not result.ok:
		push_error("Database error: %s" % result.error)
	return result.rows


func _insert_id(sql: String, params: Array) -> int:
	var rows: Array[Dictionary] = _select(sql + " RETURNING id", params)
	return int(rows[0]["id"]) if not rows.is_empty() else 0


func _kind_sql(kind: String) -> String:
	return KIND_TYPES[kind]


func _existing_columns(table: String) -> Array[String]:
	var names: Array[String] = []
	for row: Dictionary in _select(
		"SELECT column_name FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = ?",
		[table],
	):
		names.append(str(row["column_name"]))
	return names


func _to_db(_kind: String, value: Variant) -> Variant:
	return value


func _from_db(kind: String, value: Variant) -> Variant:
	if value == null:
		return null
	match kind:
		"bool":
			return bool(value)
		"int", "int?", "serial":
			return int(value)
		"text", "text?":
			return str(value)
	return value


## [param sql] with its "?" placeholders numbered ($1, $2, …).
static func _numbered(sql: String) -> String:
	var parts: PackedStringArray = sql.split("?")
	var numbered: String = parts[0]
	for index: int in range(1, parts.size()):
		numbered += "$%d%s" % [index, parts[index]]
	return numbered
