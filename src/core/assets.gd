@tool
## Loads converted client data from [member root] by its client identifiers, caching results.
class_name Assets
extends RefCounted

## Asset roots are named this, then the client.
const ASSET_ROOT_PREFIX: String = "assets_"
## Classic World's converted data (the game's own).
const CW_ROOT: String = "res://assets_cw"
## v83's converted data (the v83 comparisons and replays).
const V83_ROOT: String = "res://assets_v83"

## Folder holding the converted data; switch it (before loading anything) to use data from another client.
static var root: String = CW_ROOT

static var _cache: Dictionary = { }
## Sound folder (under [member root]) → its file names, for [method has_exact_sound]; dropped with the field cache.
static var _sound_folders: Dictionary[String, PackedStringArray] = { }
## The field generation each cache entry was last used in (see [method begin_field]).
static var _used: Dictionary[String, int] = { }
static var _generation: int = 0

## Cache entries under these folders (relative to [member root]) or paths belong to the field that uses them:
## [method evict_unused] drops them once a new field no longer does. CW streams per field the same way (Phase 3 audit
## HLT-02). Items, skills, characters, UI and effects stay (small, and used everywhere).
const FIELD_FOLDERS: Array[String] = [
	"map/",
	"mob/",
	"npc/",
	"reactor/",
	"sound/Bgm",
	"sound/Mob/",
	"sound/Reactor/",
	"mob_skill/",
]
const FIELD_PATHS: Array[String] = ["res://maps/", "res://mobs/", "res://npcs/"]
## The body whose image holds the action table ([method avatar_action_table]).
const ACTION_TABLE_BODY: int = 2000


## Returns the physics constants, or the built-in client defaults when none were converted.
static func physics_constants() -> PhysicsConstants:
	var constants: PhysicsConstants = _load("%s/physics/physics_constants.tres" % root) as PhysicsConstants
	return constants if constants != null else PhysicsConstants.new()


## The template map an instanced map id copies (FieldGeneratorData), or [param map_id] itself: every map lookup
## reads the template (decomp/spec/field.md "Ships and instanced maps" 1).
static func get_map_template(map_id: int) -> int:
	var generator: FieldGeneratorData = field_generator()
	return generator.get_template(map_id) if generator != null else map_id


## The character creation rules (Etc/MakeCharInfo.img, Etc/ForbiddenName.img), or null when not converted.
static func creation_rules() -> CreationRules:
	return _load("%s/login/creation_rules.tres" % root, false) as CreationRules


## The instanced maps (Map/Map/FieldGenerator.img), or null when not converted.
static func field_generator() -> FieldGeneratorData:
	return _load("%s/map/field_generator.tres" % root, false) as FieldGeneratorData


## The rules of map [param map_id] (an instance reads its template's): read from its scene when it has one, else its
## converted data.
static func map(map_id: int) -> MapData:
	map_id = get_map_template(map_id)
	var scene_path: String = MapSceneBuilder.get_scene_path(root, map_id)
	if not ResourceLoader.exists(scene_path):
		return _load(_map_data_path(map_id)) as MapData
	var key: String = scene_path + "#data"
	_used[key] = _generation
	if not _cache.has(key):
		var scene: MapScene = instantiate_map(map_id)
		_cache[key] = scene.to_data()
		scene.free()
	return _cache[key]


## Map [param map_id]'s converted data as the converter wrote it (its scene ignored), or null.
static func map_data(map_id: int) -> MapData:
	return _load(_map_data_path(get_map_template(map_id)), false) as MapData


## The login screen's map (the converter's --login output), or null when it isn't converted.
static func login_map() -> MapData:
	return _load("%s/map/login.tres" % root, false) as MapData


## The Cash Shop preview's map (its stage, the pet's walk), or null when it isn't converted.
static func cash_shop_preview_map() -> MapData:
	return _load("%s/map/cash_shop_preview.tres" % root, false) as MapData


## Returns true when map [param map_id] has a scene or converted data.
static func has_map(map_id: int) -> bool:
	map_id = get_map_template(map_id)
	return (
		ResourceLoader.exists(MapSceneBuilder.get_scene_path(root, map_id))
		or ResourceLoader.exists(_map_data_path(map_id))
	)


## A new instance of map [param map_id]'s scene, built from its converted data when it has no scene; null when
## it has neither.
static func instantiate_map(map_id: int) -> MapScene:
	map_id = get_map_template(map_id)
	var scene_path: String = MapSceneBuilder.get_scene_path(root, map_id)
	if ResourceLoader.exists(scene_path):
		var scene: PackedScene = _load(scene_path) as PackedScene
		return scene.instantiate() as MapScene if scene != null else null
	var data: MapData = _load(_map_data_path(map_id)) as MapData
	return MapSceneBuilder.build(data) if data != null else null


static func tile_set(set_name: String) -> MapTileSetData:
	return _load("%s/map/tile/%s.tres" % [root, set_name]) as MapTileSetData


## The Godot tile set of Map/Tile set [param set_name]: its saved one, else built from the converted set; null
## when it has neither.
static func tile_map_set(set_name: String) -> TileSet:
	var path: String = MapTileSetBuilder.get_tile_set_path(root, set_name)
	if ResourceLoader.exists(path):
		return _load(path) as TileSet
	var key: String = path + "#built"
	_used[key] = _generation
	if not _cache.has(key):
		var data: MapTileSetData = tile_set(set_name)
		_cache[key] = MapTileSetBuilder.build(data) if data != null else null
	return _cache[key]


static func object_set(set_name: String) -> MapObjectSetData:
	return _load("%s/map/obj/%s.tres" % [root, set_name]) as MapObjectSetData


static func background_set(set_name: String) -> MapBackgroundSetData:
	return _load("%s/map/back/%s.tres" % [root, set_name]) as MapBackgroundSetData


## Character skill [param skill_id], or null when it wasn't converted.
static func skill(skill_id: int) -> SkillData:
	return _load("%s/skill/%07d.tres" % [root, skill_id]) as SkillData


## Job [param job]'s skill book, or null when it wasn't converted.
static func skill_book(job: int) -> SkillBookData:
	return _load("%s/skill/book_%03d.tres" % [root, job]) as SkillBookData


## Item [param item_id] (Consume, Install, Etc or Special), or null when it wasn't converted.
static func item(item_id: int) -> ItemData:
	return _load("%s/item/%08d.tres" % [root, item_id]) as ItemData


## The arrow or throwing star [param item_id], or null when it wasn't converted.
static func bullet(item_id: int) -> BulletData:
	return _load("%s/item/bullet/%08d.tres" % [root, item_id]) as BulletData


static func mob(mob_id: int) -> MobData:
	return _load("%s/mob/%07d.tres" % [root, mob_id]) as MobData


static func mob_skill(skill_id: int, level: int) -> MobSkillData:
	return _load("%s/mob_skill/%d_%d.tres" % [root, skill_id, level]) as MobSkillData


## Sound [param sound_name] ("Bgm00/FloralLife", as a map's info/bgm names it), or null when it isn't converted.
static func sound(sound_name: String) -> AudioStream:
	for extension: String in ["mp3", "wav"]:
		var path: String = "%s/sound/%s.%s" % [root, sound_name, extension]
		if ResourceLoader.exists(path):
			return _load(path) as AudioStream
	return null


## Whether sound [param sound_name] exists with exactly this letter case (the client's WZ lookups are case-sensitive;
## Windows' file system isn't): Drain's "use" never plays as "Use" (Phase 3 audit AUD-06).
static func has_exact_sound(sound_name: String) -> bool:
	var path: String = "%s/sound/%s" % [root, sound_name]
	var file_name: String = path.get_file()
	var folder: String = path.get_base_dir()
	if not _sound_folders.has(folder):
		var names := PackedStringArray()
		if DirAccess.dir_exists_absolute(folder):
			names = ResourceLoader.list_directory(folder)
		_sound_folders[folder] = names
	for name: String in _sound_folders[folder]:
		if name.get_basename() == file_name or name.get_basename().get_basename() == file_name:
			return true
	return false


## Quest [param quest_id]'s data, or null.
static func quest(quest_id: int) -> QuestData:
	return _load("%s/quest/%d.tres" % [root, quest_id], false) as QuestData


## Every quest's id and the NPCs' quests, or null when quests aren't converted.
static func quest_index() -> QuestIndexData:
	return _load("%s/quest/index.tres" % root, false) as QuestIndexData


## Reactor [param reactor_id]'s template image (Reactor/<id>.img), or null.
static func reactor(reactor_id: int) -> UiLayoutData:
	return _load("%s/reactor/%07d.tres" % [root, reactor_id]) as UiLayoutData


static func pet(pet_id: int) -> PetData:
	return _load("%s/pet/%07d.tres" % [root, pet_id]) as PetData


## The house pets' Roam Freely behavior tree (Etc/HousingPetBehavior.img), or null when not converted.
static func housing_pet_behavior() -> PetBehaviorData:
	return _load("%s/pet/housing_behavior.tres" % root, false) as PetBehaviorData


static func pet_equip(item_id: int) -> PetEquipData:
	return _load("%s/pet_equip/%08d.tres" % [root, item_id]) as PetEquipData


static func npc(npc_id: int) -> NpcData:
	return _load("%s/npc/%07d.tres" % [root, npc_id]) as NpcData


## Transformation [param morph_id] (Morph/<id>.img), or null when it isn't converted.
static func morph(morph_id: int) -> MorphData:
	return _load("%s/morph/%04d.tres" % [root, morph_id]) as MorphData


## A new instance of NPC [param npc_id]'s scene, built from its converted data when it has no scene; null when
## it has neither. [param for_saving] keeps the scene's own state with the instance, so a scene saved with it
## stores only what was changed on the instance.
static func instantiate_npc(npc_id: int, for_saving: bool = false) -> Npc:
	var scene_path: String = NpcSceneBuilder.get_scene_path(root, npc_id)
	if ResourceLoader.exists(scene_path):
		var scene: PackedScene = _load(scene_path) as PackedScene
		var edit_state: PackedScene.GenEditState = (
			PackedScene.GEN_EDIT_STATE_INSTANCE if for_saving else PackedScene.GEN_EDIT_STATE_DISABLED
		)
		return scene.instantiate(edit_state) as Npc if scene != null else null
	var data: NpcData = npc(npc_id)
	return NpcSceneBuilder.build(data) if data != null else null


## A new instance of mob [param mob_id]'s scene, built from its converted data when it has no scene; null when
## it has neither. [param for_saving] keeps the scene's own state with the instance (see [method instantiate_npc]).
static func instantiate_mob(mob_id: int, for_saving: bool = false) -> Mob:
	var scene_path: String = MobSceneBuilder.get_scene_path(root, mob_id)
	if ResourceLoader.exists(scene_path):
		var scene: PackedScene = _load(scene_path) as PackedScene
		var edit_state: PackedScene.GenEditState = (
			PackedScene.GEN_EDIT_STATE_INSTANCE if for_saving else PackedScene.GEN_EDIT_STATE_DISABLED
		)
		return scene.instantiate(edit_state) as Mob if scene != null else null
	var data: MobData = mob(mob_id)
	return MobSceneBuilder.build(data) if data != null else null


## The client an asset root holds, named after it: "cw" for "res://assets_cw" (editable scenes made from it are
## kept per client).
static func get_client_name(asset_root: String) -> String:
	return asset_root.trim_suffix("/").get_file().trim_prefix(ASSET_ROOT_PREFIX)


## Returns the avatar part for [param item_id] in [param category] ("" for body/head, else e.g. "Hair").
static func avatar_part(category: String, item_id: int) -> AvatarPartData:
	var folder: String = category.to_lower() if not category.is_empty() else "base"
	return _load("%s/character/%s/%08d.tres" % [root, folder, item_id]) as AvatarPartData


## The body image every character's action table is read from (Character/00002000.img): an action's frames, delays
## and piece list come from it whatever skin is worn (animation-and-effects.md 1, 3; only a few skins carry the
## 2nd-job actions). Null when it isn't converted.
static func avatar_action_table() -> AvatarPartData:
	return avatar_part("", ACTION_TABLE_BODY)


static func hit_effects() -> SpriteAnimationSetData:
	return _load("%s/character/afterimage/hit.tres" % root) as SpriteAnimationSetData


static func damage_numbers() -> DamageNumberData:
	return _load("%s/effect/damage_numbers.tres" % root) as DamageNumberData


## The declarative UI window image [param ui_name] (UI/<name>.img, e.g. "StatusBar").
static func ui_layout(ui_name: String) -> UiLayoutData:
	return _load("%s/ui/%s.tres" % [root, ui_name]) as UiLayoutData


## The UI's [param face] (Arial unless given, in lower case) at [param size] px ([param bold] or regular), as
## Windows GDI draws it for the client.
static func ui_font(size: int, bold: bool = false, face: String = "arial", antialiased: bool = false) -> FontFile:
	return _load(
		"%s/ui/fonts/%s_%d%s%s.fnt" % [root, face, size, "_bold" if bold else "", "_aa" if antialiased else ""]
	) as FontFile


## Whether chat balloon [param style] was converted (the client shows no balloon for a style without art).
static func has_chat_balloon(style: String) -> bool:
	return ResourceLoader.exists("%s/ui/chat_balloon/%s.tres" % [root, style])


## Chat balloon style [param style] (e.g. "npc").
static func chat_balloon(style: String) -> ChatBalloonStyleData:
	return _load("%s/ui/chat_balloon/%s.tres" % [root, style]) as ChatBalloonStyleData


## Effects from Effect/BasicEff.img the field plays (e.g. "Teleport").
static func basic_effects() -> SpriteAnimationSetData:
	return _load("%s/effect/basic_effects.tres" % root) as SpriteAnimationSetData


## The worn items' own effects (Effect/ItemEff.img; avatar.md 33a), keyed "<item id>/<state>" ([ItemEffects]).
static func item_effects() -> SpriteAnimationSetData:
	return _load("%s/effect/item_effect.tres" % root) as SpriteAnimationSetData


## A whole converted Effect image by name (e.g. "Tomb": its "fall" and "land").
static func effect(effect_name: String) -> SpriteAnimationSetData:
	return _load("%s/effect/%s.tres" % [root, effect_name.to_lower()]) as SpriteAnimationSetData


## The visible portals' animations by portal "image" name ("default" for most portals).
static func portal_sprites() -> SpriteAnimationSetData:
	return _load("%s/map/portal.tres" % root) as SpriteAnimationSetData


static func afterimage(afterimage_name: String) -> AfterimageData:
	return _load("%s/character/afterimage/%s.tres" % [root, afterimage_name]) as AfterimageData


static func avatar_layers() -> AvatarLayerData:
	return _load("%s/character/avatar_layers.tres" % root) as AvatarLayerData


## The weapon types cash weapons link to (LinkCashWeaponData.img), or null when the asset root has none.
static func cash_weapon_links() -> CashWeaponLinkData:
	return _load("%s/character/cash_weapon_links.tres" % root) as CashWeaponLinkData


static func _map_data_path(map_id: int) -> String:
	return "%s/map/map/%09d.tres" % [root, map_id]


## Starts a new field: from now on, the entries it loads or reads count as its own (call before loading the map).
static func begin_field() -> void:
	_generation += 1


## Drops the field-scoped cache entries ([constant FIELD_FOLDERS], [constant FIELD_PATHS]) the current field hasn't
## used, and the other per-field caches, so their resources are freed once no node or server field holds them.
## Returns how many entries went.
static func evict_unused() -> int:
	var dropped: int = 0
	for key: Variant in _cache.keys():
		var path: String = str(key)
		if int(_used.get(path, -1)) < _generation and _is_field_scoped(path):
			_cache.erase(key)
			_used.erase(path)
			dropped += 1
	_sound_folders.clear()
	Mob.clear_templates()
	TextureCut.clear()
	return dropped


static func _is_field_scoped(path: String) -> bool:
	for folder: String in FIELD_FOLDERS:
		if path.begins_with("%s/%s" % [root, folder]):
			return true
	for prefix: String in FIELD_PATHS:
		if path.begins_with(prefix):
			return true
	return false


## The resource at [param path] (cached), null when it doesn't exist; [param warn] false leaves out the
## missing-asset warning (optional data).
static func _load(path: String, warn: bool = true) -> Resource:
	_used[path] = _generation
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
		# The editor shows a missing sprite as such (e.g. while a template id is being typed).
		if warn and _cache[path] == null and not Engine.is_editor_hint():
			push_warning("Missing converted asset: %s" % path)
	return _cache[path]
