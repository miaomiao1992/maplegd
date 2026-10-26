## The admin dev tools' client side: whether this character may use them (the server's DEV_STATE), the F8 window
## ([DevToolsWindow]) and the views that are only the client's (the debug readout, the physics overlay, the camera
## zoom). Every change to the server's switches goes out as a DEV request; the server checks the admin itself.
class_name DevToolsClient
extends RefCounted

const BODY_HALF_WIDTH: float = 20.0
const BODY_HEIGHT: float = 65.0
const HOLD_SEND_MS: int = 50
## The mob vacuum sends its cursor this often.
const VACUUM_SEND_MS: int = 100

var admin: bool = false
var settings: Dictionary = { }
var debug_info: bool = false
var zoom: float = 1.0
## The player pickup is armed (left click on a player grabs it), and the mob vacuum is on.
var pickup: bool = false
var vacuum: bool = false
## The held character: the local player or a remote one (by id), with where the cursor was each frame.
var _held_local: bool = false
var _held_id: int = 0
var _hold_velocity := Vector2.ZERO
var _last_hold_at := Vector2.ZERO
var _hold_send_ms: int = 0
## The cursor in map coordinates, from the field's last mouse event.
var cursor := Vector2.ZERO
var _vacuum_send_ms: int = 0
var window: DevToolsWindow
var _field: Field
var _send: Callable
var _info: Label
## The game ticks counted over the last second, for the readout.
var _tps: int = 0
var _tick_window_ms: int = 0
var _tick_count_then: int = 0


func _init(field: Field, send: Callable) -> void:
	_field = field
	_send = send
	_tick_count_then = GameClock.tick_count


func register(router: MessageRouter) -> void:
	router.on(Packet.DEV_HOLD, apply_hold)
	router.on(Packet.DEV_STATE, _on_dev_state)


## Whether this character may use the tools, and the server's switches (DEV_STATE).
func _on_dev_state(message: Dictionary) -> void:
	admin = bool(message.get("admin", false))
	settings = message.get("settings", { })
	_apply_overrides()
	if not admin:
		close()
	elif window != null:
		window.show_settings(settings)


## The server's stat overrides and attack speed, applied to this client's own stats and swings.
func _apply_overrides() -> void:
	var overrides: Dictionary = settings.get("stat_overrides", { }) if admin else { }
	WeaponAttack.override_speed = int(settings.get("attack_speed", -1)) if admin else -1
	if _field.player_stats != null:
		_field.player_stats.overrides = overrides.duplicate()
	if _field.player != null:
		_field.player.apply_stat_change({ })


## F8: opens or closes the window (admins only, in the game).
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
				_send.call(Packet.dev(Packet.DEV_SETTINGS, { "settings": values })),
		)
		window.debug_info_toggled.connect(set_debug_info)
		window.hitboxes_toggled.connect(_field.set_physics_overlay)
		window.zoom_changed.connect(
			func(value: float) -> void:
				zoom = value,
		)
		window.warp_requested.connect(
			func(map_id: int) -> void:
				_send.call(Packet.dev(Packet.DEV_WARP, { "map_id": map_id })),
		)
		window.talk_requested.connect(
			func(npc_id: int) -> void:
				_send.call(Packet.dev(Packet.DEV_TALK, { "npc_id": npc_id })),
		)
		window.spawn_requested.connect(
			func(mob_id: int, count: int) -> void:
				_send.call(Packet.dev(Packet.DEV_SPAWN, { "mob_id": mob_id, "count": count })),
		)
		window.item_requested.connect(
			func(item_id: int, count: int, best: bool, drop: bool) -> void:
				_send.call(
					Packet.dev(Packet.DEV_ITEM, { "item_id": item_id, "count": count, "best": best, "drop": drop })
				),
		)
		window.pickup_toggled.connect(
			func(on: bool) -> void:
				pickup = on,
		)
		window.vacuum_toggled.connect(set_vacuum)
		window.stats_requested.connect(
			func(values: Dictionary) -> void:
				_send.call(Packet.dev(Packet.DEV_STATS, { "values": values })),
		)
		window.look_requested.connect(
			func(skin: int, face: int, hair: int) -> void:
				_send.call(Packet.dev(Packet.DEV_LOOK, { "skin": skin, "face": face, "hair": hair })),
		)
		window.buff_requested.connect(
			func(skill_id: int, level: int) -> void:
				_send.call(Packet.dev(Packet.DEV_BUFF, { "skill_id": skill_id, "level": level })),
		)
		window.quest_requested.connect(
			func(quest_id: int, state: int, value: String) -> void:
				_send.call(Packet.dev(Packet.DEV_QUEST, { "quest_id": quest_id, "state": state, "value": value })),
		)
		window.slots_requested.connect(
			func(slots: Dictionary, storage: int) -> void:
				_send.call(Packet.dev(Packet.DEV_SLOTS, { "slots": slots, "storage": storage })),
		)
		window.pet_requested.connect(
			func(values: Dictionary) -> void:
				_send.call(Packet.dev(Packet.DEV_PET, values)),
		)
		window.refresh_requested.connect(_fill_character)
		window.close_requested.connect(close)
		_field.hud.add_dev_tools_window(window, close)
	window.show_settings(settings)
	window.show_views(debug_info, _field.show_debug, zoom, pickup, vacuum)
	_fill_character()
	window.visible = true
	_field.hud.raise_window(window)


## Fills the Character tab from the character as this client knows it.
func _fill_character() -> void:
	if window == null or _field.player_stats == null:
		return
	# The skin is the body part's id past the base body.
	var look: Dictionary = { }
	if _field.player != null:
		for entry: Array in _field.player.look:
			if str(entry[0]).is_empty() and int(entry[1]) >= AvatarLook.BODY_ID and int(entry[1]) < AvatarLook.HEAD_ID:
				look["skin"] = int(entry[1]) - AvatarLook.BODY_ID
	window.show_character(_field.player_stats, settings, look, ItemWindow.slot_counts, StorageRules.DEFAULT_SLOTS, { })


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
		_field.hud.add_overlay(_info)
	if _info != null:
		_info.visible = on


## Mouse 4 toggles the mob vacuum; with the pickup armed, a left press on a character grabs it and the release
## throws it. True when the event was used.
func handle_input(event: InputEvent) -> bool:
	if not admin:
		return false
	var button := event as InputEventMouseButton
	if button == null:
		return false
	if button.button_index == MOUSE_BUTTON_XBUTTON1 and button.pressed:
		set_vacuum(not vacuum)
		if window != null:
			window.show_views(debug_info, _field.show_debug, zoom, pickup, vacuum)
		return true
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
	_send.call(Packet.dev(Packet.DEV_VACUUM, { "on": on }))


## A character under the cursor: the local player first, then the others.
func _grab() -> bool:
	var player: Player = _field.player
	if player != null and _is_under_cursor(player):
		_held_local = true
	else:
		for remote: RemoteCharacter in _field.remote_characters.values():
			if _is_under_cursor(remote):
				_held_id = remote.character_id
				break
	if not _held_local and _held_id == 0:
		return false
	_last_hold_at = _get_cursor()
	_hold_velocity = Vector2.ZERO
	return true


func _let_go() -> void:
	var at: Vector2 = _get_cursor()
	if _held_local and _field.player != null:
		_field.player.controller.release(_hold_velocity.x, _hold_velocity.y)
	elif _held_id != 0:
		_send.call(
			Packet.dev(
				Packet.DEV_DRAG,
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


func _get_cursor() -> Vector2:
	return cursor


## Holds the grabbed character at the cursor (the map's bounds keep it in), measuring the cursor's velocity for the
## throw; a held remote character's position goes to its client every [constant HOLD_SEND_MS].
func _hold(elapsed_ms: int) -> void:
	var at: Vector2 = _get_cursor()
	if elapsed_ms > 0:
		_hold_velocity = _hold_velocity.lerp((at - _last_hold_at) * 1000.0 / elapsed_ms, 0.5)
	_last_hold_at = at
	if _held_local and _field.player != null:
		_field.player.controller.hold_at(at.x, at.y)
		return
	_hold_send_ms += elapsed_ms
	if _hold_send_ms >= HOLD_SEND_MS:
		_hold_send_ms = 0
		_send.call(
			Packet.dev(
				Packet.DEV_DRAG,
				{ "character_id": _held_id, "x": at.x, "y": at.y, "vx": 0.0, "vy": 0.0, "held": true },
			)
		)


## The mob vacuum: every mob this client controls has its AI copy kept at the cursor (within the map's bounds), and
## every [constant VACUUM_SEND_MS] the server snaps every mob there for everyone.
func _vacuum(elapsed_ms: int) -> void:
	var at: Vector2 = _get_cursor()
	for mob: Mob in _field.mobs:
		if mob.controlled and mob.controller != null and not mob.is_dead():
			mob.controller.place(roundi(at.x), roundi(at.y), 0.0, 0.0, mob.controller.move_action)
			# The drawn copy too: a controlled mob's own path would otherwise play its old moves first.
			mob.playback.path.elements.clear()
			mob.playback.place(roundi(at.x), roundi(at.y), 0.0, 0.0, mob.playback.move_action)
	_vacuum_send_ms += elapsed_ms
	if _vacuum_send_ms >= VACUUM_SEND_MS:
		_vacuum_send_ms = 0
		_send.call(Packet.dev(Packet.DEV_VACUUM_AT, { "x": roundi(at.x), "y": roundi(at.y) }))


## This client's character held or thrown by an admin (DEV_HOLD).
func apply_hold(message: Dictionary) -> void:
	var player: Player = _field.player
	if player == null:
		return
	if bool(message.get("held", false)):
		player.controller.hold_at(float(message.get("x", 0)), float(message.get("y", 0)))
	else:
		player.controller.hold_at(float(message.get("x", 0)), float(message.get("y", 0)))
		player.controller.release(float(message.get("vx", 0)), float(message.get("vy", 0)))


## Every frame: the camera zoom and the debug readout.
func process(elapsed_ms: int) -> void:
	if _held_local or _held_id != 0:
		_hold(elapsed_ms)
	if vacuum:
		_vacuum(elapsed_ms)
	_tick_window_ms += elapsed_ms
	if _tick_window_ms >= 1000:
		_tps = GameClock.tick_count - _tick_count_then
		_tick_count_then = GameClock.tick_count
		_tick_window_ms = 0
	if _field.camera != null and is_instance_valid(_field.camera):
		_field.camera.zoom = Vector2(zoom, zoom)
	if debug_info and _info != null:
		_info.text = _describe()


func _describe() -> String:
	var lines: PackedStringArray = []
	lines.append("FPS %d   TPS %d   ping %s" % [Engine.get_frames_per_second(), _tps, _get_ping()])
	lines.append("Map %d" % _field.map_id)
	var player: Player = _field.player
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
		"Mobs %d   players %d   drops %d" % [_field.mobs.size(), _field.remote_characters.size(), _field.drops.size()]
	)
	return "\n".join(lines)


func _get_ping() -> String:
	var connection: ServerConnection = _field.connection
	if connection is NetworkConnection:
		return "%d ms" % (connection as NetworkConnection).get_ping_ms()
	return "local"
