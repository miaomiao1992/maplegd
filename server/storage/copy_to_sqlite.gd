## Copies a PostgreSQL store ([PostgresStore], the Docker server's) into an empty SQLite one ([SqliteStore], e.g. the
## editor's in-process server at user://local.db), every row with its own id. The reverse of copy_to_postgres.gd.
## Run with:
## Godot --headless --path . --script res://server/storage/copy_to_sqlite.gd --
##     postgres://user:password@host:port/database
##     <sqlite file>
## It refuses a SQLite file that already has accounts or characters (copy into a new file, then swap it in).
extends SceneTree


func _init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if arguments.size() != 2:
		printerr("Pass the postgres:// URL and the SQLite file.")
		quit(1)
		return
	quit(0 if copy(arguments[0], arguments[1]) else 1)


## Copies [param postgres_url] into [param sqlite_path]; false (after an error) when it can't.
static func copy(postgres_url: String, sqlite_path: String) -> bool:
	var source := PostgresStore.new()
	if not source.open(postgres_url):
		return false
	var target := SqliteStore.new()
	if not target.open(sqlite_path):
		source.close()
		return false
	var ok: bool = true
	if not target.is_empty_table("accounts") or not target.is_empty_table("characters"):
		printerr("The SQLite file already has accounts or characters; nothing was copied.")
		ok = false
	for table: String in StoreSchema.TABLES:
		if not ok or table == "meta":
			continue
		var rows: Array[Dictionary] = source.dump_table(table)
		for row: Dictionary in rows:
			if not target.insert_raw(table, row):
				ok = false
				break
		print("%s: %d rows" % [table, rows.size()])
	source.close()
	target.close()
	print("Copied." if ok else "The copy stopped on an error.")
	return ok
