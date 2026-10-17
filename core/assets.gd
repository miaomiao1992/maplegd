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


static func map(map_id: int) -> MapData:
	return _load("%s/map/map/%09d.tres" % [root, map_id]) as MapData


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


static func _load(path: String) -> Resource:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
		if _cache[path] == null:
			push_warning("Missing converted asset: %s" % path)
	return _cache[path]
