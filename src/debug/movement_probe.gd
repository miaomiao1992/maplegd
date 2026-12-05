## Headless movement probe: runs scripted input through a [PlayerMovementController] and prints its state.
##
## Run with: godot --headless --path <project> --script res://debug/movement_probe.gd -- <map id>
extends SceneTree

const TICK_MS: int = 30


func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var map_id: int = int(arguments[0]) if not arguments.is_empty() else 104040000
	var map: MapData = Assets.map(map_id)
	var space := PhysicalSpace.new(map, Assets.physics_constants())
	print(
		"map %d: %d footholds, %d ladders, bounds (%d, %d)-(%d, %d)"
		% [map_id, space.footholds.size(), space.ladder_ropes.size(), space.left, space.top, space.right, space.bottom]
	)
	var portal: PortalData = map.find_portal("sp")
	var controller := PlayerMovementController.new(space)
	controller.place(portal.x, portal.y - 60)
	_run(controller, "fall", 0, 0, 40)
	_run(controller, "walk right", 1, 0, 40)
	_run(controller, "release", 0, 0, 10)
	controller.press_jump()
	_run(controller, "jump in place", 0, 0, 30)
	_run(controller, "walk left", -1, 0, 20)
	controller.press_jump()
	_run(controller, "jump left, holding left", -1, 0, 30)
	controller.press_jump()
	_run(controller, "jump left, released", 0, 0, 30)
	if not space.ladder_ropes.is_empty():
		var ladder: LadderRopeData = space.ladder_ropes[0]
		print(
			"ladder %d: x %d, y %d..%d, upper foothold %s"
			% [ladder.id, ladder.x, ladder.y1, ladder.y2, ladder.has_upper_foothold]
		)
		controller.place(ladder.x, ladder.y2 - 40)
		_run(controller, "fall past the ladder holding up", 0, -1, 10, 1)
		_run(controller, "climb up", 0, -1, 80, 5)
		_run(controller, "stand on top", 0, 0, 5, 1)
		controller.set_input(0, 1)
		controller.press_jump()
		_run(controller, "down-jump", 0, 1, 40, 2)
	quit()


func _run(
	controller: PlayerMovementController,
	label: String,
	horizontal: int,
	vertical: int,
	ticks: int,
	print_every: int = 1,
) -> void:
	print("-- %s" % label)
	for tick: int in ticks:
		controller.set_input(horizontal, vertical)
		controller.work(TICK_MS)
		if tick % print_every != 0 and tick != ticks - 1:
			continue
		print(
			"  %3d  x %9.3f  y %9.3f  vx %8.3f  vy %8.3f  fh %4s  ladder %2s  dist %8.3f  speed %8.3f  action %d%s"
			% [
				tick,
				controller.x,
				controller.y,
				controller.vx,
				controller.vy,
				str(controller.foothold.id) if controller.foothold != null else "-",
				str(controller.ladder_rope.id) if controller.ladder_rope != null else "-",
				controller.foothold_distance,
				controller.foothold_speed,
				MoveAction.get_action(controller.move_action),
				"L" if MoveAction.is_facing_left(controller.move_action) else "R",
			]
		)
