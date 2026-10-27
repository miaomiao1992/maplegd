## Copies a SQLite store ([SqliteStore]) into an empty PostgreSQL one ([PostgresStore]), every row with its own id,
## so ids the data refers to (an account's last selected or journal character) stay right. Run with:
## Godot --headless --path . --script res://server/storage/copy_to_postgres.gd -- <sqlite file>
##     postgres://user:password@host:port/database
## It refuses a database that already has accounts or characters.
extends SceneTree

const TABLES: Array[String] = ["accounts", "characters", "houses", "reports"]
## SQLite's integer flags that are booleans in PostgreSQL.
const BOOL_COLUMNS: Array[String] = ["gm", "beta"]


func _init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if arguments.size() != 2:
		printerr("Pass the SQLite file and the postgres:// URL.")
		quit(1)
		return
	quit(0 if copy(arguments[0], arguments[1]) else 1)


## Copies [param sqlite_path] into [param postgres_url]; false (after an error) when it can't.
static func copy(sqlite_path: String, postgres_url: String) -> bool:
	var source := SqliteStore.new()
	if not source.open(sqlite_path):
		return false
	var target := PostgresStore.new()
	if not target.open(postgres_url):
		source.close()
		return false
	var ok: bool = true
	if not target.is_empty_table("accounts") or not target.is_empty_table("characters"):
		printerr("The PostgreSQL database already has accounts or characters; nothing was copied.")
		ok = false
	for table: String in TABLES if ok else []:
		var rows: Array[Dictionary] = source.dump_table(table)
		for row: Dictionary in rows:
			for column: String in BOOL_COLUMNS:
				if row.has(column):
					row[column] = int(row[column]) != 0
			if not target.insert_raw(table, row):
				ok = false
				break
		print("%s: %d rows" % [table, rows.size()])
	if ok:
		ok = target.sync_sequences()
	source.close()
	target.close()
	print("Copied." if ok else "The copy stopped on an error.")
	return ok
