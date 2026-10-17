## A playable map: builds its collision space and visuals from converted data and ticks everything on it.
##
## Draw order: backgrounds, then layers 0-7 (each: objects, tiles, then the characters/mobs/NPCs standing
## in that layer), then foreground backgrounds.
class_name Field
extends Node2D

const LAYER_COUNT: int = 8

## Folder the converted assets load from (empty keeps the current one), and whether the KMS alpha's rules
## apply; both are set on ready.
@export_dir var asset_root: String = ""
@export var alpha_rules: bool = false
## Map to load on ready (0 to load manually with [method load_map]).
@export var map_id: int = 0
## Name of the portal the player appears at.
@export var spawn_portal: String = "sp"
@export var show_debug: bool = true
## Weapon the player holds (0 for none).
@export var player_weapon: int = 0
## Mobs to spawn next to the player when the map loads, for testing.
@export var extra_mobs: Array[int] = []

var data: MapData
var space: PhysicalSpace
var player: Player
var mobs: Array[Mob] = []
## Time of the current tick, in ms since the field started.
var time_ms: int = 0
var npcs: Array[Npc] = []
var camera: FieldCamera

var _layer_life: Array[Node2D] = []
## Damage numbers show above everything else in the field.
var _damage_numbers: Node2D


func _ready() -> void:
	if not asset_root.is_empty():
		Assets.root = asset_root
	ClientRules.alpha = alpha_rules
	if map_id != 0:
		load_map(map_id)
	GameClock.ticked.connect(_on_tick)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_debug"):
		show_debug = not show_debug
		var overlay: Node = get_node_or_null(^"PhysicsDebugOverlay")
		if overlay != null:
			overlay.visible = show_debug


## Loads map [param id] and spawns the player at [member spawn_portal].
func load_map(id: int) -> void:
	data = Assets.map(id)
	if data == null:
		push_error("Map %d has not been converted." % id)
		return
	space = PhysicalSpace.new(data, Assets.physics_constants())
	_build_backgrounds(false)
	for index: int in LAYER_COUNT:
		_build_layer(index)
	_build_backgrounds(true)
	_damage_numbers = Node2D.new()
	_damage_numbers.name = &"DamageNumbers"
	add_child(_damage_numbers)
	_spawn_life()
	_spawn_player()
	_spawn_extra_mobs()
	camera = FieldCamera.new()
	camera.setup(self)
	add_child(camera)
	if show_debug:
		var overlay := PhysicsDebugOverlay.new()
		overlay.name = &"PhysicsDebugOverlay"
		overlay.space = space
		overlay.player = player
		add_child(overlay)


## Starts ticking [param mob] (already spawned in a life container).
func add_mob(mob: Mob) -> void:
	_follow_layer(mob, mob.playback)
	mob.summon_requested.connect(_on_summon_requested.bind(mob))
	mob.died.connect(_on_mob_died.bind(mob))
	mob.damage_shown.connect(_show_damage)
	mobs.append(mob)
	_keep_player_on_top(mob.get_parent())


func _show_damage(value: int, style: DamageNumber.Style, at: Vector2i, critical: bool) -> void:
	DamageNumber.show_at(_damage_numbers, Assets.damage_numbers(), value, style, at, critical)


func _on_mob_died(mob: Mob) -> void:
	mobs.erase(mob)
	mob.queue_free()


## Spawns what a summon skill summons at [param at] (Cosmic MobSkill.summonMonsters): a random pick of its
## mobs, as many as its limit still allows, landing on the ground below.
func _on_summon_requested(skill: MobSkillData, at: Vector2i, summoner: Mob) -> void:
	var picks: Array[int] = skill.summons.duplicate()
	picks.shuffle()
	for mob_id: int in picks.slice(0, summoner.server.available_summons(skill, mobs.size())):
		var mob_data: MobData = Assets.mob(mob_id)
		if mob_data == null:
			continue
		var below: Array = space.find_foothold_below(at.x, at.y - 1)
		var foothold: Foothold = below[0]
		var mob := Mob.new()
		get_life_container(foothold.layer if foothold != null else 0).add_child(mob)
		mob.spawn(mob_data, space, at.x, foothold, false)
		add_mob(mob)
		summoner.server.summoned.append(mob)


## Returns the node that holds objects standing in [param layer].
func get_life_container(layer: int) -> Node2D:
	return _layer_life[clampi(layer, 0, LAYER_COUNT - 1)]


func _on_tick() -> void:
	var elapsed_ms: int = GameClock.TICK_MS
	time_ms += elapsed_ms
	if player != null:
		player.tick(elapsed_ms, time_ms, mobs)
		player.check_mob_touch(mobs)
	for mob: Mob in mobs.duplicate():
		mob.tick(elapsed_ms, time_ms, player)
	for npc: Npc in npcs:
		npc.tick(elapsed_ms)


func _build_backgrounds(front: bool) -> void:
	var container := Node2D.new()
	container.name = &"Foregrounds" if front else &"Backgrounds"
	add_child(container)
	for background: BackgroundData in data.backgrounds:
		if background.front != front or background.background_set_name.is_empty():
			continue
		var background_set: MapBackgroundSetData = Assets.background_set(background.background_set_name)
		if background_set == null:
			continue
		var node := MapBackground.new()
		if background.animated:
			node.setup(background, null, background_set.get_animation(background.number))
		else:
			node.setup(background, background_set.get_sprite(background.number), null)
		container.add_child(node)


func _build_layer(index: int) -> void:
	var layer_data: MapLayerData = data.layers[index] if index < data.layers.size() else MapLayerData.new()
	var layer := Node2D.new()
	layer.name = &"Layer%d" % index
	add_child(layer)
	var objects: Array[MapObjectData] = layer_data.objects.duplicate()
	objects.sort_custom(func(a: MapObjectData, b: MapObjectData) -> bool: return a.z < b.z)
	for object: MapObjectData in objects:
		var object_set: MapObjectSetData = Assets.object_set(object.object_set_name)
		var animation: SpriteAnimationData = object_set.get_animation(object.animation_path) if object_set != null else null
		if animation == null:
			continue
		var node := SpriteAnimationPlayer.new()
		node.animation = animation
		node.position = Vector2(object.x, object.y)
		if object.flipped:
			node.scale.x = -1.0
		layer.add_child(node)
	if not layer_data.tiles.is_empty():
		var tiles := MapTileLayer.new()
		tiles.setup(layer_data, Assets.tile_set(layer_data.tile_set_name))
		layer.add_child(tiles)
	var life := Node2D.new()
	life.name = &"Life"
	layer.add_child(life)
	_layer_life.append(life)


func _spawn_life() -> void:
	for spawn: LifeData in data.life:
		if spawn.hidden:
			continue
		var foothold: Foothold = space.get_foothold(spawn.foothold_id)
		var layer: int = foothold.layer if foothold != null else 0
		if spawn.type == LifeData.Type.MOB:
			var mob_data: MobData = Assets.mob(spawn.template_id)
			if mob_data == null:
				continue
			var mob := Mob.new()
			get_life_container(layer).add_child(mob)
			mob.spawn(mob_data, space, spawn.x, foothold, spawn.flipped)
			add_mob(mob)
		else:
			var npc_data: NpcData = Assets.npc(spawn.template_id)
			if npc_data == null:
				continue
			var npc := Npc.new()
			get_life_container(layer).add_child(npc)
			npc.spawn(npc_data, space, spawn)
			_follow_layer(npc, npc.controller)
			npcs.append(npc)


func _spawn_player() -> void:
	var portal: PortalData = data.find_portal(spawn_portal)
	var spawn_position := Vector2i(portal.x, portal.y) if portal != null else Vector2i.ZERO
	player = Player.new()
	player.name = &"Player"
	if player_weapon != 0:
		player.look = player.look + [["Weapon", player_weapon]]
	get_life_container(0).add_child(player)
	player.spawn(space, spawn_position.x, spawn_position.y)
	player.damage_shown.connect(_show_damage)
	_follow_layer(player, player.controller)
	player.reparent(get_life_container(player.controller.layer), false)


## Spawns [member extra_mobs] on the ground near the player, alternating sides, 120 px apart.
func _spawn_extra_mobs() -> void:
	for index: int in extra_mobs.size():
		var mob_data: MobData = Assets.mob(extra_mobs[index])
		if mob_data == null:
			push_warning("Mob %d has not been converted." % extra_mobs[index])
			continue
		@warning_ignore("integer_division")
		var offset: int = (index / 2 + 1) * 120 * (1 if index % 2 == 0 else -1)
		var x: int = int(player.controller.x) + offset
		var below: Array = space.find_foothold_below(x, int(player.controller.y) - 60)
		var foothold: Foothold = below[0]
		if foothold == null:
			continue
		var mob := Mob.new()
		get_life_container(foothold.layer).add_child(mob)
		mob.spawn(mob_data, space, x, foothold, false)
		add_mob(mob)


## Moves [param node] to the life container of its controller's layer whenever that layer changes.
func _follow_layer(node: Node2D, controller: MovementController) -> void:
	controller.layer_changed.connect(func() -> void:
			_move_to_layer.call_deferred(node, get_life_container(controller.layer)))


func _move_to_layer(node: Node2D, container: Node2D) -> void:
	node.reparent(container, false)
	_keep_player_on_top(container)


## Draws the player above the mobs and NPCs (and the hit effects on them) in its layer: it stays the last
## child of [param container].
func _keep_player_on_top(container: Node) -> void:
	if player != null and player.get_parent() == container:
		container.move_child(player, -1)
