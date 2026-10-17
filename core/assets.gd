@tool
## Loads converted client data from [member root] by its client identifiers, caching results.
class_name Assets
extends RefCounted

## Folder holding the converted data; switch it (before loading anything) to use data from another client.
static var root: String = "res://assets"

static var _cache: Dictionary = {}


## Returns the physics constants, or the built-in client defaults when none were converted.
static func physics_constants() -> PhysicsConstants:
	var constants: PhysicsConstants = _load("%s/physics/physics_constants.tres" % root) as PhysicsConstants
	return constants if constants != null else PhysicsConstants.new()


## The rules of map [param map_id]: read from its scene when it has one, else its converted data.
static func map(map_id: int) -> MapData:
	var scene_path: String = MapSceneBuilder.get_scene_path(root, map_id)
	if not ResourceLoader.exists(scene_path):
		return _load(_map_data_path(map_id)) as MapData
	var key: String = scene_path + "#data"
	if not _cache.has(key):
		var scene: MapScene = instantiate_map(map_id)
		_cache[key] = scene.to_data()
		scene.free()
	return _cache[key]


## Returns true when map [param map_id] has a scene or converted data.
static func has_map(map_id: int) -> bool:
	return ResourceLoader.exists(MapSceneBuilder.get_scene_path(root, map_id)) 			or ResourceLoader.exists(_map_data_path(map_id))


## A new instance of map [param map_id]'s scene, built from its converted data when it has no scene; null when
## it has neither.
static func instantiate_map(map_id: int) -> MapScene:
	var scene_path: String = MapSceneBuilder.get_scene_path(root, map_id)
	if ResourceLoader.exists(scene_path):
		var scene: PackedScene = _load(scene_path) as PackedScene
		return scene.instantiate() as MapScene if scene != null else null
	var data: MapData = _load(_map_data_path(map_id)) as MapData
	return MapSceneBuilder.build(data) if data != null else null


static func tile_set(set_name: String) -> MapTileSetData:
	return _load("%s/map/tile/%s.tres" % [root, set_name]) as MapTileSetData


static func object_set(set_name: String) -> MapObjectSetData:
	return _load("%s/map/obj/%s.tres" % [root, set_name]) as MapObjectSetData


static func background_set(set_name: String) -> MapBackgroundSetData:
	return _load("%s/map/back/%s.tres" % [root, set_name]) as MapBackgroundSetData


static func mob(mob_id: int) -> MobData:
	return _load("%s/mob/%07d.tres" % [root, mob_id]) as MobData


static func mob_skill(skill_id: int, level: int) -> MobSkillData:
	return _load("%s/mob_skill/%d_%d.tres" % [root, skill_id, level]) as MobSkillData


static func npc(npc_id: int) -> NpcData:
	return _load("%s/npc/%07d.tres" % [root, npc_id]) as NpcData


## Returns the avatar part for [param item_id] in [param category] ("" for body/head, else e.g. "Hair").
static func avatar_part(category: String, item_id: int) -> AvatarPartData:
	var folder: String = category.to_lower() if not category.is_empty() else "base"
	return _load("%s/character/%s/%08d.tres" % [root, folder, item_id]) as AvatarPartData


static func hit_effects() -> SpriteAnimationSetData:
	return _load("%s/character/afterimage/hit.tres" % root) as SpriteAnimationSetData


static func damage_numbers() -> DamageNumberData:
	return _load("%s/effect/damage_numbers.tres" % root) as DamageNumberData


## Chat balloon style [param style] (e.g. "npc").
static func chat_balloon(style: String) -> ChatBalloonStyleData:
	return _load("%s/ui/chat_balloon/%s.tres" % [root, style]) as ChatBalloonStyleData


## Effects from Effect/BasicEff.img the field plays (e.g. "Teleport").
static func basic_effects() -> SpriteAnimationSetData:
	return _load("%s/effect/basic_effects.tres" % root) as SpriteAnimationSetData


## The visible portals' animations by portal "image" name ("default" for most portals).
static func portal_sprites() -> SpriteAnimationSetData:
	return _load("%s/map/portal.tres" % root) as SpriteAnimationSetData


static func afterimage(afterimage_name: String) -> AfterimageData:
	return _load("%s/character/afterimage/%s.tres" % [root, afterimage_name]) as AfterimageData


static func avatar_layers() -> AvatarLayerData:
	return _load("%s/character/avatar_layers.tres" % root) as AvatarLayerData


static func _map_data_path(map_id: int) -> String:
	return "%s/map/map/%09d.tres" % [root, map_id]


static func _load(path: String) -> Resource:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
		# The editor shows a missing sprite as such (e.g. while a template id is being typed).
		if _cache[path] == null and not Engine.is_editor_hint():
			push_warning("Missing converted asset: %s" % path)
	return _cache[path]
