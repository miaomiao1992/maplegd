## Headless check of mob attacks: spawns a mob next to the player on a v83 map, provokes it, ticks the field
## and logs the mob's actions and the hits the player takes.
##
## Run with: godot --headless --path <project> --script res://debug/mob_attack_test.gd -- <mob id> [ticks] [map]
## [mob HP percent] [attack]. With "attack" the character holds the attack key, facing the mob.
extends SceneTree

var _field: Node2D


func _initialize() -> void:
	Assets.root = "res://assets_v83"
	ClientRules.client = ClientRules.Client.V83


func _process(_delta: float) -> bool:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var mob_id: int = int(arguments[0]) if not arguments.is_empty() else 9300003
	var ticks: int = int(arguments[1]) if arguments.size() > 1 else 600
	var map_id: int = int(arguments[2]) if arguments.size() > 2 else 102000000
	_field = load("res://field/field.gd").new()
	_field.set(&"show_debug", false)
	_field.set(&"player_weapon", 1302000)
	root.add_child(_field)
	_field.call(&"load_map", map_id)
	var player: Node2D = _field.get(&"player")
	var body_attack: Object = player.get(&"body_attack")
	var controller: MovementController = player.get(&"controller")
	var space: PhysicalSpace = _field.get(&"space")
	var distance: int = 60 if arguments.size() > 4 and arguments[4] == "attack" else 150
	var below: Array = space.find_foothold_below(int(controller.x) - distance, int(controller.y) - 50)
	var mob: Node2D = load("res://life/mob.gd").new()
	_field.call(&"get_life_container", (below[0] as Foothold).layer).add_child(mob)
	mob.call(&"spawn", Assets.mob(mob_id), space, int(controller.x) - distance, below[0], false)
	_field.call(&"add_mob", mob)
	mob.call(&"provoke", player)
	if arguments.size() > 3:
		mob.get(&"server").set(&"hp_percent", int(arguments[3]))
	var holding: bool = false
	if arguments.size() > 4 and arguments[4] == "attack":
		# Face the mob (it stands to the left) and hold the attack key.
		controller.move_action = MoveAction.make(MoveAction.STAND, true)
		holding = true
	var last_hp: int = int(mob.get(&"server").get(&"hp"))
	var last_avatar_action: StringName = &""
	var last_action: int = -2
	var last_mob_count: int = 0
	var shown_effects: Dictionary = { }
	for tick: int in ticks:
		var timer_before: int = body_attack.get(&"timer_ms")
		# A held attack key repeats about once a tick.
		if holding:
			player.call(&"request_attack")
		_field.call(&"_on_tick")
		# One drawn frame per tick, so shown positions follow the movement.
		player.call(&"_process", 0.0)
		mob.call(&"_process", 0.0)
		var action: int = mob.get(&"action")
		var mob_count: int = (_field.get(&"mobs") as Array).size()
		var avatar_action: StringName = player.get(&"avatar").get(&"action")
		if avatar_action != last_avatar_action and str(avatar_action).begins_with("s") and avatar_action != &"stand1":
			print("tick %4d: player attacks with %s" % [tick, avatar_action])
		last_avatar_action = avatar_action
		if is_instance_valid(mob) and mob.get(&"server") != null and int(mob.get(&"server").get(&"hp")) != last_hp:
			last_hp = int(mob.get(&"server").get(&"hp"))
			print(
				"tick %4d: mob HP %d, action %d, avatar %s"
				% [tick, last_hp, mob.get(&"action"), player.get(&"avatar").get(&"action")]
			)
		if not is_instance_valid(mob) or not (_field.get(&"mobs") as Array).has(mob):
			print("tick %4d: mob removed" % tick)
			break
		if mob_count != last_mob_count:
			print("tick %4d: %d mobs in the field" % [tick, mob_count])
			last_mob_count = mob_count
		if action != last_action:
			print(
				"tick %4d: mob action %d at %s, player at %s"
				% [tick, action, mob.get(&"shown_position"), player.get(&"shown_position")]
			)
			last_action = action
		if int(body_attack.get(&"timer_ms")) > timer_before:
			print(
				"tick %4d: player hit, v (%.2f, %.2f) impact queued %s"
				% [tick, controller.vx, controller.vy, controller.impact_requested]
			)
		_log_effects(tick, shown_effects, mob, player)
	quit()
	return true


## Logs effects on the mob and the player, and projectile sprites, as they appear. Classes are told apart by
## script, since referencing them here would compile them before the autoloads exist.
func _log_effects(tick: int, shown: Dictionary, mob: Node2D, player: Node2D) -> void:
	var effect_script: Script = load("res://core/one_shot_effect.gd")
	var sprite_script: Script = load("res://core/sprite_animation_player.gd")
	var nodes: Array[Node] = mob.get_children() + player.get_children() + mob.get_parent().get_children()
	for node: Node in nodes:
		var is_effect: bool = node.get_script() == effect_script
		var is_projectile: bool = node.get_script() == sprite_script and node.get_parent() == mob.get_parent()
		if shown.has(node) or not (is_effect or is_projectile):
			continue
		shown[node] = true
		var animation: SpriteAnimationData = node.get(&"animation")
		print(
			"tick %4d: %s %s on %s at %s, %d frames, scale %s, rotation %.1f"
			% [
				tick,
				"effect" if is_effect else "projectile",
				animation.resource_path.get_file(),
				node.get_parent().name,
				(node as Node2D).position,
				animation.frames.size(),
				(node as Node2D).scale,
				rad_to_deg((node as Node2D).rotation),
			]
		)
