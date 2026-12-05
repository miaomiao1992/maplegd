## Shows damage numbers over a mob and the character on a v83 map and saves a screenshot: a hit, a critical
## hit and a miss on the mob, and a hit taken and a miss on the character.
##
## Run with (not headless): godot --path <project> res://debug/damage_number_test.tscn -- <out.png> [mob id]
## [map] [milliseconds to wait]
extends Node

var _field: Node2D
var _frames: int = 0
var _wait_ms: float = 100.0
var _elapsed_ms: float = 0.0
var _out: String = ""


func _ready() -> void:
	Assets.root = "res://assets_v83"
	ClientRules.client = ClientRules.Client.V83
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	_out = arguments[0] if not arguments.is_empty() else "user://damage_numbers.png"
	var mob_id: int = int(arguments[1]) if arguments.size() > 1 else 1210100
	var map_id: int = int(arguments[2]) if arguments.size() > 2 else 102000000
	_wait_ms = float(arguments[3]) if arguments.size() > 3 else 100.0
	_field = load("res://field/field.gd").new()
	_field.set(&"show_debug", false)
	add_child(_field)
	_field.call(&"load_map", map_id)
	var space: PhysicalSpace = _field.get(&"space")
	var player: Player = _field.get(&"player")
	# Stand the character in the open and the mob 160 px to its left.
	var spot: Array = space.find_foothold_below(int(player.controller.x) + 500, int(player.controller.y) - 5)
	player.controller.place(
		int(player.controller.x) + 500,
		int(spot[1]),
		0.0,
		0.0,
		player.controller.move_action,
		spot[0],
	)
	player.call(&"_track", player.controller)
	var x: int = int(player.controller.x) - 160
	var below: Array = space.find_foothold_below(x, int(player.controller.y) - 5)
	var mob := Mob.new()
	_field.call(&"get_life_container", (below[0] as Foothold).layer).add_child(mob)
	mob.spawn(Assets.mob(mob_id), space, x, below[0], false)
	_field.call(&"add_mob", mob)
	var images: DamageNumberData = Assets.damage_numbers()
	var layer: Node = _field.get(&"damage_number_layer")
	var head: Vector2i = mob.get_damage_number_point(0)
	DamageNumber.show_at(layer, images, 1234, DamageNumber.Style.DEALT, head)
	DamageNumber.show_at(layer, images, 98765, DamageNumber.Style.DEALT, head + Vector2i(0, -70), true)
	DamageNumber.show_at(layer, images, 0, DamageNumber.Style.DEALT, head + Vector2i(-150, 0))
	var top: Vector2i = player.get_damage_number_point()
	DamageNumber.show_at(layer, images, 27, DamageNumber.Style.TAKEN, top)
	DamageNumber.show_at(layer, images, 0, DamageNumber.Style.TAKEN, top + Vector2i(150, 0))
	DamageNumber.show_at(layer, images, 350, DamageNumber.Style.HEALED, top + Vector2i(150, -70))
	print("mob head point %s, character top %s (height %d)" % [head, top, player.avatar.get_height()])


func _process(delta: float) -> void:
	_elapsed_ms += delta * 1000.0
	_frames += 1
	if _elapsed_ms < _wait_ms or _frames < 3:
		return
	var image: Image = null if DisplayServer.get_name() == "headless" else get_viewport().get_texture().get_image()
	if image != null:
		image.save_png(_out)
		print("saved %s" % _out)
	else:
		print("nothing rendered (headless): no screenshot saved")
	get_tree().quit()
