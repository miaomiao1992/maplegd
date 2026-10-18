## A playable map: shows a map's scene ([MapScene]), builds its collision space from the scene's rules and ticks
## everything on it.
## Portals lead to other maps: the screen fades to black (the field frozen), the next map loads around the
## character and fades back in (v83: CField::Close 0x63988A fades out, CField::Init 0x529269 fades in).
##
## Draw order: the map scene (backgrounds, layers 0-7 each with the characters/mobs/NPCs standing in it, the
## visible portals, foregrounds), then chat balloons and damage numbers.
class_name Field
extends Node2D

## A map change fades out over this long with the field frozen, and the next map fades in over as long
## (0x776E65 / 0x776B64).
const FADE_OUT_MS: float = 600.0
const FADE_IN_MS: float = 600.0
## Another map change can't be asked for within this long of the last one (0x53035D).
const TRANSFER_INTERVAL_MS: int = 500
## The character arrives this far above its portal and drops onto the ground below (CUserLocal 0x949513).
const SPAWN_RAISE: int = 10
## Chat balloon style NPCs speak in (0x6D271F).
const NPC_BALLOON_STYLE: String = "npc"

## Folder the converted assets load from (empty keeps the current one), and which client's rules apply (where
## the clients differ); both are set on ready.
@export_dir var asset_root: String = ""
@export var client_rules: ClientRules.Client = ClientRules.Client.CLASSIC_WORLD
## Map to load on ready (0 to load manually with [method load_map]).
@export var map_id: int = 0
## Name of the portal the player appears at.
@export var spawn_portal: String = "sp"
@export var show_debug: bool = true
## Weapon the player holds (0 for none).
@export var player_weapon: int = 0
## Arrows or throwing stars for a ranged [member player_weapon] (an item id; 0 for none).
@export var player_bullet: int = 0
## Keys that use the player's skills while held (key → skill id; levels are in [member player_stats]).
@export var player_skill_keys: Dictionary[Key, int] = {}
## The player's level, job and ability points (a new beginner when not set), kept across map changes.
@export var player_stats: CharacterStats
## Mobs to spawn next to the player when the map loads, for testing.
@export var extra_mobs: Array[int] = []

## The map shown, and its rules.
var map: MapScene
var data: MapData
var space: PhysicalSpace
var player: Player
var mobs: Array[Mob] = []
## Time of the current tick, in ms since the field started.
var time_ms: int = 0
var npcs: Array[Npc] = []
var camera: FieldCamera
## Chat balloons show above the map (Gr2D z 0xC00613DC), damage numbers above everything else.
var chat_balloon_layer: Node2D
var damage_number_layer: Node2D
## The map's portals.
var portals: PortalList

## Everything built for the current map, replaced on a map change.
var _content: Node2D
var _screen_fade := ScreenFade.new()
## A map change in progress: where it leads, and how far the fade out / in has come (negative when not
## fading).
var _transfer_map_id: int = 0
var _transfer_portal_name: String = ""
var _fade_out_ms: float = -1.0
var _fade_in_ms: float = -1.0
var _last_transfer_ms: int = -TRANSFER_INTERVAL_MS
## The character's look, kept across map changes.
var _player_look: Array = []


func _ready() -> void:
	if not asset_root.is_empty():
		Assets.root = asset_root
	ClientRules.client = client_rules
	add_child(_screen_fade)
	var scaler: Node = get_node_or_null(^"/root/ScreenScaler")
	if scaler != null:
		scaler.connect(&"resolution_changed", _on_resolution_changed)
	if map_id != 0:
		load_map(map_id)
	GameClock.ticked.connect(_on_tick)


func _process(delta: float) -> void:
	if _fade_out_ms >= 0.0:
		_fade_out_ms += delta * 1000.0
		# The client recomputes the brightness from the elapsed time before each frame it draws.
		var left_ms: float = FADE_OUT_MS - minf(_fade_out_ms, FADE_OUT_MS)
		_screen_fade.set_brightness(int(ScreenFade.MAX_BRIGHTNESS * left_ms / FADE_OUT_MS))
		if _fade_out_ms >= FADE_OUT_MS:
			_fade_out_ms = -1.0
			_screen_fade.set_brightness(0)
			_change_map()
	elif _fade_in_ms >= 0.0:
		_fade_in_ms += delta * 1000.0
		_screen_fade.set_brightness(int(ScreenFade.MAX_BRIGHTNESS * minf(_fade_in_ms, FADE_IN_MS) / FADE_IN_MS))
		if _fade_in_ms >= FADE_IN_MS:
			_fade_in_ms = -1.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_debug"):
		show_debug = not show_debug
		var overlay: Node = _content.get_node_or_null(^"PhysicsDebugOverlay") if _content != null else null
		if overlay != null:
			overlay.visible = show_debug


## Loads map [param id] and spawns the player at [member spawn_portal].
func load_map(id: int) -> void:
	map = Assets.instantiate_map(id)
	if map == null:
		push_error("Map %d has not been converted." % id)
		return
	map_id = id
	data = map.to_data()
	space = PhysicalSpace.new(data, Assets.physics_constants())
	portals = PortalList.new(data.portals)
	_content = Node2D.new()
	_content.name = &"Content"
	add_child(_content)
	map.name = &"Map"
	_content.add_child(map)
	chat_balloon_layer = Node2D.new()
	chat_balloon_layer.name = &"ChatBalloons"
	_content.add_child(chat_balloon_layer)
	damage_number_layer = Node2D.new()
	damage_number_layer.name = &"DamageNumbers"
	_content.add_child(damage_number_layer)
	_spawn_life()
	_spawn_player()
	_spawn_extra_mobs()
	camera = FieldCamera.new()
	camera.setup(self)
	_content.add_child(camera)
	# Made for every map (hidden while debug is off) so the debug key can show it on any of them.
	var overlay := PhysicsDebugOverlay.new()
	overlay.name = &"PhysicsDebugOverlay"
	overlay.space = space
	overlay.player = player
	overlay.field = self
	overlay.visible = show_debug
	_content.add_child(overlay)


## Leaves through [param portal] to its map, arriving at its target portal: the screen fades out with the
## field frozen, then the map changes. Ignored while a change is under way or within
## [constant TRANSFER_INTERVAL_MS] of the last one (0x53035D).
func transfer(portal: PortalData) -> void:
	if _fade_out_ms >= 0.0 or time_ms - _last_transfer_ms < TRANSFER_INTERVAL_MS:
		return
	if portal.target_map == PortalList.NO_MAP or not Assets.has_map(portal.target_map):
		push_warning("Portal %s leads to map %d, which has not been converted." % [portal.portal_name,
				portal.target_map])
		return
	_last_transfer_ms = time_ms
	_transfer_map_id = portal.target_map
	_transfer_portal_name = portal.target_portal_name
	_fade_out_ms = 0.0
	_fade_in_ms = -1.0
	# The client only redraws the last frame while fading out: nothing on the map moves or animates.
	var headless: bool = DisplayServer.get_name() == "headless"
	_screen_fade.freeze(null if headless else get_viewport().get_texture().get_image())
	_content.process_mode = Node.PROCESS_MODE_DISABLED


## Starts ticking [param mob] (already spawned in a life container).
func add_mob(mob: Mob) -> void:
	_follow_layer(mob, mob.playback)
	mob.summon_requested.connect(_on_summon_requested.bind(mob))
	mob.died.connect(_on_mob_died.bind(mob))
	mob.damage_shown.connect(_show_damage)
	mobs.append(mob)
	_order_life(mob.get_parent())


func _on_resolution_changed() -> void:
	if camera != null:
		camera.refresh_view()


func _show_damage(value: int, style: DamageNumber.Style, at: Vector2i, critical: bool) -> void:
	DamageNumber.show_at(damage_number_layer, Assets.damage_numbers(), value, style, at, critical)


## Uses [param portal]: within this map the character teleports to its target portal (pressing up doesn't
## work on changeable portals), otherwise the map changes (0x94DF9B / 0x94DAC6). Script portals (leading
## nowhere) do nothing yet.
func _on_portal_entered(portal: PortalData, touched: bool) -> void:
	if portal.target_map == PortalList.NO_MAP:
		return
	if portal.target_map != map_id:
		transfer(portal)
	elif touched or portal.type not in PortalList.NO_LOCAL_TELEPORT_TYPES:
		player.teleport_to(portals.find_named(portal.target_portal_name), touched)


## Replaces the current map with the transfer's target, the character arriving at the target portal (or the
## map's spawn point), and fades the screen back in.
func _change_map() -> void:
	_player_look = player.look.duplicate() if player != null else []
	remove_child(_content)
	_content.queue_free()
	_content = null
	map = null
	mobs.clear()
	npcs.clear()
	player = null
	camera = null
	extra_mobs = []
	var next: MapData = Assets.map(_transfer_map_id)
	spawn_portal = _transfer_portal_name if next.find_portal(_transfer_portal_name) != null else "sp"
	load_map(_transfer_map_id)
	_screen_fade.unfreeze()
	_fade_in_ms = 0.0


## Shows [param text] in a balloon over [param npc]'s current frame, unless its last balloon is still up (the
## client's balloon ignores new text while it shows, 0x48A935).
func _on_npc_spoke(text: String, npc: Npc) -> void:
	if is_instance_valid(npc.chat_balloon):
		return
	npc.chat_balloon = ChatBalloon.show_over(chat_balloon_layer, Assets.chat_balloon(NPC_BALLOON_STYLE), text,
			npc, Vector2i(0, -npc.get_frame_top()))


func _on_mob_died(mob: Mob) -> void:
	mobs.erase(mob)
	mob.queue_free()


## Spawns what a summon skill summons at [param at] (Cosmic MobSkill.summonMonsters): a random pick of its
## mobs, as many as its limit still allows, landing on the ground below.
func _on_summon_requested(skill: MobSkillData, at: Vector2i, summoner: Mob) -> void:
	var picks: Array[int] = skill.summons.duplicate()
	picks.shuffle()
	for mob_id: int in picks.slice(0, summoner.server.available_summons(skill, mobs.size())):
		var mob: Mob = Assets.instantiate_mob(mob_id)
		if mob == null:
			continue
		var below: Array = space.find_foothold_below(at.x, at.y - 1)
		var foothold: Foothold = below[0]
		get_life_container(foothold.layer if foothold != null else 0).add_child(mob)
		mob.spawn(mob.get_template(), space, at.x, foothold, false)
		add_mob(mob)
		summoner.server.summoned.append(mob)


## Returns the node that holds objects standing in [param layer].
func get_life_container(layer: int) -> Node2D:
	return map.get_layer(layer).life


func _on_tick() -> void:
	# The client draws the fade out without updating anything.
	if _fade_out_ms >= 0.0 or data == null:
		return
	var elapsed_ms: int = GameClock.TICK_MS
	time_ms += elapsed_ms
	if player != null:
		player.tick(elapsed_ms, time_ms, mobs)
		player.check_mob_touch(mobs)
	for mob: Mob in mobs.duplicate():
		mob.tick(elapsed_ms, time_ms, player)
	for npc: Npc in npcs:
		npc.tick(elapsed_ms)


## Starts the mobs and NPCs placed in the map, in placement order, in the layer of their foothold (hidden ones
## are left out).
func _spawn_life() -> void:
	for placed: Node2D in map.get_placed_life():
		var spawn: LifeData = placed.call(&"to_life_data")
		if spawn.hidden:
			placed.queue_free()
			continue
		var foothold: Foothold = space.get_foothold(spawn.foothold_id)
		var container: Node2D = get_life_container(foothold.layer if foothold != null else 0)
		if placed.get_parent() != container:
			placed.reparent(container, false)
		if placed is Mob:
			var mob: Mob = placed
			mob.spawn(mob.get_template(), space, spawn.x, foothold, spawn.flipped, true)
			add_mob(mob)
		else:
			var npc: Npc = placed
			npc.spawn(space)
			_follow_layer(npc, npc.playback)
			npc.spoke.connect(_on_npc_spoke.bind(npc))
			npcs.append(npc)
	for index: int in MapScene.LAYER_COUNT:
		_order_life(get_life_container(index))


func _spawn_player() -> void:
	var portal: PortalData = data.find_portal(spawn_portal)
	var spawn_position := Vector2i(portal.x, portal.y - SPAWN_RAISE) if portal != null else Vector2i.ZERO
	player = Player.new()
	player.name = &"Player"
	if player_stats == null:
		player_stats = CharacterStats.new()
	player.stats = player_stats
	player.bullet_id = player_bullet
	player.skill_keys = player_skill_keys
	if not _player_look.is_empty():
		player.look = _player_look
	elif player_weapon != 0:
		player.look = player.look + [["Weapon", player_weapon]]
	get_life_container(0).add_child(player)
	player.spawn(space, spawn_position.x, spawn_position.y)
	player.portals = portals
	player.damage_shown.connect(_show_damage)
	player.portal_entered.connect(_on_portal_entered)
	# There is no chat window yet to show system messages in.
	player.message_shown.connect(func(text: String) -> void: print(text))
	_follow_layer(player, player.controller)
	player.reparent(get_life_container(player.controller.layer), false)


## Spawns [member extra_mobs] on the ground near the player, alternating sides, 120 px apart.
func _spawn_extra_mobs() -> void:
	for index: int in extra_mobs.size():
		var mob: Mob = Assets.instantiate_mob(extra_mobs[index])
		if mob == null:
			push_warning("Mob %d has not been converted." % extra_mobs[index])
			continue
		@warning_ignore("integer_division")
		var offset: int = (index / 2 + 1) * 120 * (1 if index % 2 == 0 else -1)
		var x: int = int(player.controller.x) + offset
		var below: Array = space.find_foothold_below(x, int(player.controller.y) - 60)
		var foothold: Foothold = below[0]
		if foothold == null:
			mob.free()
			continue
		get_life_container(foothold.layer).add_child(mob)
		mob.spawn(mob.get_template(), space, x, foothold, false)
		add_mob(mob)


## Moves [param node] to the life container of its controller's layer whenever that layer changes.
func _follow_layer(node: Node2D, controller: MovementController) -> void:
	controller.layer_changed.connect(func() -> void:
			_move_to_layer.call_deferred(node, get_life_container(controller.layer)))


func _move_to_layer(node: Node2D, container: Node2D) -> void:
	node.reparent(container, false)
	_order_life(container)


## Keeps the draw order within a layer's [param container]: mobs (and the effects on them) first, then the
## NPCs, then the player above them all.
func _order_life(container: Node) -> void:
	for node: Node in container.get_children():
		if node is Npc:
			container.move_child(node, -1)
	if player != null and player.get_parent() == container:
		container.move_child(player, -1)
