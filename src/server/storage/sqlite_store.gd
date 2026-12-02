## The [CharacterStore] in a SQLite file (the godot-sqlite extension; Phase 5 step 3), on the [StoreSchema] tables
## ([TableStore]). A json column holds an encoded blob ([MessageCodec]: plain values only); a bool is 0 or 1.
class_name SqliteStore
extends TableStore

const KIND_TYPES: Dictionary[String, String] = {
	"serial": "INTEGER PRIMARY KEY AUTOINCREMENT",
	"int": "INTEGER NOT NULL DEFAULT 0",
	"int?": "INTEGER",
	"text": "TEXT NOT NULL DEFAULT ''",
	"text?": "TEXT",
	"bool": "INTEGER NOT NULL DEFAULT 0",
	"json": "BLOB",
}

var _db: Object


## Opens (or creates) the database at [param path] (a res://, user:// or file path); false when it can't.
func open(path: String) -> bool:
	_db = ClassDB.instantiate("SQLite")
	if _db == null:
		push_error(
			"The SQLite extension isn't loaded. Download godot-sqlite into addons/godot-sqlite/"
			+ " (https://github.com/2shady4u/godot-sqlite/releases) and restart Godot;"
			+ " docs/getting-started.md has the detail."
		)
		return false
	_db.set("path", ProjectSettings.globalize_path(path))
	_db.set("verbosity_level", 0)
	if not _db.call("open_db"):
		push_error("Couldn't open the database at %s." % path)
		return false
	if not _set_up():
		push_error("Couldn't set up the database at %s." % path)
		return false
	return true


func close() -> void:
	if _db != null:
		_db.call("close_db")
		_db = null


func _execute(sql: String, params: Array = []) -> bool:
	if _db == null:
		return false
	if not _db.call("query_with_bindings", sql, params):
		push_error("Database error: %s" % _db.get("error_message"))
		return false
	return true


func _select(sql: String, params: Array = []) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if _execute(sql, params):
		rows.assign((_db.get("query_result") as Array).duplicate())
	return rows


func _insert_id(sql: String, params: Array) -> int:
	return int(_db.get("last_insert_rowid")) if _execute(sql, params) else 0


func _kind_sql(kind: String) -> String:
	return KIND_TYPES[kind]


func _existing_columns(table: String) -> Array[String]:
	var names: Array[String] = []
	for column: Dictionary in _select("PRAGMA table_info(%s)" % table):
		names.append(str(column.get("name", "")))
	return names


func _to_db(kind: String, value: Variant) -> Variant:
	if value == null:
		return null
	match kind:
		"bool":
			return 1 if bool(value) else 0
		"json":
			return MessageCodec.encode(value)
	return value


func _from_db(kind: String, value: Variant) -> Variant:
	if value == null:
		return null
	match kind:
		"bool":
			return int(value) != 0
		"json":
			if value is PackedByteArray:
				return MessageCodec.decode(PackedByteArray(value))
			return null
		"int", "int?", "serial":
			return int(value)
		"text", "text?":
			return str(value)
	return value
