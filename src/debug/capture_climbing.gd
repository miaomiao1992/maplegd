## Captures the player climbing a rope while facing right, then left, to check climbing alignment.
##
## Run with: godot --path <project> --script res://debug/capture_climbing.gd -- <output folder>
extends SceneTree

var _frame: int = 0
var _output: String = "user://screenshots"
var _field: Node2D


func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if not arguments.is_empty():
		_output = arguments[0]
	DirAccess.make_dir_recursive_absolute(_output)
	_field = load("res://debug/movement_test.tscn").instantiate()
	root.add_child(_field)


func _process(_delta: float) -> bool:
	_frame += 1
	var player: Node2D = _field.get(&"player")
	var controller: PlayerMovementController = player.get(&"controller")
	if _frame == 30 or _frame == 90:
		var rope: LadderRopeData = null
		for ladder: LadderRopeData in controller.space.ladder_ropes:
			if not ladder.is_ladder:
				rope = ladder
				break
		var facing_left: bool = _frame == 90
		@warning_ignore("integer_division")
		controller.place(rope.x, (rope.y1 + rope.y2) / 2)
		controller.move_action = MoveAction.make(MoveAction.JUMP, facing_left)
		@warning_ignore("integer_division")
		controller._grab(rope, (rope.y1 + rope.y2) / 2)
	if _frame == 60 or _frame == 120:
		var image: Image = root.get_texture().get_image()
		var center := Vector2i(400, 300)
		image.get_region(Rect2i(center - Vector2i(40, 60), Vector2i(80, 100))).save_png(
			"%s/rope_%s.png" % [_output, "right" if _frame == 60 else "left"]
		)
	return _frame >= 120
