## Builds an NPC template's scene from converted [NpcData]: an [Npc] with a [code]Sprite[/code] ([Sprite2D]) and
## an [code]AnimationPlayer[/code] holding each of its animations as keyed frames (texture, origin offset and,
## when the frames set one, opacity), ready to play or to save as an editable scene.
class_name NpcSceneBuilder
extends RefCounted

## Folder of the saved (editable, tracked) NPC scenes, one subfolder per client.
const SCENE_FOLDER: String = "res://npcs"


## Returns the scene of [param data]; every node is owned by its root, so it can be packed and saved. It
## shows the first standing frame.
static func build(data: NpcData) -> Npc:
	var npc := Npc.new()
	npc.name = &"Npc%07d" % data.id
	npc.template_id = data.id
	npc.actions = data.actions.duplicate()
	npc.action_speeches = data.action_speeches.map(
		func(lines: Variant) -> Array:
			return Array(lines),
	)
	npc.special_action_count = data.special_action_count
	npc.shop_action = data.shop_action
	npc.speeches.assign(data.speeches)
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
			library.add_animation(action, SpriteAnimationBaker.bake(animation, true, true))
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
