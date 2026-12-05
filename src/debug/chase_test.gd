## Headless check of how mobs chase the character on a v83 map:
## "up": the character stands on a platform above a provoked mob; logs when the mob jumps and whether it
## reaches the platform.
## "turn": the character stands to one side of a provoked mob, then moves to the other side; logs how long the
## mob's drawn copy takes to start walking toward it.
##
## Run with: godot --headless --path <project> --script res://debug/chase_test.gd -- <mob id> up|turn [ticks]
## [map] [platform foothold id for "up"]
extends SceneTree

var _field: Node2D


func _initialize() -> void:
	Assets.root = "res://assets_v83"
	ClientRules.client = ClientRules.Client.V83


func _process(_delta: float) -> bool:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var mob_id: int = int(arguments[0]) if not arguments.is_empty() else 1210102
	var mode: String = arguments[1] if arguments.size() > 1 else "up"
	var ticks: int = int(arguments[2]) if arguments.size() > 2 else 1000
	var map_id: int = int(arguments[3]) if arguments.size() > 3 else 104040000
	var platform_id: int = int(arguments[4]) if arguments.size() > 4 else 0
	_field = load("res://field/field.gd").new()
	_field.set(&"show_debug", false)
	root.add_child(_field)
	_field.call(&"load_map", map_id)
	var space: PhysicalSpace = _field.get(&"space")
	var player: Node2D = _field.get(&"player")
	var controller: MovementController = player.get(&"controller")
	var ground: Foothold = controller.foothold
	var ground_y: int = int(controller.y)
	var mob_x: int = int(controller.x)
	var player_x: int = mob_x
	var player_y: int = ground_y
	var platform: Foothold = null
	if mode == "up":
		# A floor of another group 50-200 px above the ground the character stands on, wide enough to stand on.
		if platform_id != 0:
			platform = space.get_foothold(platform_id)
			@warning_ignore("integer_division")
			var under: Array = space.find_foothold_below((platform.x1 + platform.x2) / 2, platform.y1 + 5)
			ground = under[0]
			ground_y = int(under[1])
		for foothold: Foothold in space.footholds.values() if platform == null else []:
			var height: int = ground_y - foothold.y1
			if (
					foothold.is_floor() and foothold.group != ground.group and foothold.y1 == foothold.y2 \
						and height >= 50
				and height <= 200 and foothold.x2 - foothold.x1 >= 60
			):
				@warning_ignore("integer_division")
				var below: Array = space.find_foothold_below((foothold.x1 + foothold.x2) / 2, foothold.y1 + 5)
				if below[0] != null and (below[0] as Foothold).group == ground.group:
					platform = foothold
					break
		if platform == null:
			print("no platform above the ground found")
			quit()
			return true
		@warning_ignore("integer_division")
		player_x = (platform.x1 + platform.x2) / 2
		player_y = platform.y1
		mob_x = player_x
		print(
			"platform %d (group %d) at y %d, %d px above the ground (group %d)"
			% [platform.id, platform.group, platform.y1, ground_y - platform.y1, ground.group]
		)
	else:
		player_x = mob_x + 150
	controller.place(
		player_x,
		player_y,
		0.0,
		0.0,
		MoveAction.make(MoveAction.STAND, true),
		platform if platform != null else ground,
	)
	var below_mob: Array = space.find_foothold_below(mob_x, ground_y - 5 if platform == null else player_y + 5)
	var mob: Node2D = load("res://life/mob.gd").new()
	_field.call(&"get_life_container", (below_mob[0] as Foothold).layer).add_child(mob)
	mob.call(&"spawn", Assets.mob(mob_id), space, mob_x, below_mob[0], false)
	_field.call(&"add_mob", mob)
	mob.call(&"provoke", player)
	var mob_controller: MovementController = mob.get(&"playback")
	print(
		"mob %d (ability %d) at %s, character at %s"
		% [
			mob_id,
			(mob.get(&"controller") as MobMovementController).move_ability,
			Vector2i(int(mob_controller.x), int(mob_controller.y)),
			Vector2i(int(controller.x), int(controller.y)),
		]
	)
	var was_on_ground: bool = true
	var moved_at: int = -1
	var last_direction: int = 0
	for tick: int in ticks:
		if mode == "turn" and tick == 200:
			# Move the character to the mob's other side.
			moved_at = tick
			var side: int = -1 if controller.x > mob_controller.x else 1
			controller.place(
				int(mob_controller.x) + side * 150,
				int(mob_controller.y),
				0.0,
				0.0,
				MoveAction.make(MoveAction.STAND, side > 0),
				mob_controller.foothold,
			)
			print("tick %4d: character moved to x %d (mob at %d)" % [tick, int(controller.x), int(mob_controller.x)])
		_field.call(&"_on_tick")
		player.call(&"_process", 0.0)
		mob.call(&"_process", 0.0)
		var on_ground: bool = mob_controller.foothold != null
		if was_on_ground and not on_ground and mob_controller.vy < 0.0:
			print("tick %4d: mob jumps at %s" % [tick, Vector2i(int(mob_controller.x), int(mob_controller.y))])
		if not was_on_ground and on_ground:
			print(
				"tick %4d: mob lands on foothold %d (group %d) at y %d"
				% [tick, mob_controller.foothold.id, mob_controller.foothold.group, int(mob_controller.y)]
			)
		was_on_ground = on_ground
		var direction: int = signi(int(mob_controller.vx))
		if mode == "turn" and direction != last_direction and direction != 0:
			var toward: bool = direction == signi(int(controller.x - mob_controller.x))
			print(
				"tick %4d: mob walks %s (%s the character)%s"
				% [
					tick,
					"right" if direction > 0 else "left",
					"toward" if toward else "away from",
					(", %d ticks after it moved" % (tick - moved_at)) if moved_at >= 0 else "",
				]
			)
			last_direction = direction
	quit()
	return true
