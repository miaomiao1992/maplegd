## Compiles every project script (addons left out) so their GDScript warnings print, as the editor's
## Debugger panel shows them during a run. Warnings only print with the local debugger on, so run it with -d:
## godot --headless -d --path <project> --script res://debug/warnings_check.gd < /dev/null
extends SceneTree

const SKIPPED: Array[String] = ["res://addons", "res://.godot"]


func _initialize() -> void:
	var paths: PackedStringArray = PackedStringArray()
	_collect("res://", paths)
	var failed: int = 0
	for path: String in paths:
		# A fresh load compiles the script again, so its warnings print even when it is cached.
		if ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) == null:
			failed += 1
	print("warnings check: %d scripts, %d failed to compile" % [paths.size(), failed])
	quit(1 if failed > 0 else 0)


func _collect(folder: String, paths: PackedStringArray) -> void:
	if folder.trim_suffix("/") in SKIPPED:
		return
	for file: String in DirAccess.get_files_at(folder):
		# Reloading this running script would break it.
		if file.ends_with(".gd") and folder.path_join(file) != get_script().resource_path:
			paths.append(folder.path_join(file))
	for child: String in DirAccess.get_directories_at(folder):
		_collect(folder.path_join(child), paths)
