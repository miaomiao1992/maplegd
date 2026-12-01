## LoginServer (server/login_server.gd; login-and-channels.md, characters.md) against a temporary
## SQLite store: password hashing, login results (auto-register, wrong password, one login per
## account), the world / channel lists, name checks, creation rules, the deletion steps and the
## list entry built from a record.
extends "res://test/fixtures/cw_test.gd"

const TMP_DIR: String = "user://gut_tmp/server"
const DB_PATH: String = "user://gut_tmp/server/login.db"

var harness: RefCounted
var store: SqliteStore
var login: LoginServer


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	DirAccess.remove_absolute(DB_PATH)
	harness = ServerHarness.new(2)
	store = SqliteStore.new()
	store.open(DB_PATH)
	harness.world.store = store
	login = LoginServer.new(harness.world)


func after_each() -> void:
	store.close()
	DirAccess.remove_absolute(DB_PATH)


func after_all() -> void:
	DirAccess.remove_absolute(TMP_DIR)


## Sends [param message] from [param session] and returns the replies.
func exchange(session: ClientSession, message: Dictionary) -> Array[Dictionary]:
	session.send_to_server(message)
	login.tick()
	return session.take_from_server()


func connect_logged_in(account_name: String = "Alice", password: String = "pw") -> ClientSession:
	login.auto_register = true
	var session: ClientSession = login.connect_client()
	exchange(session, LoginPackets.login(account_name, password))
	return session


## A creation choice the CW rules allow (the first of every list).
func make_choice(character_name: String) -> Dictionary:
	var rules: CreationRules = Assets.creation_rules()
	var gender: int = 0 if rules.is_gender_allowed(0) else 1
	var parts: Dictionary = rules.looks[gender]
	var hair_colors: Array = (parts["hair_colors"] as Dictionary).values()
	return {
		"name": character_name,
		"gender": gender,
		"skin": int(rules.skins[0]),
		"face": int(parts["face"][0]),
		"hair": int(hair_colors[0][0]),
		"top": int(parts["top"][0]),
		"bottom": int(parts["bottom"][0]),
		"shoes": int(parts["shoes"][0]),
		"weapon": int(parts["weapon"][0]),
		"strength": 12,
		"dexterity": 5,
		"intelligence": 4,
		"luck": 4,
	}


func test_password_hash_is_salted_sha256() -> void:
	assert_eq(
		LoginServer.hash_password("hunter2", "NaCl"),
		"5cca3fffb01b0faeb9f287e0ac91027494c458e565c5716df9923aea47947189",
	)
	var account: Dictionary = {
		"salt": "NaCl",
		"password_hash": LoginServer.hash_password("hunter2", "NaCl"),
	}
	assert_true(LoginServer.check_password(account, "hunter2"))
	assert_false(LoginServer.check_password(account, "Hunter2"))


func test_unknown_account_is_not_registered() -> void:
	var session: ClientSession = login.connect_client()
	var replies: Array[Dictionary] = exchange(session, LoginPackets.login("Ghost", "pw"))
	assert_eq(replies, [LoginPackets.login_result(LoginCodes.LoginResult.NOT_REGISTERED)])
	assert_eq(session.account_id, 0)


func test_auto_register_makes_the_account() -> void:
	login.auto_register = true
	var session: ClientSession = login.connect_client()
	var replies: Array[Dictionary] = exchange(session, LoginPackets.login("Alice", "pw"))
	assert_eq(replies, [LoginPackets.login_result(LoginCodes.LoginResult.OK, 1, "Alice", false)])
	assert_eq(session.account_id, 1)
	var account: Dictionary = store.find_account("Alice")
	assert_eq(str(account["salt"]).length(), LoginServer.SALT_BYTES * 2, "hex salt")
	assert_true(LoginServer.check_password(account, "pw"))


func test_wrong_password_and_one_login_per_account() -> void:
	var first: ClientSession = connect_logged_in()
	var second: ClientSession = login.connect_client()
	assert_eq(
		exchange(second, LoginPackets.login("alice", "nope")),
		[LoginPackets.login_result(LoginCodes.LoginResult.WRONG_PASSWORD)],
	)
	assert_eq(
		exchange(second, LoginPackets.login("alice", "pw")),
		[LoginPackets.login_result(LoginCodes.LoginResult.ALREADY_LOGGED_IN)],
	)
	login.disconnect_client(first)
	assert_eq(
		exchange(second, LoginPackets.login("alice", "pw")),
		[LoginPackets.login_result(LoginCodes.LoginResult.OK, 1, "Alice", false)],
		"free again after a disconnect",
	)


func test_gm_accounts_log_in_as_gm() -> void:
	store.set_account_gm(
		store.create_account("Admin", LoginServer.hash_password("pw", "s"), "s"),
		true,
	)
	var session: ClientSession = login.connect_client()
	assert_eq(
		exchange(session, LoginPackets.login("Admin", "pw")),
		[LoginPackets.login_result(0, 1, "Admin", true)],
	)


func test_login_trouble_without_name_or_store() -> void:
	var session: ClientSession = login.connect_client()
	assert_eq(
		exchange(session, LoginPackets.login("", "pw")),
		[LoginPackets.login_result(LoginCodes.LoginResult.TROUBLE)],
	)
	harness.world.store = null
	assert_eq(
		exchange(session, LoginPackets.login("Alice", "pw")),
		[LoginPackets.login_result(LoginCodes.LoginResult.TROUBLE)],
	)
	harness.world.store = store


func test_requests_before_login_are_ignored() -> void:
	var session: ClientSession = login.connect_client()
	assert_eq(exchange(session, LoginPackets.world_list_request()), [])
	assert_eq(exchange(session, LoginPackets.name_check("Hero")), [])


func test_world_select_lists_the_channels() -> void:
	var session: ClientSession = connect_logged_in()
	var replies: Array[Dictionary] = exchange(session, LoginPackets.world_select(harness.world.id))
	assert_eq(replies.size(), 1)
	var channels: Array = replies[0]["channels"]
	assert_eq(channels.size(), 2)
	assert_eq(channels[1]["id"], 1)
	assert_eq(channels[0]["status"], LoginCodes.ChannelStatus.NORMAL)
	assert_eq(
		exchange(session, LoginPackets.world_select(3)),
		[LoginPackets.channel_status(3, [])],
		"unknown world",
	)
	var listed: Array[Dictionary] = exchange(session, LoginPackets.world_list_request())
	assert_eq(listed[0]["op"], Packet.WORLD_LIST)
	assert_eq(listed[0]["last_world"], harness.world.id)


func test_channel_select_sends_the_character_list() -> void:
	var session: ClientSession = connect_logged_in()
	var bad: Array[Dictionary] = exchange(session, LoginPackets.channel_select(harness.world.id, 5))
	assert_eq(bad[0]["result"], LoginCodes.SelectResult.FAILED)
	var good: Array[Dictionary] = exchange(session, LoginPackets.channel_select(harness.world.id, 1))
	assert_eq(good[0]["op"], Packet.CHARACTER_LIST)
	assert_eq(good[0]["result"], LoginCodes.SelectResult.OK)
	assert_eq(good[0]["characters"], [])
	assert_eq(good[0]["slots"], LoginServer.SLOTS)
	assert_eq([session.world, session.channel], [harness.world.id, 1])
	assert_eq(store.find_account("Alice")["data"]["last_world"], harness.world.id, "remembered")


func test_name_checks() -> void:
	var session: ClientSession = connect_logged_in()
	var checks: Dictionary = { }
	for character_name: String in ["Hero", "abc", "ThirteenChars", "Bad Name", "IlIlI"]:
		checks[character_name] = exchange(session, LoginPackets.name_check(character_name))[0]["result"]
	assert_eq(checks["Hero"], LoginCodes.NameResult.AVAILABLE)
	assert_eq(checks["abc"], LoginCodes.NameResult.CANNOT_USE, "under 4 letters")
	assert_eq(checks["ThirteenChars"], LoginCodes.NameResult.CANNOT_USE, "over 12")
	assert_eq(checks["Bad Name"], LoginCodes.NameResult.CANNOT_USE, "letters and digits only")
	store.create_character(9, 0, "Taken", { })
	assert_eq(
		exchange(session, LoginPackets.name_check("taken"))[0]["result"],
		LoginCodes.NameResult.IN_USE,
	)
	assert_snapshot("server/login_name_checks", checks)


func test_create_character_from_the_rules() -> void:
	var session: ClientSession = connect_logged_in()
	assert_eq(
		exchange(session, LoginPackets.create_character(make_choice("Hero"))),
		[LoginPackets.create_result(LoginCodes.CreateResult.RESTRICTED)],
		"no world picked yet",
	)
	exchange(session, LoginPackets.channel_select(harness.world.id, 0))
	var replies: Array[Dictionary] = exchange(session, LoginPackets.create_character(make_choice("Hero")))
	assert_eq(replies[0]["result"], LoginCodes.CreateResult.OK)
	var entry: Dictionary = replies[0]["character"]
	assert_eq(entry["name"], "Hero")
	assert_eq(entry["level"], 1)
	assert_eq(entry["job"], 0)
	assert_eq(entry["map_id"], LoginServer.START_MAP)
	assert_eq(entry["stats"]["strength"], 12)
	assert_eq((entry["look"] as Array).size(), 8, "body, head, face, hair and the four worn items")
	var record: Dictionary = store.find_character("Hero")
	assert_eq(record["account_id"], session.account_id)
	assert_eq(record["world"], harness.world.id)


func test_create_refusals() -> void:
	var session: ClientSession = connect_logged_in()
	exchange(session, LoginPackets.channel_select(harness.world.id, 0))
	var bad_stats: Dictionary = make_choice("Hero")
	bad_stats["luck"] = 5
	assert_eq(
		exchange(session, LoginPackets.create_character(bad_stats))[0]["result"],
		LoginCodes.CreateResult.UNAVAILABLE_CLASS,
	)
	var bad_look: Dictionary = make_choice("Hero")
	bad_look["weapon"] = 1302999
	assert_eq(
		exchange(session, LoginPackets.create_character(bad_look))[0]["result"],
		LoginCodes.CreateResult.UNAVAILABLE_CLASS,
	)
	assert_eq(
		exchange(session, LoginPackets.create_character(make_choice("ab")))[0]["result"],
		LoginCodes.CreateResult.CANNOT_USE_NAME,
	)
	for character_name: String in ["Hero", "Hera", "Herb"]:
		exchange(session, LoginPackets.create_character(make_choice(character_name)))
	assert_eq(
		exchange(session, LoginPackets.create_character(make_choice("Hers")))[0]["result"],
		LoginCodes.CreateResult.NO_SLOTS,
		"3 per world",
	)
	store.set_account_gm(session.account_id, true)
	session.account_data["gm"] = true
	assert_eq(
		exchange(session, LoginPackets.create_character(make_choice("Hers")))[0]["result"],
		LoginCodes.CreateResult.OK,
		"a GM account has more slots",
	)
	assert_eq(exchange(session, LoginPackets.channel_select(harness.world.id, 0))[0]["slots"], LoginServer.GM_SLOTS)


## characters.md "Deletion": reserve, cancel, and delete only after the wait (5 min to level 10).
func test_deletion_steps() -> void:
	var session: ClientSession = connect_logged_in()
	exchange(session, LoginPackets.channel_select(harness.world.id, 0))
	exchange(session, LoginPackets.create_character(make_choice("Hero")))
	var character_id: int = int(store.find_character("Hero")["id"])
	var too_soon: Array[Dictionary] = exchange(
		session,
		LoginPackets.delete_request(Packet.DELETE_CHARACTER, character_id),
	)
	assert_eq(too_soon[0]["result"], LoginCodes.DeleteResult.TOO_SOON, "not reserved")
	var reserved: Array[Dictionary] = exchange(
		session,
		LoginPackets.delete_request(Packet.DELETE_RESERVE, character_id),
	)
	assert_eq(reserved[0]["result"], LoginCodes.DeleteResult.RESERVED)
	assert_gt(int(reserved[0]["reserved_at"]), 0)
	var still_soon: Array[Dictionary] = exchange(
		session,
		LoginPackets.delete_request(Packet.DELETE_CHARACTER, character_id),
	)
	assert_eq(still_soon[0]["result"], LoginCodes.DeleteResult.TOO_SOON)
	var selected: Array[Dictionary] = exchange(session, LoginPackets.select_character(character_id))
	assert_eq(selected, [LoginPackets.select_result(LoginCodes.SelectResult.DELETION_PENDING)])
	var cancelled: Array[Dictionary] = exchange(
		session,
		LoginPackets.delete_request(Packet.DELETE_CANCEL, character_id),
	)
	assert_eq(cancelled, [LoginPackets.delete_result(character_id, LoginCodes.DeleteResult.CANCELED)])
	assert_false(
		(store.get_character(character_id)["data"] as Dictionary).has("delete_reserved_at")
	)
	# Reserved six minutes ago: past the low-level wait.
	var data: Dictionary = store.get_character(character_id)["data"]
	data["delete_reserved_at"] = int(Time.get_unix_time_from_system()) - 6 * 60
	store.save_character(character_id, data)
	var deleted: Array[Dictionary] = exchange(
		session,
		LoginPackets.delete_request(Packet.DELETE_CHARACTER, character_id),
	)
	assert_eq(deleted, [LoginPackets.delete_result(character_id, LoginCodes.DeleteResult.DELETED)])
	assert_eq(store.get_character(character_id), { })


func test_other_accounts_characters_are_refused() -> void:
	var session: ClientSession = connect_logged_in()
	exchange(session, LoginPackets.channel_select(harness.world.id, 0))
	var foreign: int = store.create_character(99, harness.world.id, "Foreign", { })
	assert_eq(
		exchange(session, LoginPackets.delete_request(Packet.DELETE_RESERVE, foreign)),
		[LoginPackets.delete_result(foreign, LoginCodes.DeleteResult.FAILED)],
	)
	assert_eq(
		exchange(session, LoginPackets.select_character(foreign)),
		[LoginPackets.select_result(LoginCodes.SelectResult.FAILED)],
	)


func test_make_entry_builds_the_look() -> void:
	var record: Dictionary = {
		"id": 4,
		"name": "Hero",
		"map_id": 10001000,
		"data": {
			"stats": { "level": 15, "job": 100, "gender": 1 },
			"appearance": { "skin": 2, "face": 21000, "hair": 31000 },
			"inventory": { ItemData.Tab.EQUIP: { -11: [1302000, 1, { }], 3: [1040002, 1, { }] } },
			"delete_reserved_at": 1700000000,
		},
	}
	var entry: Dictionary = login.make_entry(record)
	assert_eq(entry["level"], 15)
	assert_eq(entry["gender"], 1)
	assert_eq(entry["reserved_at"], 1700000000)
	assert_eq(entry["look"][0], ["", Player.BODY_ID + 2])
	assert_eq(entry["look"][1], ["", Player.HEAD_ID + 2])
	assert_eq((entry["look"] as Array).size(), 5, "only worn items join the look")
	assert_snapshot("server/login_make_entry", entry)


func test_constants() -> void:
	assert_eq(LoginServer.SLOTS, 3)
	assert_eq(LoginServer.DELETE_WAIT_HIGH_S, 86400)
	assert_eq(LoginServer.DELETE_WAIT_LOW_S, 300)
	assert_eq(LoginServer.DELETE_WAIT_LEVEL, 10)
	assert_eq(LoginServer.LOAD_GAUGE_PX, 58)
