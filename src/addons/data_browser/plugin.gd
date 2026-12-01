@tool
## Adds the Data screen (data_browser_dock.tscn), a main-screen tab beside 2D / 3D / Script: a searchable, sortable
## table of the converted client data.
extends EditorPlugin

const SCREEN_SCENE: PackedScene = preload("res://addons/data_browser/data_browser_dock.tscn")

var _screen: Control


func _enter_tree() -> void:
	_screen = SCREEN_SCENE.instantiate()
	_screen.set(&"plugin_owned", true)
	EditorInterface.get_editor_main_screen().add_child(_screen)
	_make_visible(false)


func _exit_tree() -> void:
	if _screen != null:
		_screen.queue_free()
		_screen = null


func _has_main_screen() -> bool:
	return true


func _make_visible(visible: bool) -> void:
	if _screen != null:
		_screen.visible = visible


func _get_plugin_name() -> String:
	return "Data"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon(&"Grid", &"EditorIcons")
