@tool
## Registers the export plugin that writes .tres and .tscn files as compressed binary resources
## (compressed_resource_export.gd).
extends EditorPlugin

const EXPORT_PLUGIN: GDScript = preload("res://addons/compressed_export/compressed_resource_export.gd")

var _export_plugin: EditorExportPlugin


func _enter_tree() -> void:
	_export_plugin = EXPORT_PLUGIN.new()
	add_export_plugin(_export_plugin)


func _exit_tree() -> void:
	if _export_plugin != null:
		remove_export_plugin(_export_plugin)
		_export_plugin = null
