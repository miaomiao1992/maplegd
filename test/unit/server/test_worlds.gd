## A server with two worlds side by side ([method WorldServer.make_worlds]; server_rules.cfg [worlds]): the world
## list, each world's own channels and characters, a name taken in every world, entering the picked world, and the
## buddy list and the Cash Shop's world records staying inside a world.
extends "res://test/fixtures/cw_test.gd"

const TMP_DIR: String = "user://gut_tmp/server"
const DB_PATH: String = "user://gut_tmp/server/worlds.db"
const RULES_PATH: String = "user://gut_tmp/server/worlds_rules.cfg"

var store: SqliteStore
var worlds: Array[WorldServer]
var login: LoginServer


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	DirAccess.remove_absolute(DB_PATH)
	store = SqliteStore.new()
	store.open(DB_PATH)
	var ids: Array[int] = [WorldServer.DEFAULT_ID, WorldServer.ZENITH_ID]
	worlds = WorldServer.make_worlds(ids, { WorldServer.DEFAULT_ID: 3 }, store)
	login = LoginServer.new(worlds[0])
	login.auto_register = true


func after_each() -> void:
	store.close()
	DirAccess.remove_absolute(DB_PATH)
	DirAccess.remove_absolute(RULES_PATH)


func after_all() -> void:
	DirAccess.remove_absolute(TMP_DIR)


func exchange(session: ClientSession, message: Dictionary) -> Array[Dictionary]:
	session.send_to_server(message)
	login.tick()
	return session.take_from_server()


func log_in(account_name: String) -> ClientSession:
	var session: ClientSession = login.connect_client()
	exchange(session, LoginPackets.login(account_name, "pw"))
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


## Makes [param character_name] in [param world] for [param session] and returns its id.
func create_in(session: ClientSession, world: int, character_name: String) -> int:
	exchange(session, LoginPackets.channel_select(world, 0))
	var replies: Array[Dictionary] = exchange(session, LoginPackets.create_character(make_choice(character_name)))
	assert_eq(replies[0]["result"], LoginCodes.CreateResult.OK, character_name)
	return int((replies[0]["character"] as Dictionary)["id"])


func test_make_worlds_names_and_channels() -> void:
	assert_eq(
		worlds.map(
			func(world: WorldServer) -> String:
				return world.world_name,
		),
		["Windia", "Zenith"],
	)
	assert_eq(worlds[0].channels.size(), 3, "the given count")
	assert_eq(worlds[1].channels.size(), 10, "Zenith's own default")
	assert_eq(worlds[1].get_channel_name(2), "Zenith-3")
	assert_eq(worlds[0].peers, worlds)
	assert_eq(worlds[1].store, store)
	var alone: Array[WorldServer] = WorldServer.make_worlds([])
	assert_eq([alone.size(), alone[0].id, alone[0].channels.size()], [1, WorldServer.DEFAULT_ID, 40])
	var unknown: Array[WorldServer] = WorldServer.make_worlds([82, 82], { 82: 1 })
	assert_eq([unknown.size(), unknown[0].world_name], [1, "World 82"], "a repeated id is one world")


func test_world_list_has_every_world() -> void:
	var session: ClientSession = log_in("Alice")
	var listed: Dictionary = exchange(session, LoginPackets.world_list_request())[0]
	var ids: Array = (listed["worlds"] as Array).map(
		func(world: Dictionary) -> int:
			return int(world["id"]),
	)
	assert_eq(ids, [WorldServer.DEFAULT_ID, WorldServer.ZENITH_ID])
	assert_eq(((listed["worlds"] as Array)[1]["channels"] as Array).size(), 10)
	assert_eq(listed["last_world"], WorldServer.DEFAULT_ID)
	var status: Dictionary = exchange(session, LoginPackets.world_select(WorldServer.ZENITH_ID))[0]
	assert_eq((status["channels"] as Array).size(), 10)
	assert_eq(
		exchange(session, LoginPackets.channel_select(WorldServer.ZENITH_ID, 10))[0]["result"],
		LoginCodes.SelectResult.FAILED,
		"Zenith has no 11th channel",
	)
	exchange(session, LoginPackets.channel_select(WorldServer.ZENITH_ID, 9))
	assert_eq(exchange(session, LoginPackets.world_list_request())[0]["last_world"], WorldServer.ZENITH_ID)


func test_each_world_keeps_its_own_characters() -> void:
	var session: ClientSession = log_in("Alice")
	var windian: int = create_in(session, WorldServer.DEFAULT_ID, "Windian")
	var zenithian: int = create_in(session, WorldServer.ZENITH_ID, "Zenithian")
	assert_eq(store.find_character("Zenithian")["world"], WorldServer.ZENITH_ID)
	var in_zenith: Array = exchange(session, LoginPackets.channel_select(WorldServer.ZENITH_ID, 0))[0]["characters"]
	assert_eq(
		in_zenith.map(
			func(entry: Dictionary) -> int:
				return int(entry["id"]),
		),
		[zenithian],
	)
	assert_eq(
		exchange(session, LoginPackets.select_character(windian))[0]["result"],
		LoginCodes.SelectResult.FAILED,
		"a character of another world",
	)
	var in_windia: Array = exchange(session, LoginPackets.channel_select(WorldServer.DEFAULT_ID, 0))[0]["characters"]
	assert_eq(
		in_windia.map(
			func(entry: Dictionary) -> int:
				return int(entry["id"]),
		),
		[windian],
	)
	# The slots are per world: three more fit in Zenith after Windia's.
	for index: int in LoginServer.SLOTS - 1:
		create_in(session, WorldServer.ZENITH_ID, "Zen%d" % index)
	assert_eq(
		exchange(session, LoginPackets.create_character(make_choice("ZenFour")))[0]["result"],
		LoginCodes.CreateResult.NO_SLOTS,
	)


func test_a_name_is_taken_in_every_world() -> void:
	var session: ClientSession = log_in("Alice")
	create_in(session, WorldServer.DEFAULT_ID, "Unique")
	exchange(session, LoginPackets.channel_select(WorldServer.ZENITH_ID, 0))
	assert_eq(exchange(session, LoginPackets.name_check("unique"))[0]["result"], LoginCodes.NameResult.IN_USE)


func test_selecting_enters_the_picked_world() -> void:
	var alice: ClientSession = log_in("Alice")
	var bob: ClientSession = log_in("Bob")
	var windian: int = create_in(alice, WorldServer.DEFAULT_ID, "Windian")
	var zenithian: int = create_in(bob, WorldServer.ZENITH_ID, "Zenithian")
	exchange(alice, LoginPackets.channel_select(WorldServer.DEFAULT_ID, 2))
	exchange(alice, LoginPackets.select_character(windian))
	exchange(bob, LoginPackets.channel_select(WorldServer.ZENITH_ID, 4))
	var entered: Array[Dictionary] = exchange(bob, LoginPackets.select_character(zenithian))
	assert_eq(entered[0]["result"], LoginCodes.SelectResult.OK)
	assert_true(alice in worlds[0].channels[2].sessions)
	assert_true(bob in worlds[1].channels[4].sessions)
	assert_eq(worlds[0].find_session_by_name("Zenithian"), null, "not reachable from Windia")
	assert_eq(worlds[1].find_session_by_name("Zenithian"), bob)
	assert_eq(worlds[0].get_server_sessions().size(), 2)
	assert_eq([login.get_user_count(WorldServer.DEFAULT_ID, 2), login.get_user_count(WorldServer.ZENITH_ID, 4)], [1, 1])
	assert_eq(worlds[0].save_all_worlds(), 2)
	login.disconnect_client(bob)
	assert_eq(worlds[1].channels[4].sessions, [] as Array[ClientSession])


func test_buddies_stay_inside_a_world() -> void:
	var alice: ClientSession = log_in("Alice")
	var bob: ClientSession = log_in("Bob")
	var windian: int = create_in(alice, WorldServer.DEFAULT_ID, "Windian")
	create_in(bob, WorldServer.ZENITH_ID, "Zenithian")
	create_in(bob, WorldServer.DEFAULT_ID, "Neighbor")
	exchange(alice, LoginPackets.channel_select(WorldServer.DEFAULT_ID, 0))
	exchange(alice, LoginPackets.select_character(windian))
	alice.take_from_server()
	worlds[0].buddies.handle(alice, BuddyPackets.buddy_request(BuddyPackets.ADD, { "name": "Zenithian" }))
	var refused: Array[Dictionary] = alice.take_from_server().filter(
		func(message: Dictionary) -> bool:
			return message["op"] == Packet.BUDDY_RESULT,
	)
	assert_eq(refused[0]["result"], BuddyPackets.RESULT_NOT_REGISTERED, "another world's character")
	worlds[0].buddies.handle(alice, BuddyPackets.buddy_request(BuddyPackets.ADD, { "name": "Neighbor" }))
	var results: Array[Dictionary] = alice.take_from_server().filter(
		func(message: Dictionary) -> bool:
			return message["op"] == Packet.BUDDY_RESULT and message["result"] == BuddyPackets.RESULT_NOT_REGISTERED,
	)
	assert_eq(results, [] as Array[Dictionary], "its own world's offline character")


func test_rules_file_lists_the_worlds() -> void:
	var file := FileAccess.open(RULES_PATH, FileAccess.WRITE)
	file.store_string("[worlds]\nenabled=[80, 81, 81]\nchannels={81: 4}\n")
	file.close()
	var kept_worlds: Array[int] = ServerRules.worlds
	var kept_channels: Dictionary[int, int] = ServerRules.world_channels.duplicate()
	var kept_randomize: bool = ServerRules.randomize_hp_mp
	ServerRules._loaded = false
	ServerRules.load_file(RULES_PATH)
	assert_eq(ServerRules.worlds, [80, 81] as Array[int])
	assert_eq(ServerRules.world_channels, { 81: 4 } as Dictionary[int, int])
	ServerRules.worlds = kept_worlds
	ServerRules.world_channels = kept_channels
	ServerRules.randomize_hp_mp = kept_randomize
