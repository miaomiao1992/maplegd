## Ticks an avatar standing on v83 data and logs its body frame order and face changes: blinks, and the "hit"
## face shown for 1.5 s at 5 s.
##
## Run with: godot --headless --path <project> res://debug/avatar_animation_test.tscn -- [action] [seconds]
extends Node

const TICK_MS: int = 30
const HIT_AT_MS: int = 5000


func _ready() -> void:
	Assets.root = "res://assets_v83"
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var action: StringName = StringName(arguments[0]) if not arguments.is_empty() else &"stand1"
	var duration_ms: int = int(float(arguments[1]) * 1000.0) if arguments.size() > 1 else 12000
	var avatar := Avatar.new()
	add_child(avatar)
	var parts: Array[AvatarPartData] = []
	var player := Player.new()
	for entry: Array in player.look:
		parts.append(Assets.avatar_part(entry[0], entry[1]))
	player.free()
	avatar.set_parts(parts, Assets.avatar_layers())
	avatar.show_action(action, true)
	var body_frames: PackedStringArray = []
	var face: String = ""
	var hit_shown: bool = false
	for time_ms: int in range(0, duration_ms, TICK_MS):
		if time_ms >= HIT_AT_MS and not hit_shown:
			hit_shown = true
			avatar.set_expression(FaceExpression.HIT, 1500)
		var shown: String = "%s %d" % [avatar.face_expression.get_action_name(), avatar.face_expression.frame_index]
		if shown != face:
			print("%5d ms: face %s" % [time_ms, shown])
			face = shown
		if body_frames.is_empty() or body_frames[-1] != str(avatar.frame_index):
			body_frames.append(str(avatar.frame_index))
		avatar.advance(TICK_MS)
	print("%s frames: %s" % [action, " ".join(body_frames)])
	get_tree().quit()
