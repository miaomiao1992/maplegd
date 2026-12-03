## The login server (login_server.gd) on a test SqliteStore under user://gut_tmp/field: logging
## in (auto_register), the world and channel lists, name checks, creating, deleting and selecting
## characters, entering the game and logging back out to select.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

const FOLDER: String = "user://gut_tmp/field"
## One database per process: another run of the suite at the same time keeps its own file.
const DB_FORMAT: String = "user://gut_tmp/field/login_%d.db"
const WORLD: int = WorldServer.DEFAULT_ID

var db_path: String = DB_FORMAT % OS.get_process_id()
var harness: Harness
var store: SqliteStore
var login: LoginServer


func before_each() -> void:
	seed(37)
	_remove_database()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	harness = Harness.new(2)
	store = SqliteStore.new()
	assert_true(store.open(db_path), "the test database opens")
	harness.world.store = store
	login = LoginServer.new(harness.world)
	login.auto_register = true


func after_each() -> void:
	store.close()
	harness.world.store = null
	_remove_database()


## The folder goes once it is empty (another run's database keeps it).
func after_all() -> void:
	DirAccess.remove_absolute(FOLDER)


func _remove_database() -> void:
	for path: String in [db_path, db_path + "-journal"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


## Sends [param message] from [param session] and runs the login server once.
func _ask(session: ClientSession, message: Dictionary) -> Array[Dictionary]:
	session.send_to_server(MessageCodec.round_trip(message))
	login.tick()
	return Harness.take(session)


## A session logged in as [param account] with channel [param channel] of the world picked.
func _logged_in(account: String = "tester", channel: int = 0) -> ClientSession:
	var session: ClientSession = login.connect_client()
	_ask(session, LoginPackets.login(account, "secret"))
	_ask(session, LoginPackets.channel_select(WORLD, channel))
	return session


## A valid creation choice named [param character_name]: each first allowed look, stats 12/5/4/4.
func _choice(character_name: String) -> Dictionary:
	var rules: CreationRules = Assets.creation_rules()
	var looks: Dictionary = rules.looks[0]
	var hair_colors: Dictionary = looks["hair_colors"]
	return {
		"name": character_name,
		"gender": 0,
		"skin": int(rules.skins[0]),
		"face": int(looks["face"][0]),
		"hair": int((hair_colors.values()[0] as Array)[0]),
		"top": int(looks["top"][0]),
		"bottom": int(looks["bottom"][0]),
		"shoes": int(looks["shoes"][0]),
		"weapon": int(looks["weapon"][0]),
		"strength": 12,
		"dexterity": 5,
		"intelligence": 4,
		"luck": 4,
	}


## Creates [param character_name] for [param session] and returns its id.
func _create(session: ClientSession, character_name: String) -> int:
	var result: Dictionary = _ask(session, LoginPackets.create_character(_choice(character_name)))[0]
	return int(result["character"].get("id", 0))


func test_login_registers_a_new_account() -> void:
	var session: ClientSession = login.connect_client()
	var replies: Array[Dictionary] = _ask(session, LoginPackets.login("tester", "secret"))
	assert_eq(replies.size(), 1)
	assert_eq(int(replies[0]["result"]), LoginCodes.LoginResult.OK)
	assert_eq(replies[0]["account"], "tester")
	assert_false(bool(replies[0]["gm"]))
	assert_gt(session.account_id, 0)
	assert_eq(session.account_name, "tester")
	assert_false(store.find_account("tester").is_empty())


func test_login_refusals() -> void:
	_logged_in("tester")
	var other: ClientSession = login.connect_client()
	var result: Dictionary = _ask(other, LoginPackets.login("tester", "secret"))[0]
	assert_eq(int(result["result"]), LoginCodes.LoginResult.ALREADY_LOGGED_IN)
	result = _ask(other, LoginPackets.login("tester", "wrong"))[0]
	assert_eq(int(result["result"]), LoginCodes.LoginResult.WRONG_PASSWORD)
	result = _ask(other, LoginPackets.login("", "secret"))[0]
	assert_eq(int(result["result"]), LoginCodes.LoginResult.TROUBLE)
	login.auto_register = false
	result = _ask(other, LoginPackets.login("stranger", "secret"))[0]
	assert_eq(int(result["result"]), LoginCodes.LoginResult.NOT_REGISTERED)
	assert_eq(other.account_id, 0)


func test_requests_before_login_are_ignored() -> void:
	var session: ClientSession = login.connect_client()
	assert_eq(_ask(session, LoginPackets.world_list_request()), [] as Array[Dictionary])
	assert_eq(_ask(session, LoginPackets.name_check("Somebody")), [] as Array[Dictionary])


func test_world_list_and_channel_status() -> void:
	var session: ClientSession = login.connect_client()
	_ask(session, LoginPackets.login("tester", "secret"))
	var worlds: Array[Dictionary] = _ask(session, LoginPackets.world_list_request())
	assert_eq(worlds, [LoginPackets.world_list(harness.world.get_world_list(), WORLD)] as Array[Dictionary])
	assert_snapshot("field/login_world_list", worlds[0])
	var status: Array[Dictionary] = _ask(session, LoginPackets.world_select(WORLD))
	var channels: Array = [
		{ "id": 0, "load": 0, "status": LoginCodes.ChannelStatus.NORMAL },
		{ "id": 1, "load": 0, "status": LoginCodes.ChannelStatus.NORMAL },
	]
	assert_eq(status, [LoginPackets.channel_status(WORLD, channels)] as Array[Dictionary])
	assert_eq(_ask(session, LoginPackets.world_select(3)), [LoginPackets.channel_status(3, [])] as Array[Dictionary])


func test_channel_select_sends_the_character_list() -> void:
	var session: ClientSession = login.connect_client()
	_ask(session, LoginPackets.login("tester", "secret"))
	var listed: Dictionary = _ask(session, LoginPackets.channel_select(WORLD, 1))[0]
	assert_eq(int(listed["result"]), LoginCodes.SelectResult.OK)
	assert_eq(listed["characters"], [])
	assert_eq(int(listed["slots"]), LoginServer.SLOTS)
	assert_eq([session.world, session.channel], [WORLD, 1])
	var failed: Dictionary = _ask(session, LoginPackets.channel_select(WORLD, 5))[0]
	assert_eq(int(failed["result"]), LoginCodes.SelectResult.FAILED)


func test_name_checks() -> void:
	var session: ClientSession = _logged_in()
	var cases: Array = [
		["Abc", LoginCodes.NameResult.CANNOT_USE],
		["Good Name", LoginCodes.NameResult.CANNOT_USE],
		["IlIlName", LoginCodes.NameResult.CANNOT_USE],
		["Freshling", LoginCodes.NameResult.AVAILABLE],
	]
	for entry: Array in cases:
		var expected: Dictionary = LoginPackets.name_check_result(entry[0], entry[1])
		assert_eq(_ask(session, LoginPackets.name_check(entry[0])), [expected] as Array[Dictionary], entry[0])
	_create(session, "Freshling")
	var taken: Dictionary = LoginPackets.name_check_result("freshling", LoginCodes.NameResult.IN_USE)
	assert_eq(_ask(session, LoginPackets.name_check("freshling")), [taken] as Array[Dictionary])


func test_creating_a_character() -> void:
	var session: ClientSession = _logged_in()
	var result: Dictionary = _ask(session, LoginPackets.create_character(_choice("Newbie")))[0]
	assert_eq(int(result["result"]), LoginCodes.CreateResult.OK)
	var entry: Dictionary = result["character"]
	assert_eq(entry["name"], "Newbie")
	assert_eq(int(entry["level"]), 1)
	assert_eq(int(entry["map_id"]), LoginServer.START_MAP)
	assert_eq(int(entry["stats"]["strength"]), 12)
	# Body, head, face, hair and the four starting items.
	assert_eq((entry["look"] as Array).size(), 8)
	var listed: Dictionary = _ask(session, LoginPackets.channel_select(WORLD, 0))[0]
	assert_eq((listed["characters"] as Array).size(), 1)


func test_creation_refusals() -> void:
	var session: ClientSession = _logged_in()
	var bad_stats: Dictionary = _choice("Cheater")
	bad_stats["strength"] = 13
	var result: Dictionary = _ask(session, LoginPackets.create_character(bad_stats))[0]
	assert_eq(int(result["result"]), LoginCodes.CreateResult.UNAVAILABLE_CLASS)
	result = _ask(session, LoginPackets.create_character(_choice("x")))[0]
	assert_eq(int(result["result"]), LoginCodes.CreateResult.CANNOT_USE_NAME)
	for index: int in LoginServer.SLOTS:
		_create(session, "Alt%d" % index)
	result = _ask(session, LoginPackets.create_character(_choice("Fourth")))[0]
	assert_eq(int(result["result"]), LoginCodes.CreateResult.NO_SLOTS)


func test_create_before_choosing_a_world_is_restricted() -> void:
	var session: ClientSession = login.connect_client()
	_ask(session, LoginPackets.login("tester", "secret"))
	var result: Dictionary = _ask(session, LoginPackets.create_character(_choice("Early")))[0]
	assert_eq(int(result["result"]), LoginCodes.CreateResult.RESTRICTED)


func test_deletion_needs_a_reservation_and_the_wait() -> void:
	var session: ClientSession = _logged_in()
	var character_id: int = _create(session, "Doomed")
	var too_soon: Dictionary = _ask(session, LoginPackets.delete_request(Packet.DELETE_CHARACTER, character_id))[0]
	assert_eq(int(too_soon["result"]), LoginCodes.DeleteResult.TOO_SOON, "not reserved")
	var reserved: Dictionary = _ask(session, LoginPackets.delete_request(Packet.DELETE_RESERVE, character_id))[0]
	assert_eq(int(reserved["result"]), LoginCodes.DeleteResult.RESERVED)
	assert_gt(int(reserved["reserved_at"]), 0)
	too_soon = _ask(session, LoginPackets.delete_request(Packet.DELETE_CHARACTER, character_id))[0]
	assert_eq(int(too_soon["result"]), LoginCodes.DeleteResult.TOO_SOON, "the 5-minute wait")
	var blocked: Dictionary = _ask(session, LoginPackets.select_character(character_id))[0]
	assert_eq(int(blocked["result"]), LoginCodes.SelectResult.DELETION_PENDING)
	var cancelled: Dictionary = _ask(session, LoginPackets.delete_request(Packet.DELETE_CANCEL, character_id))[0]
	assert_eq(cancelled, LoginPackets.delete_result(character_id, LoginCodes.DeleteResult.CANCELED))
	# A reservation old enough lets the deletion through.
	var record: Dictionary = store.get_character(character_id)
	var data: Dictionary = record["data"]
	var now: int = int(Time.get_unix_time_from_system())
	data["delete_reserved_at"] = now - LoginServer.DELETE_WAIT_LOW_S - 1
	store.save_character(character_id, data)
	var deleted: Dictionary = _ask(session, LoginPackets.delete_request(Packet.DELETE_CHARACTER, character_id))[0]
	assert_eq(deleted, LoginPackets.delete_result(character_id, LoginCodes.DeleteResult.DELETED))
	assert_true(store.get_character(character_id).is_empty())


func test_cannot_touch_another_accounts_character() -> void:
	var owner_session: ClientSession = _logged_in("first")
	var character_id: int = _create(owner_session, "Mine")
	var other: ClientSession = _logged_in("second")
	var reserve: Dictionary = LoginPackets.delete_request(Packet.DELETE_RESERVE, character_id)
	var result: Dictionary = _ask(other, reserve)[0]
	assert_eq(int(result["result"]), LoginCodes.DeleteResult.FAILED)
	result = _ask(other, LoginPackets.select_character(character_id))[0]
	assert_eq(result, LoginPackets.select_result(LoginCodes.SelectResult.FAILED))


func test_selecting_enters_the_game_on_the_chosen_channel() -> void:
	var session: ClientSession = _logged_in("tester", 1)
	var character_id: int = _create(session, "Player")
	var selected: Array[Dictionary] = _ask(session, LoginPackets.select_character(character_id))
	# The result comes first: the client holds what follows (the buddy list…) for the game.
	assert_eq(selected[0], LoginPackets.select_result(LoginCodes.SelectResult.OK, character_id, LoginServer.START_MAP))
	assert_false(Harness.first_op(selected, Packet.BUDDY_LIST).is_empty(), "the buddy list after it")
	assert_eq(session.character.id, character_id)
	assert_true(session in harness.world.channels[1].sessions)
	# The client loads the start map; the channel's server takes its ENTER_FIELD.
	session.send_to_server(TransferPackets.enter_field(LoginServer.START_MAP))
	harness.tick()
	var entered: Array[Dictionary] = Harness.take(session)
	assert_eq(session.field.map_id, LoginServer.START_MAP)
	assert_eq(int(Harness.first_op(entered, Packet.CHARACTER_DATA)["channel"]), 1)
	assert_eq(int(Harness.first_op(entered, Packet.DEV_STATE)["admin"]), 0, "no gm flag: not an admin")
	var account: Dictionary = store.get_account(session.account_id)
	assert_eq(int((account["data"]["last_selected"] as Dictionary).values()[0]), character_id)


func test_logout_returns_to_the_login_server() -> void:
	var session: ClientSession = _logged_in()
	var character_id: int = _create(session, "Returner")
	_ask(session, LoginPackets.select_character(character_id))
	session.send_to_server(TransferPackets.enter_field(LoginServer.START_MAP))
	harness.tick()
	Harness.take(session)
	session.character.stats.meso = 777
	session.send_to_server(LoginPackets.logout())
	session.send_to_server(LoginPackets.world_list_request())
	harness.tick()
	assert_null(session.character)
	login.tick()
	var replies: Array[Dictionary] = Harness.take(session)
	assert_eq(Harness.ops(replies), [Packet.GO_TO_SELECT, Packet.WORLD_LIST] as Array[int])
	var saved: Dictionary = store.get_character(character_id)
	assert_eq(int(saved["data"]["stats"]["meso"]), 777, "saved on logout")


## Entering the game starts the chat log with the welcome line (a live capture).
func test_entering_the_game_sends_the_welcome_line() -> void:
	var session: ClientSession = _logged_in()
	var character_id: int = _create(session, "Greeted")
	_ask(session, LoginPackets.select_character(character_id))
	session.send_to_server(TransferPackets.enter_field(LoginServer.START_MAP))
	harness.tick()
	var line: Dictionary = Harness.first_op(Harness.take(session), Packet.CHAT_LINE)
	assert_eq(line, ChatPackets.chat_line(GameServer.WELCOME_LINE, ChatType.YELLOW))


## The character list after a logout preselects the character just played (live).
func test_the_list_after_a_logout_names_the_last_character() -> void:
	var session: ClientSession = _logged_in()
	_create(session, "Other")
	var character_id: int = _create(session, "Played")
	_ask(session, LoginPackets.select_character(character_id))
	session.send_to_server(TransferPackets.enter_field(LoginServer.START_MAP))
	harness.tick()
	Harness.take(session)
	session.send_to_server(LoginPackets.logout())
	session.send_to_server(LoginPackets.world_list_request())
	harness.tick()
	login.tick()
	Harness.take(session)
	var listed: Array[Dictionary] = _ask(session, LoginPackets.channel_select(WORLD, 0))
	assert_eq(int(Harness.first_op(listed, Packet.CHARACTER_LIST)["last_selected"]), character_id)


## Logging out keeps the spawn point nearest to the character; selecting it again spawns there (live).
func test_logging_back_in_spawns_at_the_nearest_spawn_point() -> void:
	var session: ClientSession = _logged_in()
	var character_id: int = _create(session, "Wanderer")
	_ask(session, LoginPackets.select_character(character_id))
	session.send_to_server(TransferPackets.enter_field(LoginServer.START_MAP))
	harness.tick()
	Harness.take(session)
	session.character.x = 100000
	var nearest: PortalData = harness.world.channels[session.channel].get_nearest_spawn_point(session)
	assert_not_null(nearest)
	session.send_to_server(LoginPackets.logout())
	harness.tick()
	var saved: Dictionary = store.get_character(character_id)
	assert_eq(int(saved["data"]["spawn_portal"]), nearest.id, "saved on logout")
	session.send_to_server(LoginPackets.world_list_request())
	harness.tick()
	login.tick()
	Harness.take(session)
	var selected: Array[Dictionary] = _ask(session, LoginPackets.select_character(character_id))
	var result: Dictionary = Harness.first_op(selected, Packet.SELECT_RESULT)
	assert_eq(int(result["spawn_portal"]), nearest.id, "the client spawns there")


## A character whose saved map sets forcedReturn logs back in to that return map, at its default spawn: the map must
## not be re-entered from the outside (decomp/spec/field.md, the server alone handles forcedReturn on login).
func test_logging_back_in_follows_the_maps_forced_return() -> void:
	var session: ClientSession = _logged_in()
	var character_id: int = _create(session, "Boss")
	var record: Dictionary = store.get_character(character_id)
	var data: Dictionary = record["data"]
	data["map_id"] = Helpers.MUSHMOM_HOUSE
	data["spawn_portal"] = 0
	assert_true(store.save_character(character_id, data))
	var selected: Array[Dictionary] = _ask(session, LoginPackets.select_character(character_id))
	var result: Dictionary = Harness.first_op(selected, Packet.SELECT_RESULT)
	assert_eq(int(result["map_id"]), Helpers.HENESYS, "the client is sent to the return map")
	assert_eq(int(result["spawn_portal"]), -1, "at the map's default spawn")
	assert_eq(session.character.map_id, Helpers.HENESYS)
	session.send_to_server(TransferPackets.enter_field(Helpers.HENESYS))
	harness.tick()
	Harness.take(session)
	assert_eq(session.field.map_id, Helpers.HENESYS)


## A saved map without a forcedReturn is where the character logs back in.
func test_logging_back_in_keeps_an_ordinary_map() -> void:
	var session: ClientSession = _logged_in()
	var character_id: int = _create(session, "Camper")
	var record: Dictionary = store.get_character(character_id)
	var data: Dictionary = record["data"]
	data["map_id"] = Helpers.SNAIL_GROUND
	assert_true(store.save_character(character_id, data))
	var selected: Array[Dictionary] = _ask(session, LoginPackets.select_character(character_id))
	var result: Dictionary = Harness.first_op(selected, Packet.SELECT_RESULT)
	assert_eq(int(result["map_id"]), Helpers.SNAIL_GROUND)
	assert_eq(session.character.map_id, Helpers.SNAIL_GROUND)


func test_disconnect_frees_the_account() -> void:
	var session: ClientSession = _logged_in()
	login.disconnect_client(session)
	assert_false(session in login.sessions)
	var again: ClientSession = login.connect_client()
	var result: Dictionary = _ask(again, LoginPackets.login("tester", "secret"))[0]
	assert_eq(int(result["result"]), LoginCodes.LoginResult.OK)


func test_gm_account_logs_in_as_an_admin() -> void:
	var session: ClientSession = login.connect_client()
	_ask(session, LoginPackets.login("boss", "secret"))
	login.disconnect_client(session)
	store.set_account_gm(store.find_account("boss")["id"], true)
	var again: ClientSession = login.connect_client()
	var result: Dictionary = _ask(again, LoginPackets.login("boss", "secret"))[0]
	assert_true(bool(result["gm"]))
	assert_true(bool(again.account_data.get("gm", false)))
