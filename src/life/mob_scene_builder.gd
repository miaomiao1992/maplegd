## Builds a mob template's scene from converted [MobData]: a [Mob] with the template's info, attacks and skills,
## a [code]Sprite[/code] ([Sprite2D]) showing its first standing frame, and an [code]AnimationPlayer[/code]
## holding each of its animations keyed frame by frame (texture, origin offset and the frame's properties:
## its rects, head point, fades, ...), ready to play or to save as an editable scene. The mob reads its
## animations back from there ([method Mob.get_template]).
class_name MobSceneBuilder
extends RefCounted

## Folder of the saved (editable, tracked) mob scenes, one subfolder per client.
const SCENE_FOLDER: String = "res://mobs"


## Returns the scene of [param data]; every node is owned by its root, so it can be packed and saved.
static func build(data: MobData) -> Mob:
	var mob := Mob.new()
	mob.name = &"Mob%07d" % data.id
	mob.template_id = data.id
	mob.info = data.info.duplicate(true)
	# Copies, so a saved scene holds them (with their effect animations) itself.
	for attack: MobAttackData in data.attacks:
		mob.attack_data.append(attack.duplicate(true))
	for skill: MobSkillEntry in data.skills:
		mob.skills.append(skill.duplicate(true))
	var sprite := Sprite2D.new()
	sprite.name = StringName(SpriteAnimationBaker.SPRITE_PATH)
	sprite.centered = false
	mob.add_child(sprite)
	sprite.owner = mob
	var player := AnimationPlayer.new()
	player.name = Mob.ANIMATION_PLAYER_NAME
	var library := AnimationLibrary.new()
	for action: StringName in data.animations:
		var animation: SpriteAnimationData = data.get_animation(action)
		if animation != null and not animation.frames.is_empty():
			library.add_animation(action, SpriteAnimationBaker.bake(animation, false, false, Mob.FRAME_PROPERTIES_PATH))
	player.add_animation_library(&"", library)
	mob.add_child(player)
	player.owner = mob
	var stand: SpriteAnimationData = data.get_animation(&"stand")
	if stand == null:
		stand = data.get_animation(&"fly")
	if stand != null and not stand.frames.is_empty():
		sprite.texture = stand.frames[0].texture
		sprite.offset = -Vector2(stand.frames[0].origin)
	return mob


## Where the scene of mob [param mob_id] from [param asset_root]'s client is saved: e.g.
## "res://mobs/cw/0000003.tscn" for "res://assets_cw".
static func get_scene_path(asset_root: String, mob_id: int) -> String:
	return "%s/%s/%07d.tscn" % [SCENE_FOLDER, Assets.get_client_name(asset_root), mob_id]
