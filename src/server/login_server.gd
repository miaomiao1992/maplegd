## The login side of the server (Phase 5 step 4; login-and-channels.md, characters.md): it owns every connection
## until a character is selected, then hands it to the [GameServer]; a logout hands it back. It logs accounts in
## (one login per account, whatever the world), lists the worlds, a channel's characters (3 per world, more for a
## GM), checks names, makes characters from the creation rules, runs the two-step deletion and enters the selected
## character in the game. A character name is taken in every world at once (assumed; one name table).
class_name LoginServer
extends RefCounted

## At most this many characters per account and world (characters.md "Character list" 1).
const SLOTS: int = 3
## A GM account's slots per world (a clone addition; the character select pages through them 3 at a time).
const GM_SLOTS: int = 15
## The deletion wait: 24 hours above level 10, else 5 minutes (characters.md "Deletion" 2).
const DELETE_WAIT_HIGH_S: int = 24 * 60 * 60
const DELETE_WAIT_LOW_S: int = 5 * 60
const DELETE_WAIT_LEVEL: int = 10
## Where a new character starts.
const START_MAP: int = 1
## A channel's load is drawn as a gauge fill of up to this many pixels (login-screens.md "Server select" 8).
const LOAD_GAUGE_PX: int = 58
## The players a channel holds at a full gauge (assumed; the load scale is the server's).
const CHANNEL_CAPACITY: int = 100
## Salt length (bytes) for password hashes.
const SALT_BYTES: int = 16

## Unknown account names make a new account with the given password (a server setting: on while developing).
var auto_register: bool = false
## Every connected session (in game or not).
var sessions: Array[ClientSession] = []

## The worlds this server logs into, in the world list's order ([member WorldServer.peers]); they share one store.
var _worlds: Array[WorldServer] = []
var _store: CharacterStore:
	get:
		return _worlds[0].store if not _worlds.is_empty() else null
var _rules: CreationRules
## The logged-in accounts: account id → its session.
var _logged_in: Dictionary[int, ClientSession] = { }


## [param world]'s server: it logs into every world [param world] knows ([member WorldServer.peers]).
func _init(world: WorldServer) -> void:
	if world != null:
		_worlds = world.peers
	_rules = Assets.creation_rules()


## A new connection, not logged in yet.
func connect_client() -> ClientSession:
	var session := ClientSession.new()
	sessions.append(session)
	return session


## A connection that closed: its character leaves the game (saved) and its account is free again.
func disconnect_client(session: ClientSession) -> void:
	var channel: GameServer = _get_channel(session.world, session.channel)
	if channel != null:
		channel.disconnect_client(session)
	if _logged_in.get(session.account_id) == session:
		_logged_in.erase(session.account_id)
	sessions.erase(session)


## Handles what the sessions out of the game sent. A message that puts its session in the game leaves the rest of
## the batch for the game server.
func tick() -> void:
	for session: ClientSession in sessions:
		if session.character != null:
			continue
		var messages: Array[Dictionary] = session.take_from_client()
		while not messages.is_empty() and session.character == null:
			_handle(session, messages.pop_front())
		for message: Dictionary in messages:
			session.send_to_server(message)


## A character's list entry: its id, name, stats, look (the in-game one, [method AvatarLook.build]) and the time
## its deletion was reserved (0 for none).
func make_entry(record: Dictionary) -> Dictionary:
	var data: Dictionary = record["data"]
	var stats: Dictionary = data.get("stats", { })
	var look: Array = AvatarLook.build(data.get("appearance", { }), data.get("inventory", { }))
	return {
		"id": record["id"],
		"name": record["name"],
		"level": int(stats.get("level", 1)),
		"job": int(stats.get("job", 0)),
		"gender": int(stats.get("gender", 0)),
		"stats": stats,
		"look": look,
		"map_id": record["map_id"],
		"reserved_at": int(data.get("delete_reserved_at", 0)),
	}


## Whether [param password] matches [param account]'s stored hash.
static func check_password(account: Dictionary, password: String) -> bool:
	return hash_password(password, str(account["salt"])) == str(account["password_hash"])


static func hash_password(password: String, salt: String) -> String:
	return (salt + password).sha256_text()


func _handle(session: ClientSession, message: Dictionary) -> void:
	var op: int = int(message.get("op", -1))
	if session.account_id == 0:
		match op:
			Packet.LOGIN:
				_login(session, str(message.get("account", "")), str(message.get("password", "")))
			Packet.JOIN:
				# The development stand-in for logging in: the client's own starting character.
				var equipment: Array[int] = []
				equipment.assign(message.get("equipment", []))
				var items: Dictionary[int, int] = { }
				items.assign(message.get("items", { }))
				_worlds[0].channels[0].join(
					session,
					CharacterStats.from_data(message.get("stats", { })),
					equipment,
					items,
				)
				session.send_to_client(LoginPackets.joined(session.character.id))
		return
	match op:
		Packet.WORLD_LIST_REQUEST:
			var last_world: int = int(session.account_data.get("last_world", _worlds[0].id))
			if _get_world(last_world) == null:
				last_world = _worlds[0].id
			session.send_to_client(LoginPackets.world_list(get_world_list(), last_world))
		Packet.WORLD_SELECT:
			_send_channel_status(session, int(message.get("world", -1)))
		Packet.CHANNEL_SELECT:
			_select_channel(session, int(message.get("world", -1)), int(message.get("channel", -1)))
		Packet.NAME_CHECK:
			var character_name: String = str(message.get("name", ""))
			session.send_to_client(LoginPackets.name_check_result(character_name, _check_name(character_name)))
		Packet.CREATE_CHARACTER:
			_create(session, message)
		Packet.DELETE_RESERVE, Packet.DELETE_CANCEL, Packet.DELETE_CHARACTER:
			_delete(session, op, int(message.get("character_id", 0)))
		Packet.SELECT_CHARACTER:
			_select(session, int(message.get("character_id", 0)))


## Logs [param account_name] in: an unknown name is refused, or registered when [member auto_register] is on.
func _login(session: ClientSession, account_name: String, password: String) -> void:
	var store: CharacterStore = _store
	if store == null or account_name.is_empty():
		session.send_to_client(LoginPackets.login_result(LoginCodes.LoginResult.TROUBLE))
		return
	var account: Dictionary = store.find_account(account_name)
	if account.is_empty():
		if not auto_register:
			session.send_to_client(LoginPackets.login_result(LoginCodes.LoginResult.NOT_REGISTERED))
			return
		var salt: String = Crypto.new().generate_random_bytes(SALT_BYTES).hex_encode()
		if store.create_account(account_name, hash_password(password, salt), salt) == 0:
			session.send_to_client(LoginPackets.login_result(LoginCodes.LoginResult.TROUBLE))
			return
		account = store.find_account(account_name)
	elif not check_password(account, password):
		session.send_to_client(LoginPackets.login_result(LoginCodes.LoginResult.WRONG_PASSWORD))
		return
	var account_id: int = int(account["id"])
	if _logged_in.has(account_id):
		session.send_to_client(LoginPackets.login_result(LoginCodes.LoginResult.ALREADY_LOGGED_IN))
		return
	_logged_in[account_id] = session
	session.account_id = account_id
	session.account_name = str(account["name"])
	session.account_data = account.get("data", { })
	session.send_to_client(
		LoginPackets.login_result(
			LoginCodes.LoginResult.OK,
			account_id,
			str(account["name"]),
			bool(session.account_data.get("gm", false)),
		)
	)


## Picks a world and channel and sends its character list.
func _select_channel(session: ClientSession, world: int, channel: int) -> void:
	if not _has_channel(world, channel):
		session.send_to_client(LoginPackets.character_list(LoginCodes.SelectResult.FAILED, [], 0, get_slots(session)))
		return
	session.world = world
	session.channel = channel
	session.account_data["last_world"] = world
	_store.save_account(session.account_id, session.account_data)
	_send_character_list(session)


## The picked world's channels with their load and status (an empty list for an unknown world).
func _send_channel_status(session: ClientSession, world: int) -> void:
	var channels: Array = []
	var picked: WorldServer = _get_world(world)
	if picked != null:
		for channel: GameServer in picked.channels:
			channels.append(
				{
					"id": channel.channel_id,
					"load": get_load(world, channel.channel_id),
					"status": LoginCodes.ChannelStatus.NORMAL,
				}
			)
	session.send_to_client(LoginPackets.channel_status(world, channels))


## The world list: the server's worlds with their channels and their loads (the flag and event message are never
## shown in CW).
func get_world_list() -> Array:
	return _worlds[0].get_world_list() if not _worlds.is_empty() else []


## [param world]'s [param channel]'s load gauge fill (0..[constant LOAD_GAUGE_PX] px).
func get_load(world: int, channel: int) -> int:
	var picked: WorldServer = _get_world(world)
	return picked.get_load(channel) if picked != null else 0


## How many characters are in the game on [param world]'s [param channel].
func get_user_count(world: int, channel: int) -> int:
	var picked: WorldServer = _get_world(world)
	return picked.get_user_count(channel) if picked != null else 0


## How many characters [param session]'s account may have per world: [constant GM_SLOTS] for a GM account.
static func get_slots(session: ClientSession) -> int:
	return GM_SLOTS if bool(session.account_data.get("gm", false)) else SLOTS


func _send_character_list(session: ClientSession) -> void:
	var entries: Array = []
	for record: Dictionary in _store.list_characters(session.account_id, session.world):
		entries.append(make_entry(record))
	var last_selected: Dictionary = session.account_data.get("last_selected", { })
	session.send_to_client(
		LoginPackets.character_list(
			LoginCodes.SelectResult.OK,
			entries,
			int(last_selected.get(session.world, 0)),
			get_slots(session),
		)
	)


func _check_name(character_name: String) -> LoginCodes.NameResult:
	if _rules == null:
		return LoginCodes.NameResult.CANNOT_PROCESS
	if not CreationRules.is_name_well_formed(character_name) or _rules.is_name_forbidden(character_name):
		return LoginCodes.NameResult.CANNOT_USE
	if not _store.find_character(character_name).is_empty():
		return LoginCodes.NameResult.IN_USE
	return LoginCodes.NameResult.AVAILABLE


## Makes a beginner from [param choice] (the name, gender, look and the four stats) after checking every rule.
func _create(session: ClientSession, choice: Dictionary) -> void:
	if _get_world(session.world) == null:
		session.send_to_client(LoginPackets.create_result(LoginCodes.CreateResult.RESTRICTED))
		return
	if _store.list_characters(session.account_id, session.world).size() >= get_slots(session):
		session.send_to_client(LoginPackets.create_result(LoginCodes.CreateResult.NO_SLOTS))
		return
	var character_name: String = str(choice.get("name", ""))
	if _check_name(character_name) != LoginCodes.NameResult.AVAILABLE:
		session.send_to_client(LoginPackets.create_result(LoginCodes.CreateResult.CANNOT_USE_NAME))
		return
	if not _rules.is_choice_allowed(choice):
		session.send_to_client(LoginPackets.create_result(LoginCodes.CreateResult.UNAVAILABLE_CLASS))
		return
	var stats := CharacterStats.new()
	stats.character_name = character_name
	stats.gender = int(choice["gender"])
	stats.strength = int(choice["strength"])
	stats.dexterity = int(choice["dexterity"])
	stats.intelligence = int(choice["intelligence"])
	stats.luck = int(choice["luck"])
	var character := ServerCharacter.new(0, stats)
	character.appearance = { "skin": int(choice["skin"]), "face": int(choice["face"]), "hair": int(choice["hair"]) }
	var outfit: Array[int] = [int(choice["top"]), int(choice["bottom"]), int(choice["shoes"]), int(choice["weapon"])]
	ServerEquipment.wear_new(character, outfit)
	character.refresh_stats()
	var character_id: int = _store.create_character(
		session.account_id,
		session.world,
		character_name,
		character.to_data(START_MAP),
	)
	if character_id == 0:
		session.send_to_client(LoginPackets.create_result(LoginCodes.CreateResult.CANNOT_USE_NAME))
		return
	session.send_to_client(
		LoginPackets.create_result(LoginCodes.CreateResult.OK, make_entry(_store.get_character(character_id)))
	)


## The deletion steps: reserve (records the time), cancel, and delete once the wait has passed.
func _delete(session: ClientSession, op: int, character_id: int) -> void:
	var record: Dictionary = _own_character(session, character_id)
	if record.is_empty():
		session.send_to_client(LoginPackets.delete_result(character_id, LoginCodes.DeleteResult.FAILED))
		return
	var data: Dictionary = record["data"]
	var reserved_at: int = int(data.get("delete_reserved_at", 0))
	var now: int = int(Time.get_unix_time_from_system())
	if op != Packet.DELETE_CANCEL and _is_last_of_house_owner(session):
		session.send_to_client(LoginPackets.delete_result(character_id, LoginCodes.DeleteResult.HOUSE_OWNER))
		return
	match op:
		Packet.DELETE_RESERVE:
			if reserved_at == 0:
				reserved_at = now
				data["delete_reserved_at"] = reserved_at
				_store.save_character(character_id, data)
			session.send_to_client(
				LoginPackets.delete_result(character_id, LoginCodes.DeleteResult.RESERVED, reserved_at)
			)
		Packet.DELETE_CANCEL:
			data.erase("delete_reserved_at")
			_store.save_character(character_id, data)
			session.send_to_client(LoginPackets.delete_result(character_id, LoginCodes.DeleteResult.CANCELED))
		Packet.DELETE_CHARACTER:
			var wait: int = DELETE_WAIT_HIGH_S if int(record["level"]) > DELETE_WAIT_LEVEL else DELETE_WAIT_LOW_S
			if reserved_at == 0 or now < reserved_at + wait:
				session.send_to_client(
					LoginPackets.delete_result(character_id, LoginCodes.DeleteResult.TOO_SOON, reserved_at)
				)
				return
			var result: LoginCodes.DeleteResult = (
				LoginCodes.DeleteResult.DELETED
				if _store.delete_character(character_id)
				else LoginCodes.DeleteResult.FAILED
			)
			# A deleted journal character frees The Marks We Leave Behind for another of the account's characters.
			if (
				result == LoginCodes.DeleteResult.DELETED
				and int(session.account_data.get(ServerQuests.JOURNAL_CHARACTER_KEY, 0)) == character_id
			):
				session.account_data.erase(ServerQuests.JOURNAL_CHARACTER_KEY)
				_store.save_account(session.account_id, session.account_data)
			session.send_to_client(LoginPackets.delete_result(character_id, result))


## Whether [param session]'s account owns a house in its world and has one character left there (that one can't be
## deleted or reserved for deletion; housing.md 2).
func _is_last_of_house_owner(session: ClientSession) -> bool:
	var world: WorldServer = _get_world(session.world)
	return (
		world != null and not world.housing.get_house(session.account_id).is_empty()
		and _store.list_characters(session.account_id, session.world).size() <= 1
	)


## Enters [param character_id] in the game: it must be the account's, in the chosen world, and not being deleted.
func _select(session: ClientSession, character_id: int) -> void:
	var record: Dictionary = _own_character(session, character_id)
	if record.is_empty():
		session.send_to_client(LoginPackets.select_result(LoginCodes.SelectResult.FAILED))
		return
	if int((record["data"] as Dictionary).get("delete_reserved_at", 0)) != 0:
		session.send_to_client(LoginPackets.select_result(LoginCodes.SelectResult.DELETION_PENDING))
		return
	var last_selected: Dictionary = session.account_data.get("last_selected", { })
	last_selected[session.world] = character_id
	session.account_data["last_selected"] = last_selected
	_store.save_account(session.account_id, session.account_data)
	var character: ServerCharacter = ServerCharacter.from_data(character_id, record["data"])
	# A character saved in a map that must not be re-entered starts in that map's forcedReturn (decomp/spec/field.md:
	# the server alone handles forcedReturn on login), so the client is told that map straight away.
	GameServer.apply_forced_return(character)
	# The result goes first: the client holds what follows (the buddy list, the mail…) for the game.
	session.send_to_client(
		LoginPackets.select_result(LoginCodes.SelectResult.OK, character_id, character.map_id, character.spawn_portal)
	)
	_get_channel(session.world, session.channel).enter_game(session, character)


## [param character_id]'s record when it belongs to [param session]'s account and world, else an empty dictionary.
func _own_character(session: ClientSession, character_id: int) -> Dictionary:
	var record: Dictionary = _store.get_character(character_id)
	if record.is_empty() or int(record["account_id"]) != session.account_id or int(record["world"]) != session.world:
		return { }
	return record


func _has_channel(world: int, channel: int) -> bool:
	return _get_channel(world, channel) != null


## World [param world_id]'s server, or null.
func _get_world(world_id: int) -> WorldServer:
	for world: WorldServer in _worlds:
		if world.id == world_id:
			return world
	return null


## [param world_id]'s channel [param channel]'s server, or null.
func _get_channel(world_id: int, channel: int) -> GameServer:
	var world: WorldServer = _get_world(world_id)
	return world.channels[channel] if world != null and channel >= 0 and channel < world.channels.size() else null
