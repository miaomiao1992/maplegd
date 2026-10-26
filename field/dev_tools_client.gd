## The admin dev tools' client side: whether this character may use them (the server's DEV_STATE), the F8 window
## ([DevToolsWindow]) and the views that are only the client's (the debug readout, the physics overlay, the camera
## zoom). Every change to the server's switches goes out as a DEV request; the server checks the admin itself.
class_name DevToolsClient
extends RefCounted

var admin: bool = false
var settings: Dictionary = {}
var debug_info: bool = false
var zoom: float = 1.0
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


func handle(message: Dictionary) -> bool:
	if int(message.get("op", -1)) != Packet.DEV_STATE:
		return false
	admin = bool(message.get("admin", false))
	settings = message.get("settings", {})
	if not admin:
		close()
	elif window != null:
		window.show_settings(settings)
	return true


## F8: opens or closes the window (admins only, in the game).
func toggle() -> void:
	if not admin:
		return
	if window != null and window.visible:
		close()
		return
	if window == null:
		window = DevToolsWindow.create()
		window.settings_changed.connect(func(values: Dictionary) -> void:
			_send.call(Packet.dev(Packet.DEV_SETTINGS, {"settings": values})))
		window.debug_info_toggled.connect(set_debug_info)
		window.hitboxes_toggled.connect(_field.set_physics_overlay)
		window.zoom_changed.connect(func(value: float) -> void: zoom = value)
		window.warp_requested.connect(func(map_id: int) -> void:
			_send.call(Packet.dev(Packet.DEV_WARP, {"map_id": map_id})))
		window.talk_requested.connect(func(npc_id: int) -> void:
			_send.call(Packet.dev(Packet.DEV_TALK, {"npc_id": npc_id})))
		window.spawn_requested.connect(func(mob_id: int, count: int) -> void:
			_send.call(Packet.dev(Packet.DEV_SPAWN, {"mob_id": mob_id, "count": count})))
		window.item_requested.connect(func(item_id: int, count: int, best: bool, drop: bool) -> void:
			_send.call(Packet.dev(Packet.DEV_ITEM, {"item_id": item_id, "count": count, "best": best, "drop": drop})))
		window.close_requested.connect(close)
		_field.hud.add_dev_tools_window(window, close)
	window.show_settings(settings)
	window.show_views(debug_info, _field.show_debug, zoom)
	window.visible = true
	_field.hud.raise_window(window)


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


## Every frame: the camera zoom and the debug readout.
func process(elapsed_ms: int) -> void:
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
		lines.append("Position (%d, %d)   velocity (%.1f, %.1f)" % [controller.x, controller.y, controller.vx,
				controller.vy])
		lines.append("Foothold %s   layer %d" % [str(controller.foothold.id) if controller.foothold != null else "-",
				controller.layer])
		lines.append("Ladder / rope %s" % ("yes" if controller.ladder_rope != null else "-"))
		lines.append("Move action %d   avatar action %s" % [controller.move_action, player.avatar.action])
	lines.append("Mobs %d   players %d   drops %d" % [_field.mobs.size(), _field.remote_characters.size(),
			_field.drops.size()])
	return "\n".join(lines)


func _get_ping() -> String:
	var connection: ServerConnection = _field.connection
	if connection is NetworkConnection:
		return "%d ms" % (connection as NetworkConnection).get_ping_ms()
	return "local"
