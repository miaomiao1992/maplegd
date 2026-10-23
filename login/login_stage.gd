## The login stage (decomp/spec/login-screens.md, login-and-channels.md, characters.md): the UI/MapLogin.img map
## seen through the book frame, with four steps (title, server select, character select, creation) whose windows
## sit in the map and scroll into view as the camera moves between Login.img's camera positions. The screen-locked
## controls (the step sign, Quit game / Back / Choose another world, the version) and the notices sit on top. The
## connection made here carries on into the game: a selected character enters its [Field].
class_name LoginStage
extends Node2D

enum Step { TITLE, SERVER_SELECT, CHAR_SELECT, NEW_CHAR }

const STEP_NAMES: Array[String] = ["Title", "ServerSelect", "CharSelect", "NewChar"]
## The window size every step window is centered with.
const WINDOW_SIZE := Vector2(800, 600)
## How long the camera takes to reach each step (easeOutQuint; login-screens.md "Steps, camera and sound"): the
## server select and back to the title 600 ms, character select 450, to and from creation 495 (330 × 1.5).
const MOVE_MS: Dictionary[Step, float] = {Step.TITLE: 600.0, Step.SERVER_SELECT: 600.0, Step.CHAR_SELECT: 450.0,
	Step.NEW_CHAR: 495.0}
const CREATION_MOVE_MS: float = 495.0
## The screen is 1366 × 768; the stage-level controls are placed in its pixels.
const SCREEN_CENTER := Vector2(683, 384)
const BGM: String = "BgmUI/TitleClassic"
## The version text ("Ver. " + the project's application/config/version): Arial 11 bold, antialiased, in the
## client's own opaque #8B8172 (login-screens.md; Login.img's LoginStart/version node is never read). Its glyph tops
## sit at y 6 (the spec's y 7 is the client's text origin).
const VERSION_FORMAT: String = "Ver. %s"
const VERSION_SETTING: String = "application/config/version"
const VERSION_RIGHT: int = 70
const VERSION_TOP: int = 6
const VERSION_SIZE: int = 11
const VERSION_COLOR := Color(0x8B8172FF)
const FRAME_LAYER: int = 5
const NOTICE_LAYER: int = 6

## The converted client data (the game's asset root).
@export_dir var asset_root: String = "res://assets_cw"

var connection: ServerConnection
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
var _banner: TextureRect
var _exit: TextureButton
var _back: TextureButton
var _world_select: TextureButton
var _entries: Array = []
var _last_selected: int = 0
var _entering: bool = false


func _ready() -> void:
	if not asset_root.is_empty():
		Assets.root = asset_root
	_art = LoginArt.layout()
	var data: MapData = load(Assets.root + "/map/login.tres") as MapData
	if _art == null or data == null:
		push_error("The login stage isn't converted (run the converter with --login).")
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
	_open_connection()
	_enter_step(Step.TITLE, 0.0)


func _build_frame() -> void:
	_frame.layer = FRAME_LAYER
	add_child(_frame)
	var frame_art: TextureRect = LoginArt.canvas(_art, "Common/classicFrame", SCREEN_CENTER)
	if frame_art != null:
		_frame.add_child(frame_art)
	_banner = TextureRect.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.position = Vector2(_art.get_vector("LoginStart/StepBanner/pos"))
	_frame.add_child(_banner)
	_exit = LoginArt.state_button(_art, "LoginStart/BtExit", Vector2(_art.get_vector("LoginStart/BtExit/pos")))
	_back = LoginArt.state_button(_art, "LoginStart/BtPrev", Vector2(_art.get_vector("LoginStart/BtPrev/pos")))
	_world_select = LoginArt.state_button(_art, "LoginStart/BtWorldSelect",
			Vector2(_art.get_vector("LoginStart/BtWorldSelect/pos")))
	_exit.pressed.connect(_ask_quit)
	_back.pressed.connect(_on_back)
	_world_select.pressed.connect(_on_world_select)
	for button: TextureButton in [_exit, _back, _world_select]:
		_frame.add_child(button)
	var version_text: String = VERSION_FORMAT % str(ProjectSettings.get_setting(VERSION_SETTING, ""))
	var version: UiText = LoginArt.text(version_text, VERSION_SIZE, true, VERSION_COLOR)
	version.font = Assets.ui_font(VERSION_SIZE, true, "arial", true)
	version.position = Vector2(
			SCREEN_CENTER.x * 2.0 - VERSION_RIGHT - ceilf(LoginArt.text_width(version, version_text)), VERSION_TOP)
	_frame.add_child(version)


## Every button sounds, as in the game (audio.md 10). The screen scaler moves the stage into its world view, so this
## follows the stage in and out of the tree.
func _enter_tree() -> void:
	if not get_tree().node_added.is_connected(Hud.add_button_sounds):
		get_tree().node_added.connect(Hud.add_button_sounds)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(Hud.add_button_sounds):
		get_tree().node_added.disconnect(Hud.add_button_sounds)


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
		_handle(message)
	if _move_elapsed_ms >= 0.0:
		_move_elapsed_ms += delta * 1000.0
		var t: float = minf(_move_elapsed_ms / _move_ms, 1.0)
		var k: float = 1.0 + pow(t - 1.0, 5.0)
		_camera.position = _move_from + ((_move_to - _move_from) * k).floor()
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
	var banner: SpriteData = _art.get_canvas("LoginStart/StepBanner/" + step_name)
	if banner != null:
		_banner.texture = banner.texture
		_banner.size = banner.texture.get_size()
	_exit.visible = step == Step.TITLE
	_back.visible = step != Step.TITLE
	_world_select.visible = step == Step.CHAR_SELECT or step == Step.NEW_CHAR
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


func _make_window(step: Step) -> Control:
	match step:
		Step.TITLE:
			var title: TitleWindow = TitleWindow.create()
			title.login_requested.connect(func(account: String, password: String) -> void:
				connection.send(Packet.login(account, password)))
			title.quit_pressed.connect(_ask_quit)
			title.notice_requested.connect(show_notice)
			return title
		Step.SERVER_SELECT:
			var servers: ServerSelectWindow = ServerSelectWindow.create()
			servers.world_clicked.connect(func(world: int) -> void: connection.send(Packet.world_select(world)))
			servers.channel_chosen.connect(_choose_channel)
			return servers
		Step.CHAR_SELECT:
			var characters: CharSelectWindow = CharSelectWindow.create()
			characters.set_characters(_entries, _last_selected)
			characters.select_pressed.connect(func(character_id: int) -> void:
				connection.send(Packet.select_character(character_id)))
			characters.new_pressed.connect(_on_new)
			characters.delete_reserve_pressed.connect(_ask_delete)
			characters.delete_cancel_pressed.connect(func(character_id: int) -> void:
				connection.send(Packet.delete_request(Packet.DELETE_CANCEL, character_id)))
			characters.delete_pressed.connect(func(character_id: int) -> void:
				connection.send(Packet.delete_request(Packet.DELETE_CHARACTER, character_id)))
			characters.back_pressed.connect(_on_back)
			return characters
	var creation: NewCharWindow = NewCharWindow.create()
	creation.check_requested.connect(func(character_name: String) -> void:
		connection.send(Packet.name_check(character_name)))
	creation.create_requested.connect(func(choice: Dictionary) -> void:
		connection.send(Packet.create_character(choice)))
	creation.cancel_pressed.connect(func() -> void: _enter_step(Step.CHAR_SELECT, CREATION_MOVE_MS))
	creation.notice_requested.connect(show_notice)
	return creation


func _set_locked(locked: bool) -> void:
	for window: Control in [_window, _old_window]:
		if window != null and "locked" in window:
			window.set(&"locked", locked)
	for button: TextureButton in [_exit, _back, _world_select]:
		button.disabled = locked


## Shows notice [param key] (OK, or Yes / No when [param question]); [param on_answer] gets the answer.
func show_notice(key: String, question: bool = false, on_answer: Callable = Callable()) -> void:
	var notice: LoginNotice = LoginNotice.create(key, question)
	if on_answer.is_valid():
		notice.answered.connect(on_answer)
	_notices.add_child(notice)


func _handle(message: Dictionary) -> void:
	match int(message.get("op", -1)):
		Packet.LOGIN_RESULT:
			var result: int = int(message["result"])
			if result == LoginServer.LoginResult.OK:
				_enter_step(Step.SERVER_SELECT, MOVE_MS[Step.SERVER_SELECT])
				connection.send(Packet.world_list_request())
			else:
				show_notice(_login_notice(result))
		Packet.WORLD_LIST:
			if _window is ServerSelectWindow:
				(_window as ServerSelectWindow).set_worlds(message["worlds"])
				# The last-connected world opens by itself (login-screens.md "Server select" 5).
				connection.send(Packet.world_select(int(message["last_world"])))
		Packet.CHANNEL_STATUS:
			if _window is ServerSelectWindow and not (message["channels"] as Array).is_empty():
				(_window as ServerSelectWindow).show_channels(int(message["world"]), message["channels"])
		Packet.CHARACTER_LIST:
			if int(message["result"]) != LoginServer.SelectResult.OK:
				show_notice("cannotProcessRequest")
				return
			_entries = message["characters"]
			_last_selected = int(message["last_selected"])
			_enter_step(Step.CHAR_SELECT, MOVE_MS[Step.CHAR_SELECT])
		Packet.NAME_CHECK_RESULT:
			_on_name_checked(int(message["result"]))
		Packet.CREATE_RESULT:
			_on_created(int(message["result"]), message.get("character", {}))
		Packet.DELETE_RESULT:
			_on_delete_result(int(message["character_id"]), int(message["result"]), int(message["reserved_at"]))
		Packet.SELECT_RESULT:
			if int(message["result"]) == LoginServer.SelectResult.OK:
				_enter_game(int(message["character_id"]), int(message["map_id"]))
			else:
				show_notice("cannotProcessRequest")


func _login_notice(result: int) -> String:
	match result:
		LoginServer.LoginResult.WRONG_PASSWORD:
			return "incorrectPassword"
		LoginServer.LoginResult.NOT_REGISTERED:
			return "notRegisteredID"
		LoginServer.LoginResult.ALREADY_LOGGED_IN:
			return "loginAlready"
		LoginServer.LoginResult.BLOCKED_ID:
			return "blockedID"
	return "loginTroubleAskSupport"


func _choose_channel(world: int, channel: int) -> void:
	connection.send(Packet.channel_select(world, channel))


func _on_new() -> void:
	var characters := _window as CharSelectWindow
	if characters != null and not characters.has_free_slot():
		show_notice("insufficientCharacterSlot")
		return
	_enter_step(Step.NEW_CHAR, CREATION_MOVE_MS)


func _on_name_checked(result: int) -> void:
	match result:
		LoginServer.NameResult.AVAILABLE:
			show_notice("availableName", true, func(yes: bool) -> void:
				if not yes and _window is NewCharWindow:
					(_window as NewCharWindow).clear_name())
		LoginServer.NameResult.IN_USE:
			show_notice("alreadyUsedName")
		LoginServer.NameResult.CANNOT_USE:
			show_notice("cannotUseThisName")
		_:
			show_notice("cannotProcessRequest")


func _on_created(result: int, entry: Dictionary) -> void:
	match result:
		LoginServer.CreateResult.OK:
			_entries.append(entry)
			_last_selected = int(entry["id"])
			_enter_step(Step.CHAR_SELECT, CREATION_MOVE_MS)
		LoginServer.CreateResult.NO_SLOTS:
			show_notice("insufficientCharacterSlot")
		LoginServer.CreateResult.CANNOT_USE_NAME:
			show_notice("cannotUseThisName")
		LoginServer.CreateResult.UNAVAILABLE_CLASS:
			show_notice("unavailableClass")
		LoginServer.CreateResult.TIMEOUT:
			show_notice("loginTimeout")
		_:
			show_notice("cannotProcessRequest")
			_enter_step(Step.CHAR_SELECT, CREATION_MOVE_MS)


func _ask_delete(character_id: int) -> void:
	show_notice("confirmDeleteCharacterPermanently", true, func(yes: bool) -> void:
		if yes:
			connection.send(Packet.delete_request(Packet.DELETE_RESERVE, character_id)))


func _on_delete_result(character_id: int, result: int, reserved_at: int) -> void:
	var characters := _window as CharSelectWindow
	match result:
		LoginServer.DeleteResult.RESERVED:
			_set_entry_reserved(character_id, reserved_at)
			if characters != null:
				characters.set_reserved(character_id, reserved_at)
		LoginServer.DeleteResult.CANCELLED:
			_set_entry_reserved(character_id, 0)
			if characters != null:
				characters.set_reserved(character_id, 0)
		LoginServer.DeleteResult.DELETED:
			_entries = _entries.filter(func(entry: Dictionary) -> bool: return int(entry["id"]) != character_id)
			if characters != null:
				characters.set_characters(_entries, _last_selected)
		_:
			show_notice("cannotProcessRequest")


func _set_entry_reserved(character_id: int, reserved_at: int) -> void:
	for entry: Dictionary in _entries:
		if int(entry["id"]) == character_id:
			entry["reserved_at"] = reserved_at


## Back: server select → (asked) the title; character select → server select; creation → character select.
func _on_back() -> void:
	if _move_elapsed_ms >= 0.0:
		return
	match _step:
		Step.SERVER_SELECT:
			show_notice("confirmReturnToLogin", true, func(yes: bool) -> void:
				if yes:
					_open_connection()
					_enter_step(Step.TITLE, MOVE_MS[Step.TITLE]))
		Step.CHAR_SELECT:
			_on_world_select()
		Step.NEW_CHAR:
			_enter_step(Step.CHAR_SELECT, CREATION_MOVE_MS)


## Choose another world: back to the server select (the world list is asked for again).
func _on_world_select() -> void:
	if _move_elapsed_ms >= 0.0:
		return
	_enter_step(Step.SERVER_SELECT, MOVE_MS[Step.SERVER_SELECT])
	connection.send(Packet.world_list_request())


func _ask_quit() -> void:
	show_notice("confirmExit", true, func(yes: bool) -> void:
		if yes:
			get_tree().quit())


## The selected character enters the game: a [Field] on its map takes over this connection.
func _enter_game(character_id: int, map_id: int) -> void:
	if _entering:
		return
	_entering = true
	connection.character_id = character_id
	var field := Field.new()
	field.name = &"Field"
	field.asset_root = asset_root
	field.map_id = map_id
	field.show_debug = false
	field.player_stats = CharacterStats.new()
	for entry: Dictionary in _entries:
		if int(entry["id"]) == character_id:
			field.player_stats.character_name = str(entry["name"])
	field.connection = connection
	connection = null
	var parent: Node = get_parent()
	parent.add_child(field)
	# The screen scaler keeps the running scene in its world view, not under the root.
	if parent == get_tree().root:
		get_tree().current_scene = field
	queue_free()
