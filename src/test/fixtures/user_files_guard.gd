## Keeps the player's own settings files as they were. Some windows save to
## fixed user:// paths when they enter the tree (window placement, quest
## helper, the saved login ID), and those paths are constants the tests can't
## redirect. GUT's pre-run hook ([code]pre_run.gd[/code]) calls [method save],
## its post-run hook ([code]post_run.gd[/code]) calls [method restore].
##
## The backup lives on disk under [constant BACKUP_DIR] until the restore, so
## a run that crashed (or didn't compile) is repaired by the next run's
## [method save] when that comes within [constant LEFTOVER_MAX_AGE_S].
extends RefCounted

## The constant paths game code writes on its own (ui/window_placement.gd,
## ui/quest_helper.gd, login/title_window.gd, core/game_options.gd).
const GUARDED: Array[String] = [
	"user://ui_windows.cfg",
	"user://quest_helper.cfg",
	"user://login.cfg",
	"user://options.cfg",
]
const BACKUP_DIR: String = "user://gut_tmp/user_files_backup"
## Written last by [method save]: a backup without it is incomplete.
const COMPLETE_MARK: String = "complete"
## Marks a guarded file that didn't exist when the backup was taken.
const MISSING_SUFFIX: String = ".missing"
## A crashed run's backup is restored only this soon after (seconds).
const LEFTOVER_MAX_AGE_S: int = 600


## Backs up every guarded file. A backup a crashed run left is restored first
## when it is recent; an older one is dropped, since the player may have
## changed their settings since then.
static func save() -> void:
	var mark: String = _backup_path(COMPLETE_MARK)
	if FileAccess.file_exists(mark):
		var age: int = int(Time.get_unix_time_from_system()) - FileAccess.get_modified_time(mark)
		if age <= LEFTOVER_MAX_AGE_S:
			restore()
		else:
			push_warning("Dropped a %d s old settings backup a crashed test run left." % age)
	_clear_backup()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BACKUP_DIR))
	for path: String in GUARDED:
		if FileAccess.file_exists(path):
			_write(_backup_path(path.get_file()), FileAccess.get_file_as_bytes(path))
		else:
			_write(_backup_path(path.get_file() + MISSING_SUFFIX), PackedByteArray())
	_write(_backup_path(COMPLETE_MARK), PackedByteArray())


## Deletes every guarded file (after [method save]): the run starts from the defaults.
static func clear() -> void:
	if not FileAccess.file_exists(_backup_path(COMPLETE_MARK)):
		return
	for path: String in GUARDED:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Puts every guarded file back as backed up (deleting one that didn't exist)
## and removes the backup.
static func restore() -> void:
	if not FileAccess.file_exists(_backup_path(COMPLETE_MARK)):
		_clear_backup()
		return
	for path: String in GUARDED:
		var backup: String = _backup_path(path.get_file())
		if FileAccess.file_exists(backup):
			var before: PackedByteArray = FileAccess.get_file_as_bytes(backup)
			if not FileAccess.file_exists(path) or FileAccess.get_file_as_bytes(path) != before:
				_write(path, before)
		elif FileAccess.file_exists(_backup_path(path.get_file() + MISSING_SUFFIX)):
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_clear_backup()


static func _backup_path(file_name: String) -> String:
	return "%s/%s" % [BACKUP_DIR, file_name]


static func _write(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Couldn't write %s." % path)
		return
	file.store_buffer(bytes)
	file.close()


static func _clear_backup() -> void:
	var directory := DirAccess.open(BACKUP_DIR)
	if directory == null:
		return
	for file_name: String in directory.get_files():
		directory.remove(file_name)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BACKUP_DIR))
