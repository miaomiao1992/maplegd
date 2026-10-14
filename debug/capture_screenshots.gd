## Runs the movement test scene with scripted input and saves screenshots, then quits.
##
## Run with: godot --path <project> --script res://debug/capture_screenshots.gd -- <output folder>
extends SceneTree

## Frame at which each step happens: [frame, action name ("" = none), pressed, screenshot name].
const STEPS: Array = [
	[90, "", false, "01_spawn"],
	[100, "move_right", true, ""],
	[160, "", false, "02_walking_right"],
	[170, "jump", true, ""],
	[176, "jump", false, ""],
	[182, "", false, "03_jumping"],
	[230, "move_right", false, ""],
	[240, "move_left", true, ""],
	[300, "", false, "04_walking_left"],
	[310, "move_left", false, ""],
	[311, "move_down", true, ""],
	[340, "", false, "05_prone"],
	[345, "move_down", false, ""],
]
const LAST_FRAME: int = 360

var _frame: int = 0
var _output: String = "user://screenshots"


func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if not arguments.is_empty():
		_output = arguments[0]
	DirAccess.make_dir_recursive_absolute(_output)
	var scene: Node = load("res://debug/movement_test.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene


func _process(_delta: float) -> bool:
	_frame += 1
	for step: Array in STEPS:
		if step[0] != _frame:
			continue
		if not (step[1] as String).is_empty():
			if step[2]:
				Input.action_press(step[1])
			else:
				Input.action_release(step[1])
			if step[1] == "jump" and step[2]:
				var event := InputEventAction.new()
				event.action = &"jump"
				event.pressed = true
				Input.parse_input_event(event)
		if not (step[3] as String).is_empty():
			root.get_texture().get_image().save_png("%s/%s.png" % [_output, step[3]])
	return _frame >= LAST_FRAME
