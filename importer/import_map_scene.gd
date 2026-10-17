## Saves converted maps as editable scenes (res://maps/<client>/<id>.tscn, see [method
## MapSceneBuilder.get_scene_path]). A map that already has a scene is skipped, since it may have been edited,
## unless --force is given.
##
## Run with: godot --headless --path <project> --script res://importer/import_map_scene.gd -- <asset root>
##     <map id>... [--force]
extends SceneTree


func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var force: bool = arguments.has("--force")
	var map_ids: Array[int] = []
	for argument: String in arguments.slice(1):
		if argument.is_valid_int():
			map_ids.append(int(argument))
	if arguments.is_empty() or map_ids.is_empty():
		printerr("Usage: -- <asset root> <map id>... [--force]")
		quit(1)
		return
	Assets.root = arguments[0]
	var failed: bool = false
	for map_id: int in map_ids:
		failed = not _import(map_id, force) or failed
	quit(1 if failed else 0)


func _import(map_id: int, force: bool) -> bool:
	var path: String = MapSceneBuilder.get_scene_path(Assets.root, map_id)
	if ResourceLoader.exists(path) and not force:
		print("Skipped %d: %s exists (--force replaces it)." % [map_id, path])
		return true
	var data_path: String = "%s/map/map/%09d.tres" % [Assets.root, map_id]
	var data: MapData = load(data_path) as MapData if ResourceLoader.exists(data_path) else null
	if data == null:
		printerr("Map %d has not been converted (%s)." % [map_id, data_path])
		return false
	var map: MapScene = MapSceneBuilder.build(data)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var scene := PackedScene.new()
	var error: Error = scene.pack(map)
	if error == OK:
		error = ResourceSaver.save(scene, path)
	map.free()
	if error != OK:
		printerr("Couldn't save %s: %s" % [path, error_string(error)])
		return false
	print("Saved %s" % path)
	return true
