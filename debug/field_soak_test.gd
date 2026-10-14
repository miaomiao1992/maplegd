## Headless soak test: ticks a whole field (player, mobs, NPCs) for a long time and reports where mobs end up.
##
## Field/Mob scripts reference the GameClock autoload, which is only registered once the main loop runs, so
## they are loaded dynamically here instead of being typed.
##
## Run with: godot --headless --path <project> --script res://debug/field_soak_test.gd -- <ticks>
extends SceneTree

const TICK_MS: int = 30

var _field: Node2D


func _initialize() -> void:
	_field = load("res://debug/movement_test.tscn").instantiate()
	_field.set(&"show_debug", false)
	root.add_child(_field)


func _process(_delta: float) -> bool:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var ticks: int = int(arguments[0]) if not arguments.is_empty() else 5000
	_soak(_field, ticks)
	return true


func _soak(field: Node2D, ticks: int) -> void:
	var mobs: Array = field.get(&"mobs")
	var airborne_ticks: int = 0
	var lowest: float = -INF
	var started_usec: int = Time.get_ticks_usec()
	for tick: int in ticks:
		field.call(&"_on_tick")
		for mob: Node2D in mobs:
			var controller: MobMovementController = mob.get(&"controller")
			if controller.foothold == null:
				airborne_ticks += 1
			lowest = maxf(lowest, controller.y)
	var space: PhysicalSpace = field.get(&"space")
	print("ticked %d (%.1f s game time) in %.1f ms: %d mobs, airborne mob-ticks %d, lowest mob y %.1f, map bottom %d" % [
			ticks, ticks * TICK_MS / 1000.0, (Time.get_ticks_usec() - started_usec) / 1000.0, mobs.size(),
			airborne_ticks, lowest, space.bottom])
	for mob: Node2D in mobs:
		var controller: MobMovementController = mob.get(&"controller")
		var data: MobData = mob.get(&"data")
		print("  mob %07d %-5s at (%7.1f, %7.1f) fh %4s action %d" % [data.id,
				MobMovementController.MoveAbility.keys()[controller.move_ability],
				controller.x, controller.y,
				str(controller.foothold.id) if controller.foothold != null else "-",
				MoveAction.get_action(controller.move_action)])
	quit()
