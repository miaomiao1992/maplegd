## The admin dev tools' client side: whether this character may use them (the server's DEV_STATE), the window
## ([DevToolsWindow]) and the views that are only the client's (the debug readout, the physics overlay, the camera
## zoom). Every change to the server's switches goes out as a DEV request; the server checks the admin itself.
class_name DevToolsClient
extends FieldClient

const BODY_HALF_WIDTH: float = 20.0
const BODY_HEIGHT: float = 65.0
const HOLD_SEND_MS: int = 50
## The mob vacuum sends its cursor this often.
const VACUUM_SEND_MS: int = 100
## The throw is the cursor's average speed over this last stretch of the hold.
const THROW_WINDOW_MS: int = 100
## The open map viewer asks who is where this often.
const PLAYERS_ASK_MS: int = 2000
## The keys that open the window and the map viewer, both with Ctrl and Shift held ([method handle_key]).
const WINDOW_KEY: Key = KEY_D
const MAP_VIEWER_KEY: Key = KEY_M
## The mouse buttons an admin may put the pickup and the vacuum on: [button, name], the first of them none.
const BINDABLE_BUTTONS: Array[Array] = [
	[MOUSE_BUTTON_NONE, "None"],
	[MOUSE_BUTTON_MIDDLE, "Middle click"],
	[MOUSE_BUTTON_XBUTTON1, "Mouse 4"],
	[MOUSE_BUTTON_XBUTTON2, "Mouse 5"],
]
## The bound buttons are kept in a ConfigFile of the clone's own, like the other client-side saves.
const CONFIG_PATH: String = "user://dev_tools.cfg"
## Where they are kept (tests point it elsewhere).
static var config_path: String = CONFIG_PATH
const BINDINGS_SECTION: String = "bindings"
const GRAB_KEY: String = "grab_button"
const VACUUM_KEY: String = "vacuum_button"

var admin: bool = false
var settings: Dictionary = { }
var debug_info: bool = false
var zoom: float = 1.0
## The player pickup is armed (left click on a player grabs it), and the mob vacuum is on.
var pickup: bool = false
var vacuum: bool = false
## The mouse buttons that grab a character and toggle the vacuum, [constant MOUSE_BUTTON_NONE] for neither. They
## start unbound: a mouse without a 4th and 5th button can press neither, and the Control tab's own switches do
## the same work. Bound in that tab, and kept in [constant CONFIG_PATH] for the next session.
var grab_button: int = MOUSE_BUTTON_NONE
var vacuum_button: int = MOUSE_BUTTON_NONE
## The held character: the local player or a remote one (by id), with where the cursor was each frame.
var _held_local: bool = false
var _held_id: int = 0
var _hold_velocity := Vector2.ZERO
var _last_hold_at := Vector2.ZERO
var _hold_send_ms: int = 0
## The held character's recent cursor positions, [time ms, map position] for the last [constant THROW_WINDOW_MS]:
## the throw is their average speed, so a release after a still moment barely throws.
var _hold_samples: Array[Array] = []
## The cursor in map coordinates, from the field's last mouse event.
var cursor := Vector2.ZERO
var _vacuum_send_ms: int = 0
var window: DevToolsWindow
## The map viewer, and the time until it asks the server again who is where.
var map_viewer: MapViewer
var _players_ask_ms: int = 0
var _info: Label
## The game ticks counted over the last second, for the readout.
var _tps: int = 0
var _tick_window_ms: int = 0
var _tick_count_then: int = 0


func _init(owner: Field) -> void:
	super(owner)
	_tick_count_then = GameClock.tick_count
	_load_bindings()


## Reads the saved button bindings. A button that may no longer be bound is read as unbound, and so is the vacuum's
## if the file somehow gives both the same one.
func _load_bindings() -> void:
	var config := ConfigFile.new()
	if config.load(config_path) != OK:
		return
	grab_button = _bindable(config.get_value(BINDINGS_SECTION, GRAB_KEY, MOUSE_BUTTON_NONE))
	vacuum_button = _bindable(config.get_value(BINDINGS_SECTION, VACUUM_KEY, MOUSE_BUTTON_NONE))
	if vacuum_button != MOUSE_BUTTON_NONE and vacuum_button == grab_button:
		vacuum_button = MOUSE_BUTTON_NONE


## [param value] when it is one of [constant BINDABLE_BUTTONS], else [constant MOUSE_BUTTON_NONE].
static func _bindable(value: Variant) -> int:
	var button: int = int(value)
	for entry: Array in BINDABLE_BUTTONS:
		if int(entry[0]) == button:
			return button
	return MOUSE_BUTTON_NONE


## Writes both bindings, leaving the rest of the file alone.
func _save_bindings() -> void:
	var config := ConfigFile.new()
	config.load(config_path)
	config.set_value(BINDINGS_SECTION, GRAB_KEY, grab_button)
	config.set_value(BINDINGS_SECTION, VACUUM_KEY, vacuum_button)
	config.save(config_path)


func register(router: MessageRouter) -> void:
	router.on(Packet.DEV_HOLD, apply_hold)
	router.on(Packet.DEV_PLAYERS, _on_dev_players)
	router.on(Packet.DEV_STATE, _on_dev_state)


## Whether this character may use the tools, and the server's switches (DEV_STATE).
func _on_dev_state(message: Dictionary) -> void:
	admin = bool(message.get("admin", false))
	settings = message.get("settings", { })
	_apply_overrides()
	if not admin:
		close()
		close_map_viewer()
	elif window != null:
		window.show_settings(settings)


## The server's stat overrides and attack speed, applied to this client's own stats and swings.
func _apply_overrides() -> void:
	var overrides: Dictionary = settings.get("stat_overrides", { }) if admin else { }
	# GM accounts have no same-spot (anti-macro) attack limit.
	PlayerCombat.same_spot_exempt = admin
	WeaponAttack.override_speed = (
		int(settings.get("attack_speed_override", WeaponAttack.SPEED_OVERRIDE_OFF))
		if admin
		else WeaponAttack.SPEED_OVERRIDE_OFF
	)
	if field.player_stats != null:
		field.player_stats.overrides = overrides.duplicate()
	if field.player != null:
		field.player.apply_stat_change({ })


## Whether the dev tools window shows: gameplay keys are off meanwhile (the keys below still close it).
func is_open() -> bool:
	return window != null and window.visible or map_viewer != null and map_viewer.visible


## Ctrl+Shift+D opens or closes the window and Ctrl+Shift+M the map viewer, for admins. True when [param key] was
## one of them and nothing else should see it.
## [br]They stay off the bare F keys on purpose: the Godot editor binds F5 to F10 (run, run scene, pause, stop,
## suspend, step) and still receives them while it embeds the running game, so a bare F key stops the client
## instead of reaching it. A modifier pair no editor claims also keeps clear of the game's own key bindings,
## which are single keys.
func handle_key(key: InputEventKey) -> bool:
	if not admin or not key.ctrl_pressed or not key.shift_pressed or key.alt_pressed or key.meta_pressed:
		return false
	match key.keycode:
		WINDOW_KEY:
			toggle()
		MAP_VIEWER_KEY:
			toggle_map_viewer()
		_:
			return false
	return true


## Puts the pickup's grab on [param button] ([constant MOUSE_BUTTON_NONE] to unbind it), taking it off the vacuum
## when that held it: one button can't do both. Kept for the next session.
func set_grab_button(button: int) -> void:
	grab_button = button
	if button != MOUSE_BUTTON_NONE and vacuum_button == button:
		vacuum_button = MOUSE_BUTTON_NONE
	_save_bindings()
	_show_views()


## Puts the vacuum's toggle on [param button], the same way round.
func set_vacuum_button(button: int) -> void:
	vacuum_button = button
	if button != MOUSE_BUTTON_NONE and grab_button == button:
		grab_button = MOUSE_BUTTON_NONE
	_save_bindings()
	_show_views()


## The window's view switches, refreshed from this client's own state.
func _show_views() -> void:
	if window != null:
		window.show_views(
			debug_info, field.show_debug, zoom, pickup, vacuum, grab_button, vacuum_button
		)


## Opens or closes the map viewer (admins only). It shows every map and who is in it, and a click on a spot of
## a map teleports there.
func toggle_map_viewer() -> void:
	if not admin:
		return
	if map_viewer != null and map_viewer.visible:
		close_map_viewer()
		return
	if map_viewer == null:
		map_viewer = MapViewer.create()
		map_viewer.teleport_requested.connect(
			func(map_id: int, x: int, y: int) -> void:
				send(DevPackets.dev(DevPackets.WARP, { "map_id": map_id, "x": x, "y": y }))
				close_map_viewer(),
		)
		map_viewer.close_requested.connect(close_map_viewer)
		field.hud.add_dev_tools_window(map_viewer, close_map_viewer)
		map_viewer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_viewer.visible = true
	map_viewer.show_current_map(field.map_id, field.player.position if field.player != null else Vector2.ZERO)
	field.hud.raise_window(map_viewer)
	_players_ask_ms = 0


func close_map_viewer() -> void:
	if map_viewer != null:
		map_viewer.visible = false


func _on_dev_players(message: Dictionary) -> void:
	if map_viewer != null:
		map_viewer.set_players(message.get("maps", { }))


func toggle() -> void:
	if not admin:
		return
	if window != null and window.visible:
		close()
		return
	if window == null:
		window = DevToolsWindow.create()
		window.settings_changed.connect(
			func(values: Dictionary) -> void:
				send(DevPackets.dev(DevPackets.SETTINGS, { "settings": values })),
		)
		window.debug_info_toggled.connect(set_debug_info)
		window.hitboxes_toggled.connect(field.set_physics_overlay)
		window.zoom_changed.connect(
			func(value: float) -> void:
				zoom = value,
		)
		window.warp_requested.connect(
			func(map_id: int) -> void:
				send(DevPackets.dev(DevPackets.WARP, { "map_id": map_id })),
		)
		window.map_viewer_requested.connect(
			func() -> void:
				close()
				toggle_map_viewer(),
		)
		window.talk_requested.connect(
			func(npc_id: int) -> void:
				send(DevPackets.dev(DevPackets.TALK, { "npc_id": npc_id })),
		)
		window.spawn_requested.connect(
			func(mob_id: int, count: int) -> void:
				send(DevPackets.dev(DevPackets.SPAWN, { "mob_id": mob_id, "count": count })),
		)
		window.item_requested.connect(
			func(item_id: int, count: int, best: bool, drop: bool) -> void:
				send(
					DevPackets.dev(DevPackets.ITEM, { "item_id": item_id, "count": count, "best": best, "drop": drop })
				),
		)
		window.pickup_toggled.connect(
			func(on: bool) -> void:
				pickup = on,
		)
		window.vacuum_toggled.connect(set_vacuum)
		window.stats_requested.connect(
			func(values: Dictionary) -> void:
				send(DevPackets.dev(DevPackets.STATS, { "values": values })),
		)
		window.look_requested.connect(
			func(skin: int, face: int, hair: int) -> void:
				send(DevPackets.dev(DevPackets.LOOK, { "skin": skin, "face": face, "hair": hair })),
		)
		window.buff_requested.connect(
			func(skill_id: int, level: int) -> void:
				send(DevPackets.dev(DevPackets.BUFF, { "skill_id": skill_id, "level": level })),
		)
		window.quest_requested.connect(
			func(quest_id: int, state: int, value: String) -> void:
				send(DevPackets.dev(DevPackets.QUEST, { "quest_id": quest_id, "state": state, "value": value })),
		)
		window.slots_requested.connect(
			func(slots: Dictionary, storage: int) -> void:
				send(DevPackets.dev(DevPackets.SLOTS, { "slots": slots, "storage": storage })),
		)
		window.pet_requested.connect(
			func(values: Dictionary) -> void:
				send(DevPackets.dev(DevPackets.PET, values)),
		)
		window.grab_button_changed.connect(set_grab_button)
		window.vacuum_button_changed.connect(set_vacuum_button)
		window.refresh_requested.connect(_fill_character)
		window.close_requested.connect(close)
		field.hud.add_dev_tools_window(window, close)
	window.show_settings(settings)
	_show_views()
	_fill_character()
	window.visible = true
	field.hud.raise_window(window)


## Fills the Character tab from the character as this client knows it.
func _fill_character() -> void:
	if window == null or field.player_stats == null:
		return
	# The skin is the body part's id past the base body.
	var look: Dictionary = { }
	if field.player != null:
		for entry: Array in field.player.look:
			if str(entry[0]).is_empty() and int(entry[1]) >= AvatarLook.BODY_ID and int(entry[1]) < AvatarLook.HEAD_ID:
				look["skin"] = int(entry[1]) - AvatarLook.BODY_ID
	window.show_character(field.player_stats, settings, look, ItemWindow.slot_counts, StorageRules.DEFAULT_SLOTS, { })


func close() -> void:
	if window != null:
		window.visible = false


func set_debug_info(on: bool) -> void:
	debug_info = on
	if on and _info == null:
		_info = Label.new()
		_info.name = "DevInfo"
		_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_info.position = Vector2(8, 220)
		_info.add_theme_color_override(&"font_color", Color.WHITE)
		_info.add_theme_color_override(&"font_outline_color", Color.BLACK)
		_info.add_theme_constant_override(&"outline_size", 4)
		field.hud.add_overlay(_info)
	if _info != null:
		_info.visible = on


## With the pickup armed, a left press on a character grabs it and the release throws it. [member vacuum_button]
## toggles the mob vacuum, and [member grab_button] grabs without the pickup armed, taking your own character when
## no one is under the cursor; both are unbound until an admin binds them. True when the event was used.
func handle_input(event: InputEvent) -> bool:
	if not admin:
		return false
	var button := event as InputEventMouseButton
	if button == null:
		return false
	if vacuum_button != MOUSE_BUTTON_NONE and button.button_index == vacuum_button and button.pressed:
		set_vacuum(not vacuum)
		_show_views()
		return true
	if grab_button != MOUSE_BUTTON_NONE and button.button_index == grab_button:
		if button.pressed:
			return _grab() or _grab_own()
		if _held_local or _held_id != 0:
			_let_go()
			return true
		return false
	if button.button_index != MOUSE_BUTTON_LEFT or not pickup:
		return false
	if button.pressed:
		return _grab()
	if _held_local or _held_id != 0:
		_let_go()
		return true
	return false


## The mob vacuum on or off: the server hands every mob on the map to this client (or stops).
func set_vacuum(on: bool) -> void:
	vacuum = on
	if not on:
		_drop_vacuumed()
	send(DevPackets.dev(DevPackets.VACUUM, { "on": on }))


## The vacuum lets go: every mob it held lands on the floor below the cursor, so walkers walk again; a flyer stays where
## it is.
func _drop_vacuumed() -> void:
	for mob: Mob in field.mobs:
		if not mob.controlled or mob.controller == null or mob.is_dead() or mob.controller.foothold != null:
			continue
		if mob.controller.move_ability == MobMovementController.MoveAbility.FLY:
			continue
		var below: Array = field.space.find_foothold_below(roundi(mob.controller.x), roundi(mob.controller.y))
		if below[0] == null:
			continue
		var floor_at := Vector2i(roundi(mob.controller.x), int(below[1]))
		mob.controller.place(floor_at.x, floor_at.y, 0.0, 0.0, mob.controller.move_action, below[0])
		mob.controller.begin_path(floor_at.x, floor_at.y)
		mob.playback.path.elements.clear()
		mob.playback.place(floor_at.x, floor_at.y, 0.0, 0.0, mob.playback.move_action, below[0])


## A character under the cursor: the local player first, then the others.
func _grab() -> bool:
	var player: Player = field.player
	if player != null and _is_under_cursor(player):
		_held_local = true
	else:
		for remote: RemoteCharacter in field.remote_characters.values():
			if _is_under_cursor(remote):
				_held_id = remote.character_id
				break
	if not _held_local and _held_id == 0:
		return false
	_last_hold_at = _get_cursor()
	_hold_velocity = Vector2.ZERO
	_hold_samples.clear()
	return true


## Holds your own character wherever it is (the grab button with no one under the cursor).
func _grab_own() -> bool:
	if field.player == null:
		return false
	_held_local = true
	_last_hold_at = _get_cursor()
	_hold_velocity = Vector2.ZERO
	_hold_samples.clear()
	return true


func _let_go() -> void:
	var at: Vector2 = _get_cursor()
	if _held_local and field.player != null:
		field.player.controller.release(_hold_velocity.x, _hold_velocity.y)
	elif _held_id != 0:
		send(
			DevPackets.dev(
				DevPackets.DRAG,
				{
					"character_id": _held_id,
					"x": at.x,
					"y": at.y,
					"vx": _hold_velocity.x,
					"vy": _hold_velocity.y,
					"held": false,
				},
			)
		)
	_held_local = false
	_held_id = 0


## A character's body box around its feet (about the avatar's size).
func _is_under_cursor(character: Node2D) -> bool:
	var local: Vector2 = cursor - character.position
	return local.x >= -BODY_HALF_WIDTH and local.x <= BODY_HALF_WIDTH and local.y >= -BODY_HEIGHT and local.y <= 0


## The cursor in map coordinates now: the mouse through this frame's camera, so a held character follows it while
## the camera moves and the mouse doesn't (the field's last event otherwise).
func _get_cursor() -> Vector2:
	if field.is_inside_tree() and DisplayServer.get_name() != "headless":
		return field.get_global_mouse_position()
	return cursor


## Holds the grabbed character at the cursor (the map's bounds keep it in), measuring the cursor's velocity for the
## throw; a held remote character's position goes to its client every [constant HOLD_SEND_MS].
func _hold(elapsed_ms: int) -> void:
	var at: Vector2 = _get_cursor()
	var now: int = Time.get_ticks_msec()
	_hold_samples.append([now, at])
	while _hold_samples.size() > 2 and now - int(_hold_samples[0][0]) > THROW_WINDOW_MS:
		_hold_samples.pop_front()
	var span: int = now - int(_hold_samples[0][0])
	_hold_velocity = (at - (_hold_samples[0][1] as Vector2)) * 1000.0 / span if span > 0 else Vector2.ZERO
	_last_hold_at = at
	if _held_local and field.player != null:
		field.player.controller.hold_at(at.x, at.y)
		return
	_hold_send_ms += elapsed_ms
	if _hold_send_ms >= HOLD_SEND_MS:
		_hold_send_ms = 0
		send(
			DevPackets.dev(
				DevPackets.DRAG,
				{ "character_id": _held_id, "x": at.x, "y": at.y, "vx": 0.0, "vy": 0.0, "held": true },
			)
		)


## The mob vacuum: every mob this client controls has its AI copy kept at the cursor (within the map's bounds), and
## every [constant VACUUM_SEND_MS] the server snaps every mob there for everyone.
func _vacuum(elapsed_ms: int) -> void:
	var at: Vector2 = _get_cursor()
	for mob: Mob in field.mobs:
		if mob.controlled and mob.controller != null and not mob.is_dead():
			mob.controller.place(roundi(at.x), roundi(at.y), 0.0, 0.0, mob.controller.move_action)
			# The drawn copy too: a controlled mob's own path would otherwise play its old moves first.
			mob.playback.path.elements.clear()
			mob.playback.place(roundi(at.x), roundi(at.y), 0.0, 0.0, mob.playback.move_action)
	_vacuum_send_ms += elapsed_ms
	if _vacuum_send_ms >= VACUUM_SEND_MS:
		_vacuum_send_ms = 0
		send(DevPackets.dev(DevPackets.VACUUM_AT, { "x": roundi(at.x), "y": roundi(at.y) }))


## This client's character held or thrown by an admin (DEV_HOLD).
func apply_hold(message: Dictionary) -> void:
	var player: Player = field.player
	if player == null:
		return
	if bool(message.get("held", false)):
		player.controller.hold_at(float(message.get("x", 0)), float(message.get("y", 0)))
	else:
		player.controller.hold_at(float(message.get("x", 0)), float(message.get("y", 0)))
		player.controller.release(float(message.get("vx", 0)), float(message.get("vy", 0)))


## Every frame: the camera zoom and the debug readout.
func process(elapsed_ms: int) -> void:
	if map_viewer != null and map_viewer.visible:
		_players_ask_ms -= elapsed_ms
		if _players_ask_ms <= 0:
			_players_ask_ms = PLAYERS_ASK_MS
			send(DevPackets.dev(DevPackets.PLAYERS))
	if _held_local or _held_id != 0:
		_hold(elapsed_ms)
	if vacuum:
		_vacuum(elapsed_ms)
	_tick_window_ms += elapsed_ms
	if _tick_window_ms >= 1000:
		_tps = GameClock.tick_count - _tick_count_then
		_tick_count_then = GameClock.tick_count
		_tick_window_ms = 0
	if field.camera != null and is_instance_valid(field.camera):
		field.camera.zoom = Vector2(zoom, zoom)
	if debug_info and _info != null:
		_info.text = _describe()


func _describe() -> String:
	var lines: PackedStringArray = []
	lines.append("FPS %d   TPS %d   ping %s" % [Engine.get_frames_per_second(), _tps, _get_ping()])
	lines.append("Map %d" % field.map_id)
	var player: Player = field.player
	var controller: PlayerMovementController = player.controller if player != null else null
	if controller != null:
		lines.append(
			"Position (%d, %d)   velocity (%.1f, %.1f)" % [controller.x, controller.y, controller.vx, controller.vy]
		)
		lines.append(
			"Foothold %s   layer %d"
			% [str(controller.foothold.id) if controller.foothold != null else "-", controller.layer]
		)
		lines.append("Ladder / rope %s" % ("yes" if controller.ladder_rope != null else "-"))
		lines.append("Move action %d   avatar action %s" % [controller.move_action, player.avatar.action])
	lines.append(
		"Mobs %d   players %d   drops %d" % [field.mobs.size(), field.remote_characters.size(), field.drops.size()]
	)
	return "\n".join(lines)


func _get_ping() -> String:
	var connection: ServerConnection = field.connection
	if connection is NetworkConnection:
		return "%d ms" % (connection as NetworkConnection).get_ping_ms()
	return "local"
