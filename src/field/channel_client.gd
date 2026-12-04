## Channels and leaving the game (login-and-channels.md "Channel change", "Logout to character select"): the channel
## window and its checks, the server's refusals and the move to another channel, the world list a character that
## skipped the login screen learns its world from, logging out to character select, quitting and the server's
## shutdown. The world and channel themselves stay in [member Field.world_id], [member Field.channel] etc.
class_name ChannelClient
extends FieldClient

const CANNOT_ON_MAP: String = "You cannot do that on this map."
const CANNOT_CHANGE_CHANNEL: String = "You cannot move to the requested channel."
## The channel change's exclusive gate: 500 ms since the last reply.
const CHANNEL_GATE_MS: int = 500
const LOGIN_STAGE: String = "res://login/login_stage.tscn"
## The Logout question (login-and-channels.md "Logout to character select").
const LOGOUT_QUESTION: String = "Are you sure you want to logout?"
## SP 6052: the system menu's Quit.
const QUIT_QUESTION: String = "Are you sure you want to quit?"


func register(router: MessageRouter) -> void:
	router.on(Packet.WORLD_LIST, _on_world_list)
	router.on(Packet.CHANNEL_CHANGE_REFUSED, _on_channel_change_refused)
	router.on(Packet.CHANNEL_CHANGED, _on_channel_changed)
	router.on(Packet.GO_TO_SELECT, _on_go_to_select)
	router.on(Packet.SHUTDOWN, _on_shutdown)
	# The server's position teleport: to its point, with the Teleport effect. A fall below the map asks for the fade
	# instead, so the map comes back the way it does on a map change rather than the character blinking across it.
	router.on(
		Packet.POSITION_TELEPORT,
		func(message: Dictionary) -> void:
			if field.player == null:
				return
			var target := PortalData.new()
			target.x = int(message.get("x", 0))
			target.y = int(message.get("y", 0))
			if bool(message.get("fade", false)):
				field.fade_through(
					func() -> void:
						field.player.teleport_to(target),
				)
				return
			if field.player.teleport_to(target):
				field.play_teleport_effect(),
	)
	# The map's contents are in: the fade-in can show them.
	router.on(
		Packet.FIELD_READY,
		func(_message: Dictionary) -> void:
			field.start_fade_in(),
	)


## The channel window's key, Logout and Quit.
func bind_hud() -> void:
	# Quit: closing the connection makes the server save the character (Quit Game sends nothing), then the game
	# closes.
	hud.quit_wanted.connect(
		func() -> void:
			hud.ask_yes_no(
				QUIT_QUESTION,
				func() -> void:
					if field.connection != null:
						field.connection.close()
						field.connection = null
					_quit(),
			),
	)
	hud.logout_wanted.connect(
		func() -> void:
			hud.ask_yes_no(
				LOGOUT_QUESTION,
				func() -> void:
					send(LoginPackets.logout()),
			),
	)
	hud.channel_window_wanted.connect(_open_channel_window)


## The channel window's key or the Menu's Channel entry: refused while a dialog is open, and on a map that forbids
## migration (login-and-channels.md "Channel change" 1).
func _open_channel_window() -> void:
	if hud.is_modal_open() or hud.is_npc_dialog_open() or hud.is_trade_window_open() or field.world_channels.is_empty():
		return
	# Modal: the channel key does nothing while it shows (ui-windows.md 77).
	if hud.channel_window != null and hud.channel_window.visible:
		return
	if _forbids_migration():
		hud.chat_log.add_line(CANNOT_ON_MAP, ChatType.SYSTEM)
		return
	var window: ChannelWindow = hud.show_channel_window(field.world_id, field.world_channels, field.channel)
	if not window.change_requested.is_connected(_request_channel_change):
		window.change_requested.connect(_request_channel_change)


## The client's checks before a channel change goes out, in order (login-and-channels.md "Channel change" 3): the
## exclusive gate (silent), the battle lock (not for GMs), the map's no-migrate limit. The window has closed already,
## so a refusal shows without it (ui-windows.md 77).
func _request_channel_change(target: int) -> void:
	hud.close_channel_window()
	if field.player == null or field.connection == null:
		return
	if not hud.exclusive_gate.can_send(field.player.stats.hp > 0, CHANNEL_GATE_MS):
		return
	var locked_ms: int = field.player.channel_lock_until_ms - Time.get_ticks_msec()
	if locked_ms > 0 and not field.player_stats.is_gm():
		hud.chat_log.add_line(Field.IN_BATTLE % ceili(locked_ms / 1000.0), ChatType.SYSTEM)
		return
	if _forbids_migration():
		hud.chat_log.add_line(CANNOT_ON_MAP, ChatType.SYSTEM)
		return
	# Not while crafting (login-and-channels.md "Channel change" 3.5; silent, M).
	if field.crafting_client != null and field.crafting_client.is_crafting():
		return
	hud.exclusive_gate.begin(field.player.stats.hp > 0, CHANNEL_GATE_MS)
	field.connection.send(ChannelPackets.change_channel(target))


func _forbids_migration() -> bool:
	return field.get_field_limit() & MapInfoData.FieldLimit.NO_MIGRATE != 0


## The server's refusal of a channel change (login-and-channels.md "Channel change" 5).
func _show_channel_refusal(reason: int) -> void:
	match reason:
		ChannelPackets.REFUSED_ON_MAP:
			hud.chat_log.add_line(CANNOT_ON_MAP, ChatType.SYSTEM)
		_:
			hud.chat_log.add_line(CANNOT_CHANGE_CHANNEL, ChatType.SYSTEM)


func _on_channel_change_refused(message: Dictionary) -> void:
	hud.exclusive_gate.clear()
	_show_channel_refusal(int(message["reason"]))


func _on_channel_changed(message: Dictionary) -> void:
	# A stage change lifts the fame block (characters.md "Fame" 3).
	field.character_client.fame_blocked = false
	# The server moved the character: the map is entered again on the new channel, which sends the whole
	# character as on a first login.
	field.channel = int(message["channel"])
	hud.exclusive_gate.clear()
	# The character arrives at the chase position: the nearest spawn point (login-and-channels.md 6).
	var chase: Variant = null
	if message.has("x"):
		chase = Vector2i(int(message["x"]), int(message["y"]))
	field.transfer_to(int(message["map_id"]), str(message["portal_name"]), chase, true)


func _on_world_list(message: Dictionary) -> void:
	# A character that didn't come through the login screen learns its world here: the list's "last_world" is the
	# world it plays in (the first one without it).
	var worlds: Array = message.get("worlds", [])
	if not field.world_channels.is_empty() or worlds.is_empty():
		return
	var own: Dictionary = worlds[0]
	for world: Dictionary in worlds:
		if int(world.get("id", -1)) == int(message.get("last_world", -1)):
			own = world
	field.world_id = int(own.get("id", 0))
	field.world_name = str(own.get("name", ""))
	field.world_channels = own.get("channels", [])


## Logout's end: the login stage comes back on this connection at character select (login-screens.md "Logout to
## character select"), and the field goes.
func _return_to_select(world: int, last_channel: int) -> void:
	# A logout forgets how far the inventory tabs were scrolled (live).
	ItemWindow.scroll_rows.clear()
	var stage: LoginStage = load(LOGIN_STAGE).instantiate() as LoginStage
	stage.connection = field.connection
	stage.relogin_world = world
	stage.relogin_channel = last_channel
	field.connection = null
	var parent: Node = field.get_parent()
	parent.add_child(stage)
	if field.get_tree().current_scene == field:
		field.get_tree().current_scene = stage
	field.queue_free()


func _on_go_to_select(message: Dictionary) -> void:
	# Only a non-empty re-login token goes back (an empty one does nothing).
	# The field fades out like a map change first (live); the stage then starts black and fades in.
	if not str(message.get("token", "")).is_empty():
		field.fade_through(_return_to_select.bind(int(message.get("world", 0)), int(message.get("channel", 0))))


func _on_shutdown(_message: Dictionary) -> void:
	# The server is going down: the client closes.
	_quit()


## Closes the game with its fade to black ([method ScreenScalerNode.quit_game]).
func _quit() -> void:
	var scaler: ScreenScalerNode = ScreenScalerNode.of(field)
	if scaler != null:
		scaler.quit_game()
	else:
		field.get_tree().quit()
