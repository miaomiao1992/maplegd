## A [CharacterStore] on the [StoreSchema] tables: the SQL both databases share. [SqliteStore] and [PostgresStore]
## give it the connection, each column kind's type and value form, and the table introspection. Statements use "?"
## placeholders. Saving a character or an account rewrites its rows in one transaction.
@abstract
class_name TableStore
extends CharacterStore

## Rows per INSERT when writing many.
const INSERT_BATCH: int = 200


## Runs [param sql] with [param params]; false (after an error) when it fails.
@abstract func _execute(sql: String, params: Array = []) -> bool


## The rows [param sql] selects, column name → the database's value (empty on an error).
@abstract func _select(sql: String, params: Array = []) -> Array[Dictionary]


## Runs an INSERT and returns the new row's id (0 on an error).
@abstract func _insert_id(sql: String, params: Array) -> int


## The database type of a [StoreSchema] column kind.
@abstract func _kind_sql(kind: String) -> String


## The column names [param table] has now.
@abstract func _existing_columns(table: String) -> Array[String]


## [param value] (a [param kind] column's plain value) as the database takes it.
@abstract func _to_db(kind: String, value: Variant) -> Variant


## A [param kind] column's [param value] as the database returned it, back as a plain value.
@abstract func _from_db(kind: String, value: Variant) -> Variant


## Creates the tables, adds the columns an older store lacks and moves version 1's data blobs into the tables.
func _set_up() -> bool:
	for table: String in StoreSchema.TABLES:
		if not _execute(_create_sql(table)):
			return false
		var existing: Array[String] = _existing_columns(table)
		for column: Array in StoreSchema.TABLES[table]["columns"]:
			if str(column[1]) == "serial" or existing.has(str(column[0])):
				continue
			if not _execute("ALTER TABLE %s ADD COLUMN %s %s" % [table, column[0], _kind_sql(str(column[1]))]):
				return false
	for index: String in StoreSchema.INDEXES:
		if not _execute(index):
			return false
	return _upgrade_blobs()


func _create_sql(table: String) -> String:
	var definitions: PackedStringArray = []
	for column: Array in StoreSchema.TABLES[table]["columns"]:
		definitions.append("%s %s" % [column[0], _kind_sql(str(column[1]))])
	var key: Array = StoreSchema.TABLES[table].get("key", [])
	if not key.is_empty():
		definitions.append("PRIMARY KEY (%s)" % ", ".join(PackedStringArray(key)))
	return "CREATE TABLE IF NOT EXISTS %s (%s)" % [table, ", ".join(definitions)]


## Version 1 kept each account's and character's data in a "data" blob: its rows are written from it, then the
## column goes, all in one transaction.
func _upgrade_blobs() -> bool:
	var accounts: bool = _existing_columns("accounts").has("data")
	var characters: bool = _existing_columns("characters").has("data")
	if accounts or characters:
		if not _execute("BEGIN"):
			return false
		var ok: bool = true
		if accounts:
			for row: Dictionary in _select("SELECT id, data FROM accounts"):
				var data: Dictionary = _as_dictionary(_from_db("json", row.get("data")))
				ok = ok and _write_account(int(row["id"]), data)
				# The oldest files kept the GM flag in the data.
				if ok and bool(data.get("gm", false)):
					ok = set_account_gm(int(row["id"]), true)
			ok = ok and _execute("ALTER TABLE accounts DROP COLUMN data")
		if characters:
			for row: Dictionary in _select("SELECT id, data FROM characters"):
				ok = ok and _write_character(int(row["id"]), _as_dictionary(_from_db("json", row.get("data"))))
			ok = ok and _execute("ALTER TABLE characters DROP COLUMN data")
		if not ok:
			_execute("ROLLBACK")
			return false
		if not _execute("COMMIT"):
			return false
	return (
		_execute("DELETE FROM meta WHERE key = 'schema_version'")
		and _execute("INSERT INTO meta (key, value) VALUES ('schema_version', ?)", [StoreSchema.VERSION])
	)


func find_character(character_name: String) -> Dictionary:
	return _read_character(_select("SELECT * FROM characters WHERE lower(name) = lower(?)", [character_name]))


func get_character(character_id: int) -> Dictionary:
	return _read_character(_select("SELECT * FROM characters WHERE id = ?", [character_id]))


func list_characters(account_id: int, world: int) -> Array[Dictionary]:
	var characters: Array[Dictionary] = []
	for row: Dictionary in _select(
		"SELECT * FROM characters WHERE account_id = ? AND world = ? ORDER BY id",
		[account_id, world],
	):
		characters.append(_read_character([row]))
	return characters


func create_character(account_id: int, world: int, character_name: String, data: Dictionary) -> int:
	if not find_character(character_name).is_empty():
		return 0
	if not _execute("BEGIN"):
		return 0
	var character_id: int = _insert_id(
		"INSERT INTO characters (account_id, world, name, created_at) VALUES (?, ?, ?, ?)",
		[account_id, world, character_name, int(Time.get_unix_time_from_system())],
	)
	if character_id == 0 or not _write_character(character_id, data):
		_execute("ROLLBACK")
		return 0
	return character_id if _execute("COMMIT") else 0


func save_character(character_id: int, data: Dictionary) -> bool:
	return _in_transaction(
		func() -> bool:
			return _write_character(character_id, data),
	)


func delete_character(character_id: int) -> bool:
	return _in_transaction(
		func() -> bool:
			for table: String in StoreSchema.CHARACTER_TABLES:
				if not _execute("DELETE FROM %s WHERE character_id = ?" % table, [character_id]):
					return false
			return _execute("DELETE FROM characters WHERE id = ?", [character_id]),
	)


func find_account(account_name: String) -> Dictionary:
	return _read_account(_select("SELECT * FROM accounts WHERE lower(name) = lower(?)", [account_name]))


func get_account(account_id: int) -> Dictionary:
	return _read_account(_select("SELECT * FROM accounts WHERE id = ?", [account_id]))


func create_account(account_name: String, password_hash: String, salt: String) -> int:
	if not find_account(account_name).is_empty():
		return 0
	return _insert_id(
		"INSERT INTO accounts (name, password_hash, salt, created_at) VALUES (?, ?, ?, ?)",
		[account_name, password_hash, salt, int(Time.get_unix_time_from_system())],
	)


func save_account(account_id: int, data: Dictionary) -> bool:
	return _in_transaction(
		func() -> bool:
			return _write_account(account_id, data),
	)


func set_account_gm(account_id: int, gm: bool) -> bool:
	return _execute("UPDATE accounts SET gm = ? WHERE id = ?", [_to_db("bool", gm), account_id])


func list_houses(world: int) -> Array[Dictionary]:
	var houses: Array[Dictionary] = []
	for row: Dictionary in _select("SELECT data FROM houses WHERE world = ?", [world]):
		houses.append(_as_dictionary(_from_db("json", row.get("data"))))
	return houses


func save_house(account_id: int, world: int, data: Dictionary) -> bool:
	return _in_transaction(
		func() -> bool:
			if not _execute("DELETE FROM houses WHERE account_id = ? AND world = ?", [account_id, world]):
				return false
			return (
				data.is_empty() or _insert_rows("houses", [{ "account_id": account_id, "world": world, "data": data }])
			),
	)


func save_report(report: Dictionary) -> bool:
	return _insert_rows(
		"reports",
		[
			{
				"reporter_id": int(report.get("reporter_id", 0)),
				"reported": str(report.get("reported", "")),
				"reason": int(report.get("reason", 0)),
				"created_at": int(Time.get_unix_time_from_system()),
				"data": report,
			},
		],
	)


## Copying from another store ([StoreCopy]): every row of [param table], each column a plain value.
func dump_table(table: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for row: Dictionary in _select("SELECT * FROM %s" % table):
		rows.append(_plain_row(table, row))
	return rows


## Copying from another store: writes [param row] (plain values, its own id included) as the source had it.
func insert_raw(table: String, row: Dictionary) -> bool:
	return _insert_rows(table, [row])


## Whether [param table] has no rows.
func is_empty_table(table: String) -> bool:
	var rows: Array[Dictionary] = _select("SELECT COUNT(*) AS count FROM %s" % table)
	return not rows.is_empty() and int(rows[0]["count"]) == 0


## Writes character [param character_id]'s columns and rows from [param data] (no transaction of its own).
func _write_character(character_id: int, data: Dictionary) -> bool:
	var rows: Dictionary = CharacterRows.from_character(data)
	if not _update_row("characters", rows["characters"], character_id):
		return false
	for table: String in StoreSchema.CHARACTER_TABLES:
		if not _execute("DELETE FROM %s WHERE character_id = ?" % table, [character_id]):
			return false
		if not _insert_rows(table, rows[table], { "character_id": character_id }):
			return false
	return true


func _write_account(account_id: int, data: Dictionary) -> bool:
	var rows: Dictionary = CharacterRows.from_account(data)
	if not _update_row("accounts", rows["accounts"], account_id):
		return false
	for table: String in StoreSchema.ACCOUNT_TABLES:
		if not _execute("DELETE FROM %s WHERE account_id = ?" % table, [account_id]):
			return false
		if not _insert_rows(table, rows[table], { "account_id": account_id }):
			return false
	return true


## A character record ({"id", "account_id", "world", "name", "level", "job", "map_id", "data"}) from the first of
## [param rows], or an empty dictionary.
func _read_character(rows: Array[Dictionary]) -> Dictionary:
	if rows.is_empty():
		return { }
	var main: Dictionary = _plain_row("characters", rows[0])
	var character_id: int = int(main["id"])
	var tables: Dictionary = { }
	for table: String in StoreSchema.CHARACTER_TABLES:
		tables[table] = _select_owned(table, "character_id", character_id)
	return {
		"id": character_id,
		"account_id": int(main["account_id"]),
		"world": int(main["world"]),
		"name": str(main["name"]),
		"level": int(main["level"]),
		"job": int(main["job"]),
		"map_id": int(main["map_id"]),
		"data": CharacterRows.to_character(main, tables),
	}


## An account record ({"id", "name", "password_hash", "salt", "data"}; data carries gm and beta) from the first of
## [param rows], or an empty dictionary.
func _read_account(rows: Array[Dictionary]) -> Dictionary:
	if rows.is_empty():
		return { }
	var main: Dictionary = _plain_row("accounts", rows[0])
	var tables: Dictionary = { }
	for table: String in StoreSchema.ACCOUNT_TABLES:
		tables[table] = _select_owned(table, "account_id", int(main["id"]))
	return {
		"id": int(main["id"]),
		"name": str(main["name"]),
		"password_hash": str(main["password_hash"]),
		"salt": str(main["salt"]),
		"data": CharacterRows.to_account(main, tables),
	}


## [param table]'s rows of owner [param owner_id], in primary key order, as plain values.
func _select_owned(table: String, owner_column: String, owner_id: int) -> Array[Dictionary]:
	var key: Array = StoreSchema.TABLES[table].get("key", [])
	var rows: Array[Dictionary] = []
	for row: Dictionary in _select(
		"SELECT * FROM %s WHERE %s = ? ORDER BY %s" % [table, owner_column, ", ".join(PackedStringArray(key))],
		[owner_id],
	):
		rows.append(_plain_row(table, row))
	return rows


## Sets [param values]' columns of [param table]'s row [param id].
func _update_row(table: String, values: Dictionary, id: int) -> bool:
	var kinds: Dictionary[String, String] = StoreSchema.get_kinds(table)
	var assignments: PackedStringArray = []
	var params: Array = []
	for column: String in values:
		assignments.append("%s = ?" % column)
		params.append(_to_db(kinds[column], values[column]))
	params.append(id)
	return _execute("UPDATE %s SET %s WHERE id = ?" % [table, ", ".join(assignments)], params)


## Inserts [param rows] into [param table], each with [param shared]'s columns too.
func _insert_rows(table: String, rows: Array, shared: Dictionary = { }) -> bool:
	if rows.is_empty():
		return true
	var kinds: Dictionary[String, String] = StoreSchema.get_kinds(table)
	var columns: Array = (rows[0] as Dictionary).keys()
	columns.append_array(shared.keys())
	var placeholder: String = "(%s)" % ", ".join(
		PackedStringArray(
			columns.map(
				func(_column: Variant) -> String:
					return "?",
			)
		)
	)
	for start: int in range(0, rows.size(), INSERT_BATCH):
		var batch: Array = rows.slice(start, start + INSERT_BATCH)
		var tuples: PackedStringArray = []
		var params: Array = []
		for row: Dictionary in batch:
			tuples.append(placeholder)
			for column: Variant in columns:
				var value: Variant = shared[column] if shared.has(column) else row.get(column)
				params.append(_to_db(kinds[str(column)], value))
		if not _execute(
			"INSERT INTO %s (%s) VALUES %s" % [table, ", ".join(PackedStringArray(columns)), ", ".join(tuples)],
			params,
		):
			return false
	return true


## [param row] (as the database returned it) with each known column as a plain value.
func _plain_row(table: String, row: Dictionary) -> Dictionary:
	var kinds: Dictionary[String, String] = StoreSchema.get_kinds(table)
	var plain: Dictionary = { }
	for column: Variant in row:
		plain[column] = _from_db(kinds.get(str(column), ""), row[column])
	return plain


## Runs [param work] (true when it worked) in a transaction, rolled back when it fails.
func _in_transaction(work: Callable) -> bool:
	if not _execute("BEGIN"):
		return false
	if not bool(work.call()):
		_execute("ROLLBACK")
		return false
	return _execute("COMMIT")


static func _as_dictionary(value: Variant) -> Dictionary:
	return value if value is Dictionary else { }
