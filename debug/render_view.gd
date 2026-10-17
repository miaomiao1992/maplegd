## Renders a map with the screen centre at a given point and saves the frame, for comparing against a screenshot
## of the official client taken at the same centre (tools/sync_test screenshot).
##
## Run with: godot --path <project> --script res://debug/render_view.gd -- <map id> <centre x> <centre y> <output png>
##     [asset root, default res://assets_alpha] ["nobg" to hide the backgrounds]
extends SceneTree

var _frame: int = 0
var _field: Node2D
var _center := Vector2i.ZERO
var _output: String = ""
var _hide_backgrounds: bool = false


func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	_center = Vector2i(int(arguments[1]), int(arguments[2]))
	_output = arguments[3]
	Assets.root = arguments[4] if arguments.size() > 4 else "res://assets_alpha"
	_hide_backgrounds = arguments.size() > 5 and arguments[5] == "nobg"
	_field = load("res://field/field.gd").new()
	_field.set(&"map_id", int(arguments[0]))
	_field.set(&"show_debug", false)
	root.add_child(_field)


func _process(_delta: float) -> bool:
	_frame += 1
	var camera: Camera2D = _field.get(&"camera")
	if camera != null:
		camera.set_process(false)
		camera.set_physics_process(false)
		camera.position = Vector2(_center)
		camera.reset_physics_interpolation()
	if _hide_backgrounds:
		for container_name: StringName in [&"Backgrounds", &"Foregrounds"]:
			var container: Node = _field.get_node_or_null(NodePath("Content/Map/" + container_name))
			if container != null:
				container.visible = false
	if _frame == 10:
		root.get_texture().get_image().save_png(_output)
		print("saved ", _output)
		return true
	return false
