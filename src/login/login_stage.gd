## The login stage (decomp/spec/login-screens.md, login-and-channels.md, characters.md): the UI/MapLogin.img map
## seen through the book frame, with four steps (title, server select, character select, creation) whose windows
## sit in the map and scroll into view as the camera moves between Login.img's camera positions. The screen-locked
## controls (the step sign, Quit game / Back / Choose another world, the version) and the notices sit on top. The
## connection made here carries on into the game: a selected character enters its [Field].
class_name LoginStage
extends Node2D

enum Step {
	TITLE,
	SERVER_SELECT,
	CHAR_SELECT,
	NEW_CHAR,
}

const STEP_NAMES: Array[String] = ["Title", "ServerSelect", "CharSelect", "NewChar"]
## Each step's line in the Discord presence ([DiscordPresenceNode]).
const PRESENCE_STATES: Dictionary[Step, String] = {
	Step.TITLE: "Logging in",
	Step.SERVER_SELECT: "Selecting a world",
	Step.CHAR_SELECT: "Selecting a character",
	Step.NEW_CHAR: "Creating a character",
}
## The window size every step window is centered with.
const WINDOW_SIZE := Vector2(800, 600)
## How long the camera takes to reach each step (easeOutQuint; login-screens.md "Steps, camera and sound"): the
## server select and back to the title 600 ms, character select 450, to and from creation 495 (330 × 1.5).
const MOVE_MS: Dictionary[Step, float] = {
	Step.TITLE: 600.0,
	Step.SERVER_SELECT: 600.0,
	Step.CHAR_SELECT: 450.0,
	Step.NEW_CHAR: 495.0,
}
const CREATION_MOVE_MS: float = 495.0
const BGM: String = "BgmUI/TitleClassic"
## Entering the game fades the stage to black linearly (live recording 2026-10-24: ~300 ms), then the field fades in.
const ENTER_FADE_MS: float = 300.0
## The most a frame advances the enter fade: the frame that takes the character (the in-process server's work, the
## first sound loads) runs long, and a fade timed by it would skip most of its steps.
const ENTER_FADE_STEP_MS: float = 1000.0 / 30.0
## The login music fades out over this long when the character is accepted.
const BGM_FADE_OUT_MS: int = 1000
const FRAME_LAYER: int = 5
const NOTICE_LAYER: int = 6
## The connecting dialog shows only after this long without an answer.
const WAIT_NOTICE_DELAY_MS: float = 200.0

## The converted client data (the game's asset root).
@export_dir var asset_root: String = "res://assets_cw"

## The messages received after the character was picked (the game's first ones: the buddy list, the mail…), handed
## to the Field.
var _held_messages: Array[Dictionary] = []
var connection: ServerConnection
## After a logout (login-screens.md "Logout to character select"): the world and channel to go back to (−1: a
## fresh start). The stage then reuses [member connection], starts black on the title, asks for the world list,
## picks that world and channel by itself and fades in at the end of the move to character select.
var relogin_world: int = -1
var relogin_channel: int = 0
var _art: UiLayoutData
var _camera := Camera2D.new()
var _steps := Node2D.new()
var _frame := CanvasLayer.new()
var _notices := CanvasLayer.new()
var _bgm := Bgm.new()
var _step: Step = Step.TITLE
var _window: Control
var _old_window: Control
var _move_from := Vector2.ZERO
var _move_to := Vector2.ZERO
var _move_ms: float = 0.0
var _move_elapsed_ms: float = -1.0
var _frame_ui: LoginFrame
var _entries: Array = []
## The account's character slots in this world, from the character list.
var _slots: int = CharSelectWindow.SLOTS
## The world list as the server sent it, and the world and channel chosen.
var _worlds: Array = []
var _world: int = 0
var _channel: int = 0
var _last_selected: int = 0
## The server's clock minus this one (seconds), set by each character list.
var _server_offset_s: int = 0
var _entering: bool = false
## The enter fade's elapsed time (−1 while it isn't running), and the character it enters.
var _enter_fade_ms: float = -1.0
var _enter_args: Array = []
var _fade := ScreenFade.new()
## The connecting dialog while a world click waits for the server (null otherwise).
var _wait_notice: LoginWaitNotice


func _ready() -> void:
	if not asset_root.is_empty():
		Assets.root = asset_root
	# Only the assets: a client that joins someone else's server needs none of the server's own tables.
	var missing: String = AssetCheck.asset_problem(asset_root)
	if not missing.is_empty():
		missing += "\n%s" % AssetCheck.HOW
		# Nothing below can load without the converted client: say so once instead of a black screen.
		push_error(missing)
		add_child(MissingAssetsScreen.make(missing))
		return
	# An exported client connects where its client.cfg says (the editor keeps the in-process server).
	if Field.server_address.is_empty():
		Field.server_address = ClientConfig.get_server_address()
	_art = LoginArt.layout()
	var data: MapData = Assets.login_map()
	if _art == null or data == null:
		var unconverted: String = "The login screen isn't converted (run the converter with --login).\n%s" % AssetCheck.HOW
		push_error(unconverted)
		add_child(MissingAssetsScreen.make(unconverted))
		return
	var map: MapScene = MapSceneBuilder.build(data)
	map.name = &"Map"
	add_child(map)
	_steps.name = &"Steps"
	add_child(_steps)
	_camera.offset = Vector2(0, -FieldView.get_y_shift())
	add_child(_camera)
	_camera.make_current()
	_bgm.name = &"Bgm"
	add_child(_bgm)
	_bgm.play(BGM)
	_build_frame()
	_notices.layer = NOTICE_LAYER
	add_child(_notices)
	if relogin_world >= 0 and connection != null:
		_start_relogin()
		return
	_open_connection()
	_enter_step(Step.TITLE, 0.0)


## Back from the game: black on the title, then server select and character select pass unseen.
func _start_relogin() -> void:
	_enter_step(Step.TITLE, 0.0)
	_show_fade()
	_fade.set_brightness(0)
	_world = relogin_world
	_channel = relogin_channel
	_enter_step(Step.SERVER_SELECT, MOVE_MS[Step.SERVER_SELECT])
	connection.send(LoginPackets.world_list_request())


func _build_frame() -> void:
	_frame.layer = FRAME_LAYER
	add_child(_frame)
	_frame_ui = LoginFrame.create()
	_frame_ui.exit_pressed.connect(_quit)
	_frame_ui.back_pressed.connect(_on_back)
	_frame_ui.world_select_pressed.connect(_on_world_select)
	_frame.add_child(_frame_ui)


## Every button sounds, as in the game (audio.md 10); the hook stays for the field after the stage leaves.
func _enter_tree() -> void:
	UiSounds.watch(get_tree())


## A stage left without entering the game ends its connection.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and connection != null:
		connection.close()
		connection = null


## The connection: over the network to [member Field.server_address], else the in-process login server.
func _open_connection() -> void:
	if connection != null:
		connection.close()
	if Field.server_address.is_empty():
		connection = LocalConnection.open_login()
	else:
		connection = NetworkConnection.new(Field.server_address)


func _process(delta: float) -> void:
	if connection == null:
		return
	connection.tick(int(delta * 1000.0))
	for message: Dictionary in connection.receive():
		# Once a character is picked, the game's first messages (the buddy list, the mail…) wait for its Field.
		if _entering:
			_held_messages.append(message)
		else:
			_handle(message)
	if _enter_fade_ms >= 0.0:
		_advance_enter_fade(delta)
	if _move_elapsed_ms >= 0.0:
		_move_elapsed_ms += delta * 1000.0
		var t: float = minf(_move_elapsed_ms / _move_ms, 1.0)
		var k: float = 1.0 + pow(t - 1.0, 5.0)
		# Truncated toward zero per axis, as CW (login-screens.md "Steps, camera and sound" 2).
		var moved: Vector2 = (_move_to - _move_from) * k
		_camera.position = _move_from + Vector2(int(moved.x), int(moved.y))
		if t >= 1.0:
			_move_elapsed_ms = -1.0
			_camera.position = _move_to
			if _old_window != null:
				_old_window.queue_free()
				_old_window = null
			_set_locked(false)


## Changes to [param step]: its window is built at once, then the camera moves to the step's position over
## [param move_ms] (easeOutQuint), with input locked; ScrollUp plays.
func _enter_step(step: Step, move_ms: float) -> void:
	_close_wait()
	_step = step
	var step_name: String = STEP_NAMES[step]
	if _window != null:
		if _old_window != null:
			_old_window.queue_free()
		_old_window = _window
	_window = _make_window(step)
	var center := Vector2(_art.get_vector("CenterPos/" + step_name))
	_window.position = center - WINDOW_SIZE / 2.0
	_steps.add_child(_window)
	var target := Vector2(_art.get_vector("CameraPos/" + step_name))
	_frame_ui.set_step(step_name)
	if move_ms <= 0.0:
		_camera.position = target
		_move_elapsed_ms = -1.0
		if _old_window != null:
			_old_window.queue_free()
			_old_window = null
		_set_locked(false)
	else:
		Sfx.play(self, "UI/ScrollUp")
		_move_from = _camera.position
		_move_to = target
		_move_ms = move_ms
		_move_elapsed_ms = 0.0
		_set_locked(true)
	if _window is TitleWindow:
		(_window as TitleWindow).focus_first()
	_update_presence()


## The Discord presence shows the step, and the world and channel once one is chosen.
func _update_presence() -> void:
	var presence: DiscordPresenceNode = DiscordPresenceNode.of(self)
	if presence == null:
		return
	if _step in [Step.CHAR_SELECT, Step.NEW_CHAR]:
		presence.set_login(PRESENCE_STATES[_step], _world, _get_world_name(_world), _channel)
	else:
		presence.set_login(PRESENCE_STATES[_step])


## World [param world_id]'s name in the server's world list, or "" when it isn't listed.
func _get_world_name(world_id: int) -> String:
	for world: Dictionary in _worlds:
		if int(world.get("id", -1)) == world_id:
			return str(world.get("name", ""))
	return ""


func _make_window(step: Step) -> Control:
	match step:
		Step.TITLE:
			var title: TitleWindow = TitleWindow.create()
			title.login_requested.connect(
				func(account: String, password: String) -> void:
					connection.send(LoginPackets.login(account, password)),
			)
			title.quit_pressed.connect(_quit)
			title.notice_requested.connect(show_notice)
			return title
		Step.SERVER_SELECT:
			var servers: ServerSelectWindow = ServerSelectWindow.create()
			servers.world_clicked.connect(_select_world)
			servers.channel_chosen.connect(_choose_channel)
			return servers
		Step.CHAR_SELECT:
			var characters: CharSelectWindow = CharSelectWindow.create()
			characters.server_offset_s = _server_offset_s
			characters.slots = _slots
			characters.set_characters(_entries, _last_selected)
			characters.select_pressed.connect(
				func(character_id: int) -> void:
					connection.send(LoginPackets.select_character(character_id)),
			)
			characters.new_pressed.connect(_on_new)
			characters.delete_reserve_pressed.connect(_ask_delete)
			characters.delete_cancel_pressed.connect(
				func(character_id: int) -> void:
					connection.send(LoginPackets.delete_request(Packet.DELETE_CANCEL, character_id)),
			)
			characters.delete_pressed.connect(
				func(character_id: int) -> void:
					connection.send(LoginPackets.delete_request(Packet.DELETE_CHARACTER, character_id)),
			)
			characters.back_pressed.connect(_on_back)
			return characters
	var creation: NewCharWindow = NewCharWindow.create()
	creation.check_requested.connect(
		func(character_name: String) -> void:
			connection.send(LoginPackets.name_check(character_name)),
	)
	creation.cancel_pressed.connect(
		func() -> void:
			_enter_step(Step.CHAR_SELECT, CREATION_MOVE_MS),
	)
	creation.notice_requested.connect(show_notice)
	return creation


func _set_locked(locked: bool) -> void:
	for window: Control in [_window, _old_window]:
		if window != null and "locked" in window:
			window.set(&"locked", locked)
	_frame_ui.set_locked(locked)


## Shows notice [param key] (OK, or Yes / No when [param question]); [param on_answer] gets the answer.
func show_notice(key: String, question: bool = false, on_answer: Callable = Callable()) -> void:
	var notice: LoginNotice = LoginNotice.create(key, question)
	if on_answer.is_valid():
		notice.answered.connect(on_answer)
	_notices.add_child(notice)


func _handle(message: Dictionary) -> void:
	# Every login result closes the connecting dialog first.
	_close_wait()
	match int(message.get("op", -1)):
		Packet.LOGIN_RESULT:
			var result: int = int(message["result"])
			if result == LoginCodes.LoginResult.OK:
				_enter_step(Step.SERVER_SELECT, MOVE_MS[Step.SERVER_SELECT])
				connection.send(LoginPackets.world_list_request())
			else:
				show_notice(_login_notice(result))
		Packet.WORLD_LIST:
			_worlds = message["worlds"]
			# After a logout the stored world and channel are picked at once.
			if relogin_world >= 0:
				_choose_channel(relogin_world, relogin_channel)
				return
			if _window is ServerSelectWindow:
				(_window as ServerSelectWindow).set_worlds(message["worlds"])
				# The most recently selected world opens by itself, as if clicked (by choice; live keeps the list rolled
				# up until a world is clicked).
				var last_world: int = int(message.get("last_world", -1))
				if _worlds.any(
					func(world: Dictionary) -> bool:
						return int(world.get("id", -1)) == last_world,
				):
					_select_world(last_world)
		Packet.CHANNEL_STATUS:
			if not _window is ServerSelectWindow:
				return
			if (message["channels"] as Array).is_empty():
				# The world can't be entered: the server's failure notice, and the world click works again.
				show_notice("cannotProcessRequest")
				return
			(_window as ServerSelectWindow).show_channels(int(message["world"]), message["channels"])
		Packet.CHARACTER_LIST:
			if int(message["result"]) != LoginCodes.SelectResult.OK:
				show_notice("cannotProcessRequest")
				return
			_entries = message["characters"]
			_slots = int(message.get("slots", CharSelectWindow.SLOTS))
			if message.has("server_time"):
				_server_offset_s = int(message["server_time"]) - int(Time.get_unix_time_from_system())
			# The last used character is preselected, after a logout too (live; the spec says none).
			_last_selected = int(message["last_selected"])
			_enter_step(Step.CHAR_SELECT, MOVE_MS[Step.CHAR_SELECT])
			if relogin_world >= 0:
				relogin_world = -1
				_fade_in_after(MOVE_MS[Step.CHAR_SELECT])
		Packet.NAME_CHECK_RESULT:
			_on_name_checked(int(message["result"]))
		Packet.CREATE_RESULT:
			_on_created(int(message["result"]), message.get("character", { }))
		Packet.DELETE_RESULT:
			_on_delete_result(int(message["character_id"]), int(message["result"]), int(message["reserved_at"]))
		Packet.SELECT_RESULT:
			if int(message["result"]) == LoginCodes.SelectResult.OK:
				_enter_game(int(message["character_id"]), int(message["map_id"]), int(message.get("spawn_portal", -1)))
			else:
				show_notice("cannotProcessRequest")


## Fades the stage in from black once [param delay_ms] has passed (M: over the enter fade's 300 ms).
func _fade_in_after(delay_ms: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(delay_ms / 1000.0)
	tween.tween_method(
		func(brightness: float) -> void:
			_fade.set_brightness(int(brightness)),
		0.0,
		float(ScreenFade.MAX_BRIGHTNESS),
		ENTER_FADE_MS / 1000.0,
	)
	tween.tween_callback(_remove_fade)


## Puts the black fade over the stage (a new one after a relogin's fade-in let the last one go).
func _show_fade() -> void:
	if not is_instance_valid(_fade):
		_fade = ScreenFade.new()
	if _fade.get_parent() == null:
		_fade.name = &"Fade"
		add_child(_fade)


## Takes the fade off once the stage has faded in.
func _remove_fade() -> void:
	if is_instance_valid(_fade):
		_fade.queue_free()
	_fade = null


func _login_notice(result: int) -> String:
	match result:
		LoginCodes.LoginResult.WRONG_PASSWORD:
			return "incorrectPassword"
		LoginCodes.LoginResult.NOT_REGISTERED:
			return "notRegisteredID"
		LoginCodes.LoginResult.ALREADY_LOGGED_IN:
			return "loginAlready"
		LoginCodes.LoginResult.BLOCKED_ID:
			return "blockedID"
	return "loginTroubleAskSupport"


func _choose_channel(world: int, channel: int) -> void:
	_world = world
	_channel = channel
	connection.send(LoginPackets.channel_select(world, channel))


func _on_new() -> void:
	var characters := _window as CharSelectWindow
	if characters != null and not characters.has_free_slot():
		show_notice("insufficientCharacterSlot")
		return
	_enter_step(Step.NEW_CHAR, CREATION_MOVE_MS)


func _on_name_checked(result: int) -> void:
	match result:
		LoginCodes.NameResult.AVAILABLE:
			# "This name is available. Would you like to create a character?": OK creates it, Cancel keeps the name.
			show_notice(
				"availableName",
				true,
				func(yes: bool) -> void:
					if yes and _window is NewCharWindow:
						connection.send(LoginPackets.create_character((_window as NewCharWindow).get_choice())),
			)
		LoginCodes.NameResult.IN_USE:
			show_notice("alreadyUsedName")
		LoginCodes.NameResult.CANNOT_USE:
			show_notice("cannotUseThisName")
		_:
			show_notice("cannotProcessRequest")


func _on_created(result: int, entry: Dictionary) -> void:
	match result:
		LoginCodes.CreateResult.OK:
			_entries.append(entry)
			_last_selected = int(entry["id"])
			_enter_step(Step.CHAR_SELECT, CREATION_MOVE_MS)
		LoginCodes.CreateResult.NO_SLOTS:
			show_notice("insufficientCharacterSlot")
		LoginCodes.CreateResult.CANNOT_USE_NAME:
			show_notice("cannotUseThisName")
		LoginCodes.CreateResult.UNAVAILABLE_CLASS:
			show_notice("unavailableClass")
		LoginCodes.CreateResult.TIMEOUT:
			show_notice("loginTimeout")
		_:
			show_notice("cannotProcessRequest")
			_enter_step(Step.CHAR_SELECT, CREATION_MOVE_MS)


func _ask_delete(character_id: int) -> void:
	show_notice(
		"confirmDeleteCharacterPermanently",
		true,
		func(yes: bool) -> void:
			if yes:
				connection.send(LoginPackets.delete_request(Packet.DELETE_RESERVE, character_id)),
	)


func _on_delete_result(character_id: int, result: int, reserved_at: int) -> void:
	var characters := _window as CharSelectWindow
	match result:
		LoginCodes.DeleteResult.RESERVED:
			_set_entry_reserved(character_id, reserved_at)
			if characters != null:
				characters.set_reserved(character_id, reserved_at)
		LoginCodes.DeleteResult.CANCELED:
			_set_entry_reserved(character_id, 0)
			if characters != null:
				characters.set_reserved(character_id, 0)
		LoginCodes.DeleteResult.DELETED:
			_entries = _entries.filter(
				func(entry: Dictionary) -> bool:
					return int(entry["id"]) != character_id,
			)
			if characters != null:
				characters.set_characters(_entries, _last_selected)
		LoginCodes.DeleteResult.HOUSE_OWNER:
			_notices.add_child(LoginStatusDialog.create(LoginStatusDialog.HOUSE_OWNER_TEXT))
		_:
			show_notice("cannotProcessRequest")


func _set_entry_reserved(character_id: int, reserved_at: int) -> void:
	for entry: Dictionary in _entries:
		if int(entry["id"]) == character_id:
			entry["reserved_at"] = reserved_at


## Back: server select → the title (at once: by choice, without CW's "Return to the login screen?"); character select →
## server select; creation → character select.
func _on_back() -> void:
	if _move_elapsed_ms >= 0.0:
		return
	match _step:
		Step.SERVER_SELECT:
			_open_connection()
			_enter_step(Step.TITLE, MOVE_MS[Step.TITLE])
		Step.CHAR_SELECT:
			_on_world_select()
		Step.NEW_CHAR:
			_enter_step(Step.CHAR_SELECT, CREATION_MOVE_MS)


## A world click: SelectWorld goes out and the connecting dialog shows until the server answers (login-screens.md
## "Server select" 4), only once [constant WAIT_NOTICE_DELAY_MS] have passed: a quick answer never shows it.
func _select_world(world: int) -> void:
	connection.send(LoginPackets.world_select(world))
	_close_wait()
	var notice: LoginWaitNotice = LoginWaitNotice.create()
	notice.visible = false
	_wait_notice = notice
	_notices.add_child(notice)
	# By id, not a lambda holding the notice: a quick answer frees it first, and a freed capture logs "Lambda capture
	# at index 0 was freed".
	get_tree().create_timer(WAIT_NOTICE_DELAY_MS / 1000.0).timeout.connect(_reveal_wait.bind(notice.get_instance_id()))


## Shows the wait notice [param notice_id] once its delay passed, if it's still the one up.
func _reveal_wait(notice_id: int) -> void:
	var notice := instance_from_id(notice_id) as LoginWaitNotice
	if notice != null and notice == _wait_notice:
		notice.visible = true


func _close_wait() -> void:
	if _wait_notice != null and is_instance_valid(_wait_notice):
		_wait_notice.queue_free()
	_wait_notice = null


## Choose another world: back to the server select (the world list is asked for again).
func _on_world_select() -> void:
	if _move_elapsed_ms >= 0.0:
		return
	_enter_step(Step.SERVER_SELECT, MOVE_MS[Step.SERVER_SELECT])
	connection.send(LoginPackets.world_list_request())


## Quit game: at once (by choice, without CW's "Are you ready to exit?").
func _quit() -> void:
	var scaler: ScreenScalerNode = ScreenScalerNode.of(self)
	if scaler != null:
		scaler.quit_game()
	else:
		get_tree().quit()


## Fades the stage out (300 ms, linear, as live), then enters the game.
func _enter_game(character_id: int, map_id: int, spawn_portal: int = -1) -> void:
	if _entering:
		return
	_entering = true
	_set_locked(true)
	# The server accepted the character: Game/GameIn plays now, on character select, and the login music fades out
	# over 1 s, outliving the stage (live recording 2026-10-24; audio.md 6).
	Sfx.play(self, "Game/GameIn")
	_bgm.reparent(get_tree().root)
	_bgm.play("", BGM_FADE_OUT_MS)
	get_tree().create_timer(BGM_FADE_OUT_MS / 1000.0).timeout.connect(_bgm.queue_free)
	_show_fade()
	_enter_args = [character_id, map_id, spawn_portal]
	_enter_fade_ms = 0.0


## One frame of the enter fade (at most [constant ENTER_FADE_STEP_MS] of it); the field starts at black.
func _advance_enter_fade(delta: float) -> void:
	_enter_fade_ms += minf(delta * 1000.0, ENTER_FADE_STEP_MS)
	_fade.set_brightness(int(ScreenFade.MAX_BRIGHTNESS * (1.0 - minf(_enter_fade_ms / ENTER_FADE_MS, 1.0))))
	if _enter_fade_ms >= ENTER_FADE_MS:
		_enter_fade_ms = -1.0
		_start_field.callv(_enter_args)


## The selected character enters the game: a [Field] on its map takes over this connection.
func _start_field(character_id: int, map_id: int, spawn_portal: int = -1) -> void:
	connection.character_id = character_id
	var field := Field.new()
	field.name = &"Field"
	field.asset_root = asset_root
	field.map_id = map_id
	field.spawn_portal_id = spawn_portal
	field.show_debug = false
	field.player_stats = CharacterStats.new()
	for entry: Dictionary in _entries:
		if int(entry["id"]) == character_id:
			field.player_stats.character_name = str(entry["name"])
	field.connection = connection
	field.held_messages = _held_messages
	field.fade_in_on_start = true
	# The channel window shows the login's world list.
	field.world_id = _world
	field.world_name = _get_world_name(_world)
	field.channel = _channel
	for world: Dictionary in _worlds:
		if int(world.get("id", -1)) == _world:
			field.world_channels = world.get("channels", [])
	connection = null
	var parent: Node = get_parent()
	parent.add_child(field)
	# The screen scaler keeps the running scene in its world view, not under the root.
	if parent == get_tree().root:
		get_tree().current_scene = field
	queue_free()
