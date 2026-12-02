## Saves converted maps as editable scenes (res://maps/<client>/<id>.tscn, see [method
## MapSceneBuilder.get_scene_path]), with the mobs and NPCs they place saved first as scenes of their own
## (res://mobs/<client>/<id>.tscn, res://npcs/<client>/<id>.tscn) so the map holds instances of them, and its
## layers' Godot tile sets (res://maps/tilesets/<client>/<name>.tres). A map that already has a scene is kept,
## since it may have been edited, unless --force is given (the scenes it uses are still made where missing);
## existing mob and NPC scenes and tile sets are always kept.
##
## The tile sets are in the repository but the padded tile textures they refer to are part of the converted
## client data, which is not: a fresh conversion has none, and the maps fail to load. Both an import and
## [code]--tile-textures[/code] (every converted tile set, no map ids needed) write the missing ones.
##
## Run with: godot --headless --path <project> --script res://importer/import_map_scene.gd -- <asset root>
##     <map id>... [--force]
##     godot --headless --path <project> --script res://importer/import_map_scene.gd -- <asset root>
##     --tile-textures
extends SceneTree


func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var force: bool = arguments.has("--force")
	if arguments.has("--tile-textures"):
		Assets.root = arguments[0]
		quit(0 if _import_every_tile_set() else 1)
		return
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
	var data_path: String = "%s/map/map/%09d.tres" % [Assets.root, map_id]
	var data: MapData = load(data_path) as MapData if ResourceLoader.exists(data_path) else null
	if data == null:
		printerr("Map %d has not been converted (%s)." % [map_id, data_path])
		return false
	# The scenes the map uses come first, also for a map that is kept.
	for spawn: LifeData in data.life:
		if spawn.type == LifeData.Type.NPC and not _import_npc(spawn.template_id):
			return false
		if spawn.type == LifeData.Type.MOB and not _import_mob(spawn.template_id):
			return false
	for layer: MapLayerData in data.layers:
		if not layer.tile_set_name.is_empty() and not _import_tile_set(layer.tile_set_name):
			return false
	var path: String = MapSceneBuilder.get_scene_path(Assets.root, map_id)
	if ResourceLoader.exists(path) and not force:
		print("Kept %d: %s exists (--force replaces it)." % [map_id, path])
		return true
	return _save(MapSceneBuilder.build(data, true), path)


## Saves NPC [param npc_id]'s scene unless it has one (or wasn't converted, which the map then leaves out).
func _import_npc(npc_id: int) -> bool:
	var path: String = NpcSceneBuilder.get_scene_path(Assets.root, npc_id)
	if ResourceLoader.exists(path):
		return true
	var data: NpcData = Assets.npc(npc_id)
	if data == null:
		print("NPC %d has not been converted; maps leave it out." % npc_id)
		return true
	return _save(NpcSceneBuilder.build(data), path)


## Saves mob [param mob_id]'s scene unless it has one (or wasn't converted, which the map then leaves out).
func _import_mob(mob_id: int) -> bool:
	var path: String = MobSceneBuilder.get_scene_path(Assets.root, mob_id)
	if ResourceLoader.exists(path):
		return true
	var data: MobData = Assets.mob(mob_id)
	if data == null:
		print("Mob %d has not been converted; maps leave it out." % mob_id)
		return true
	return _save(MobSceneBuilder.build(data), path)


## Writes the padded tile textures of every tile set this client has in the repository, for a conversion that
## has none of them yet.
func _import_every_tile_set() -> bool:
	var folder: String = "%s/%s" % [MapTileSetBuilder.SCENE_FOLDER, Assets.get_client_name(Assets.root)]
	var names: PackedStringArray = ResourceLoader.list_directory(folder)
	if names.is_empty():
		printerr("No tile sets in %s." % folder)
		return false
	var ok: bool = true
	for name: String in names:
		if name.ends_with(".tres"):
			ok = _import_tile_set(name.get_basename()) and ok
	return ok


## Saves Map/Tile set [param set_name]'s Godot tile set unless it has one (or wasn't converted). A tile set
## that is already there still gets its padded textures written when the asset root has none: the tile set is
## tracked, the textures it points at are converted data.
func _import_tile_set(set_name: String) -> bool:
	var path: String = MapTileSetBuilder.get_tile_set_path(Assets.root, set_name)
	var texture_folder: String = MapTileSetBuilder.get_texture_folder(Assets.root, set_name)
	if ResourceLoader.exists(path):
		# The folder being there at all means this asset root has had its textures written: a tile set whose
		# sprites are all evenly sized needs none, and gets an empty folder so it isn't looked at again.
		if DirAccess.dir_exists_absolute(texture_folder):
			return true
		var textures: MapTileSetData = Assets.tile_set(set_name)
		if textures == null:
			return true
		MapTileSetBuilder.build(textures, texture_folder)
		DirAccess.make_dir_recursive_absolute(texture_folder)
		print("Wrote the padded tile textures of %s" % set_name)
		return true
	var data: MapTileSetData = Assets.tile_set(set_name)
	if data == null:
		print("Tile set %s has not been converted; its tiles stay nodes." % set_name)
		return true
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var error: Error = ResourceSaver.save(MapTileSetBuilder.build(data, texture_folder), path)
	if error != OK:
		printerr("Couldn't save %s: %s" % [path, error_string(error)])
		return false
	print("Saved %s" % path)
	return true


## Packs [param scene_root] into a scene at [param path] and frees it.
func _save(scene_root: Node, path: String) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var scene := PackedScene.new()
	var error: Error = scene.pack(scene_root)
	if error == OK:
		error = ResourceSaver.save(scene, path)
	scene_root.free()
	if error != OK:
		printerr("Couldn't save %s: %s" % [path, error_string(error)])
		return false
	print("Saved %s" % path)
	return true
