## Builds an NPC template's scene from converted [NpcData]: an [Npc] with a [code]Sprite[/code] ([Sprite2D]) and
## an [code]AnimationPlayer[/code] holding each of its animations as keyed frames (texture, origin offset and,
## when the frames set one, opacity), ready to play or to save as an editable scene.
class_name NpcSceneBuilder
extends RefCounted

## Folder of the saved (editable, tracked) NPC scenes, one subfolder per client.
const SCENE_FOLDER: String = "res://npcs"
## Frames are keyed this long before they're due, so a frame shows from the exact tick it's due on despite
## rounding in the key times.
const KEY_LEAD_MS: float = 0.5


## Returns the scene of [param data]; every node is owned by its root, so it can be packed and saved. It
## shows the first standing frame.
static func build(data: NpcData) -> Npc:
	var npc := Npc.new()
	npc.name = &"Npc%07d" % data.id
	npc.template_id = data.id
	npc.actions = data.actions.duplicate()
	npc.action_speeches = data.action_speeches.duplicate(true)
	npc.special_action_count = data.special_action_count
	npc.shop_action = data.shop_action
	npc.speeches = data.speeches.duplicate()
	npc.info = data.info.duplicate(true)
	var sprite := Sprite2D.new()
	sprite.name = &"Sprite"
	sprite.centered = false
	npc.add_child(sprite)
	sprite.owner = npc
	var player := AnimationPlayer.new()
	player.name = &"AnimationPlayer"
	var library := AnimationLibrary.new()
	for action: StringName in data.animations:
		var animation: SpriteAnimationData = data.get_animation(action)
		if animation != null and not animation.frames.is_empty():
			library.add_animation(action, _bake(animation))
	player.add_animation_library(&"", library)
	npc.add_child(player)
	player.owner = npc
	var stand: SpriteAnimationData = data.get_animation(Npc.STAND_ANIMATION)
	if stand != null and not stand.frames.is_empty():
		sprite.texture = stand.frames[0].texture
		sprite.offset = -Vector2(stand.frames[0].origin)
	return npc


## Where the scene of NPC [param npc_id] from [param asset_root]'s client is saved: e.g.
## "res://npcs/cw/0002000.tscn" for "res://assets_cw".
static func get_scene_path(asset_root: String, npc_id: int) -> String:
	return "%s/%s/%07d.tscn" % [SCENE_FOLDER, Assets.get_client_name(asset_root), npc_id]


## Keys [param source]'s frames in playing order (back and forth without repeating the ends for "zigzag"
## animations, like [SpriteAnimationPlayer]); every frame lasts its delay, at least 1 ms.
static func _bake(source: SpriteAnimationData) -> Animation:
	var order: Array[int] = []
	for index: int in source.frames.size():
		order.append(index)
	if int(source.get_property("zigzag", 0)) != 0:
		for index: int in range(source.frames.size() - 2, 0, -1):
			order.append(index)
	var faded: bool = source.frames.any(func(frame: SpriteData) -> bool: return frame.properties.has("a0"))
	var animation := Animation.new()
	var texture_track: int = _add_track(animation, ^"Sprite:texture")
	var offset_track: int = _add_track(animation, ^"Sprite:offset")
	var alpha_track: int = _add_track(animation, ^"Sprite:modulate:a") if faded else -1
	var time_ms: int = 0
	for index: int in order:
		var frame: SpriteData = source.frames[index]
		var key_time: float = maxf(time_ms - KEY_LEAD_MS, 0.0) / 1000.0
		animation.track_insert_key(texture_track, key_time, frame.texture)
		animation.track_insert_key(offset_track, key_time, -Vector2(frame.origin))
		if alpha_track >= 0:
			# Logic-driven frames show their starting opacity (see SpriteAnimationPlayer.get_frame_alpha).
			animation.track_insert_key(alpha_track, key_time, SpriteAnimationPlayer.get_frame_alpha(frame, 0.0))
		time_ms += maxi(frame.delay, 1)
	animation.length = time_ms / 1000.0
	return animation


static func _add_track(animation: Animation, path: NodePath) -> int:
	var track: int = animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, path)
	animation.value_track_set_update_mode(track, Animation.UPDATE_DISCRETE)
	animation.track_set_interpolation_loop_wrap(track, false)
	return track
