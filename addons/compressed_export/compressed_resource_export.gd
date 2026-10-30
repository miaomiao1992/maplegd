@tool
## Exports every .tres and .tscn as a compressed binary resource instead of Godot's plain binary conversion.
##
## The converted data (avatar parts, maps, items) is very repetitive: about 306 MB as plain binary, about 35 MB
## compressed. Each file is loaded, saved with [constant ResourceSaver.FLAG_COMPRESS] and added to the pack under
## .godot/exported/compressed/, remapped from its original path, so res:// and uid:// paths still load it. A file
## that fails to load or save falls back to Godot's own conversion.
extends EditorExportPlugin

const EXTENSIONS: Array[String] = ["tres", "tscn"]
## Where each file is saved before it is read back into the pack (must end in .res for the binary saver).
const TEMP_PATH: String = "user://compressed_export.tmp.res"
const EXPORTED_DIR: String = "res://.godot/exported/compressed/"

var _compressed_count: int = 0
var _fallback_count: int = 0
var _packed_bytes: int = 0


func _get_name() -> String:
	return "CompressedResourceExport"


func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	_compressed_count = 0
	_fallback_count = 0
	_packed_bytes = 0


func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
	if path.get_extension() not in EXTENSIONS:
		return
	var bytes: PackedByteArray = _compress(path)
	if bytes.is_empty():
		_fallback_count += 1
		push_warning("Compressed export: kept Godot's conversion for %s" % path)
		return
	var exported_path: String = EXPORTED_DIR + "%s-%s.res" % [path.md5_text(), path.get_file().get_basename()]
	add_file(exported_path, bytes, true)
	_compressed_count += 1
	_packed_bytes += bytes.size()


func _export_end() -> void:
	DirAccess.remove_absolute(TEMP_PATH)
	print(
		(
			"Compressed export: %d resources, %.1f MB (%d left to Godot's conversion)"
			% [_compressed_count, _packed_bytes / 1048576.0, _fallback_count]
		)
	)


## [param path] saved as a compressed binary resource, or an empty array when it can't be loaded or saved.
func _compress(path: String) -> PackedByteArray:
	var resource: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if resource == null:
		return PackedByteArray()
	var flags: int = ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_OMIT_EDITOR_PROPERTIES
	if ResourceSaver.save(resource, TEMP_PATH, flags) != OK:
		return PackedByteArray()
	var uid: int = ResourceLoader.get_resource_uid(path)
	if uid != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(TEMP_PATH, uid)
	return FileAccess.get_file_as_bytes(TEMP_PATH)
