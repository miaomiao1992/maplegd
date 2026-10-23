## The login side of the server (Phase 5 step 4; login-and-channels.md, characters.md): it owns every connection
## until a character is selected, then hands it to the [GameServer]; a logout hands it back. It logs accounts in
## (one login per account), lists the worlds, a channel's characters (3 per world), checks names, makes characters
## from the creation rules, runs the two-step deletion and enters the selected character in the game.
class_name LoginServer
extends RefCounted

## Login results (login-and-channels.md "Login" 2; the clone's own numbers, the client picks the notice).
enum LoginResult { OK = 0, BLOCKED_ID = 1, WRONG_PASSWORD = 2, NOT_REGISTERED = 3, ALREADY_LOGGED_IN = 4,
	TROUBLE = 5 }
## Name check results (characters.md "Name rules").
enum NameResult { AVAILABLE = 0, IN_USE = 1, CANNOT_USE = 2, CANNOT_PROCESS = 3 }
## Creation results (characters.md "Creation" 6).
enum CreateResult { OK = 0, NO_SLOTS = 1, TIMEOUT = 2, CANNOT_USE_NAME = 3, UNAVAILABLE_CLASS = 4, RESTRICTED = 5 }
## Deletion results (characters.md "Deletion").
enum DeleteResult { RESERVED = 0, CANCELLED = 1, DELETED = 2, TOO_SOON = 3, FAILED = 4 }
## Character list and select results.
enum SelectResult { OK = 0, FAILED = 1, DELETION_PENDING = 2 }

## Channel status values (the channel status message).
enum ChannelStatus { NORMAL = 0, UNSELECTABLE = 1, CLOSED = 2 }

## At most this many characters per account and world (characters.md "Character list" 1).
const SLOTS: int = 3
## The deletion wait: 24 hours above level 10, else 5 minutes (characters.md "Deletion" 2).
const DELETE_WAIT_HIGH_S: int = 24 * 60 * 60
const DELETE_WAIT_LOW_S: int = 5 * 60
const DELETE_WAIT_LEVEL: int = 10
## Where a new character starts (assumed: Mushroom Town's west entrance; not in the client data).
const START_MAP: int = 1
## The worlds this server offers: live CW's one world, Windia (id 80: the only world with its own button art; the
## user's screenshots 2026-10-23), with one channel until channels come (Phase 5 step 5; live has 40).
const WORLDS: Array[Dictionary] = [
	{"id": 80, "name": "Windia", "flag": 0, "event_message": "", "channels": [{"id": 0, "name": "Windia-1"}]},
]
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

var _game: GameServer
var _rules: CreationRules
## The logged-in accounts: account id → its session.
var _logged_in: Dictionary[int, ClientSession] = {}


func _init(game: GameServer) -> void:
	_game = game
	_rules = Assets.creation_rules()


## A new connection, not logged in yet.
func connect_client() -> ClientSession:
	var session := ClientSession.new()
	sessions.append(session)
	return session


## A connection that closed: its character leaves the game (saved) and its account is free again.
func disconnect_client(session: ClientSession) -> void:
	_game.disconnect_client(session)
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


## A character's list entry: its id, name, stats, look and the time its deletion was reserved (0 for none).
func make_entry(record: Dictionary) -> Dictionary:
	var data: Dictionary = record["data"]
	var stats: Dictionary = data.get("stats", {})
	var look: Array = []
	var appearance: Dictionary = data.get("appearance", {})
	if not appearance.is_empty():
		var skin: int = int(appearance.get("skin", 0))
		look = [["", Player.BODY_ID + skin], ["", Player.HEAD_ID + skin], ["Face", int(appearance.get("face", 0))],
			["Hair", int(appearance.get("hair", 0))]]
	var worn: Dictionary = (data.get("inventory", {}) as Dictionary).get(ItemData.Tab.EQUIP, {})
	for slot: Variant in worn:
		if int(slot) < 0:
			var item_id: int = int((worn[slot] as Array)[0])
			look.append([EquipSlots.get_category(item_id), item_id])
	return {"id": record["id"], "name": record["name"], "level": int(stats.get("level", 1)),
		"job": int(stats.get("job", 0)), "gender": int(stats.get("gender", 0)), "stats": stats, "look": look,
		"map_id": record["map_id"], "reserved_at": int(data.get("delete_reserved_at", 0))}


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
				var items: Dictionary[int, int] = {}
				items.assign(message.get("items", {}))
				_game.join(session, CharacterStats.from_data(message.get("stats", {})), equipment, items)
				session.send_to_client(Packet.joined(session.character.id))
		return
	match op:
		Packet.WORLD_LIST_REQUEST:
			var worlds: Array = []
			for world: Dictionary in WORLDS:
				var entry: Dictionary = world.duplicate(true)
				for channel: Dictionary in entry["channels"]:
					channel["load"] = get_load(int(world["id"]), int(channel["id"]))
				worlds.append(entry)
			var last_world: int = int(session.account_data.get("last_world", WORLDS[0]["id"]))
			session.send_to_client(Packet.world_list(worlds, last_world))
		Packet.WORLD_SELECT:
			_send_channel_status(session, int(message.get("world", -1)))
		Packet.CHANNEL_SELECT:
			_select_channel(session, int(message.get("world", -1)), int(message.get("channel", -1)))
		Packet.NAME_CHECK:
			var character_name: String = str(message.get("name", ""))
			session.send_to_client(Packet.name_check_result(character_name, _check_name(character_name)))
		Packet.CREATE_CHARACTER:
			_create(session, message)
		Packet.DELETE_RESERVE, Packet.DELETE_CANCEL, Packet.DELETE_CHARACTER:
			_delete(session, op, int(message.get("character_id", 0)))
		Packet.SELECT_CHARACTER:
			_select(session, int(message.get("character_id", 0)))


## Logs [param account_name] in: an unknown name is refused, or registered when [member auto_register] is on.
func _login(session: ClientSession, account_name: String, password: String) -> void:
	var store: CharacterStore = _game.store
	if store == null or account_name.is_empty():
		session.send_to_client(Packet.login_result(LoginResult.TROUBLE))
		return
	var account: Dictionary = store.find_account(account_name)
	if account.is_empty():
		if not auto_register:
			session.send_to_client(Packet.login_result(LoginResult.NOT_REGISTERED))
			return
		var salt: String = Crypto.new().generate_random_bytes(SALT_BYTES).hex_encode()
		if store.create_account(account_name, hash_password(password, salt), salt) == 0:
			session.send_to_client(Packet.login_result(LoginResult.TROUBLE))
			return
		account = store.find_account(account_name)
	elif not check_password(account, password):
		session.send_to_client(Packet.login_result(LoginResult.WRONG_PASSWORD))
		return
	var account_id: int = int(account["id"])
	if _logged_in.has(account_id):
		session.send_to_client(Packet.login_result(LoginResult.ALREADY_LOGGED_IN))
		return
	_logged_in[account_id] = session
	session.account_id = account_id
	session.account_data = account.get("data", {})
	session.send_to_client(Packet.login_result(LoginResult.OK, account_id, str(account["name"]),
			bool(session.account_data.get("gm", false))))


## Picks a world and channel and sends its character list.
func _select_channel(session: ClientSession, world: int, channel: int) -> void:
	if not _has_channel(world, channel):
		session.send_to_client(Packet.character_list(SelectResult.FAILED, [], 0, SLOTS))
		return
	session.world = world
	session.channel = channel
	session.account_data["last_world"] = world
	_game.store.save_account(session.account_id, session.account_data)
	_send_character_list(session)


## The picked world's channels with their load and status (an empty list for an unknown world).
func _send_channel_status(session: ClientSession, world: int) -> void:
	var channels: Array = []
	for entry: Dictionary in WORLDS:
		if int(entry["id"]) != world:
			continue
		for channel: Dictionary in entry["channels"]:
			channels.append({"id": channel["id"], "load": get_load(world, int(channel["id"])),
				"status": ChannelStatus.NORMAL})
	session.send_to_client(Packet.channel_status(world, channels))


## [param world]'s [param channel]'s load gauge fill (0..[constant LOAD_GAUGE_PX] px).
func get_load(world: int, channel: int) -> int:
	@warning_ignore("integer_division")
	return mini(get_user_count(world, channel) * LOAD_GAUGE_PX / CHANNEL_CAPACITY, LOAD_GAUGE_PX)


## How many characters are in the game on [param world]'s [param channel].
func get_user_count(world: int, channel: int) -> int:
	var count: int = 0
	for session: ClientSession in sessions:
		if session.character != null and session.world == world and session.channel == channel:
			count += 1
	return count


func _send_character_list(session: ClientSession) -> void:
	var entries: Array = []
	for record: Dictionary in _game.store.list_characters(session.account_id, session.world):
		entries.append(make_entry(record))
	var last_selected: Dictionary = session.account_data.get("last_selected", {})
	session.send_to_client(Packet.character_list(SelectResult.OK, entries, int(last_selected.get(session.world, 0)),
			SLOTS))


func _check_name(character_name: String) -> NameResult:
	if _rules == null:
		return NameResult.CANNOT_PROCESS
	if not CreationRules.is_name_well_formed(character_name) or _rules.is_name_forbidden(character_name):
		return NameResult.CANNOT_USE
	if not _game.store.find_character(character_name).is_empty():
		return NameResult.IN_USE
	return NameResult.AVAILABLE


## Makes a beginner from [param choice] (the name, gender, look and the four stats) after checking every rule.
func _create(session: ClientSession, choice: Dictionary) -> void:
	if session.world < 0:
		session.send_to_client(Packet.create_result(CreateResult.RESTRICTED))
		return
	if _game.store.list_characters(session.account_id, session.world).size() >= SLOTS:
		session.send_to_client(Packet.create_result(CreateResult.NO_SLOTS))
		return
	var character_name: String = str(choice.get("name", ""))
	if _check_name(character_name) != NameResult.AVAILABLE:
		session.send_to_client(Packet.create_result(CreateResult.CANNOT_USE_NAME))
		return
	if not _rules.is_choice_allowed(choice):
		session.send_to_client(Packet.create_result(CreateResult.UNAVAILABLE_CLASS))
		return
	var stats := CharacterStats.new()
	stats.character_name = character_name
	stats.gender = int(choice["gender"])
	stats.strength = int(choice["strength"])
	stats.dexterity = int(choice["dexterity"])
	stats.intelligence = int(choice["intelligence"])
	stats.luck = int(choice["luck"])
	var character := ServerCharacter.new(0, stats)
	character.appearance = {"skin": int(choice["skin"]), "face": int(choice["face"]), "hair": int(choice["hair"])}
	var outfit: Array[int] = [int(choice["top"]), int(choice["bottom"]), int(choice["shoes"]), int(choice["weapon"])]
	ServerEquipment.wear_new(character, outfit)
	character.refresh_stats()
	var character_id: int = _game.store.create_character(session.account_id, session.world, character_name,
			character.to_data(START_MAP))
	if character_id == 0:
		session.send_to_client(Packet.create_result(CreateResult.CANNOT_USE_NAME))
		return
	session.send_to_client(Packet.create_result(CreateResult.OK, make_entry(_game.store.get_character(character_id))))


## The deletion steps: reserve (records the time), cancel, and delete once the wait has passed.
func _delete(session: ClientSession, op: int, character_id: int) -> void:
	var record: Dictionary = _own_character(session, character_id)
	if record.is_empty():
		session.send_to_client(Packet.delete_result(character_id, DeleteResult.FAILED))
		return
	var data: Dictionary = record["data"]
	var reserved_at: int = int(data.get("delete_reserved_at", 0))
	var now: int = int(Time.get_unix_time_from_system())
	match op:
		Packet.DELETE_RESERVE:
			if reserved_at == 0:
				reserved_at = now
				data["delete_reserved_at"] = reserved_at
				_game.store.save_character(character_id, data)
			session.send_to_client(Packet.delete_result(character_id, DeleteResult.RESERVED, reserved_at))
		Packet.DELETE_CANCEL:
			data.erase("delete_reserved_at")
			_game.store.save_character(character_id, data)
			session.send_to_client(Packet.delete_result(character_id, DeleteResult.CANCELLED))
		Packet.DELETE_CHARACTER:
			var wait: int = DELETE_WAIT_HIGH_S if int(record["level"]) > DELETE_WAIT_LEVEL else DELETE_WAIT_LOW_S
			if reserved_at == 0 or now < reserved_at + wait:
				session.send_to_client(Packet.delete_result(character_id, DeleteResult.TOO_SOON, reserved_at))
				return
			var result: DeleteResult = DeleteResult.DELETED if _game.store.delete_character(character_id) \
					else DeleteResult.FAILED
			session.send_to_client(Packet.delete_result(character_id, result))


## Enters [param character_id] in the game: it must be the account's, in the chosen world, and not being deleted.
func _select(session: ClientSession, character_id: int) -> void:
	var record: Dictionary = _own_character(session, character_id)
	if record.is_empty():
		session.send_to_client(Packet.select_result(SelectResult.FAILED))
		return
	if int((record["data"] as Dictionary).get("delete_reserved_at", 0)) != 0:
		session.send_to_client(Packet.select_result(SelectResult.DELETION_PENDING))
		return
	var last_selected: Dictionary = session.account_data.get("last_selected", {})
	last_selected[session.world] = character_id
	session.account_data["last_selected"] = last_selected
	_game.store.save_account(session.account_id, session.account_data)
	var character: ServerCharacter = ServerCharacter.from_data(character_id, record["data"])
	_game.enter_game(session, character)
	session.send_to_client(Packet.select_result(SelectResult.OK, character_id, character.map_id))


## [param character_id]'s record when it belongs to [param session]'s account and world, else an empty dictionary.
func _own_character(session: ClientSession, character_id: int) -> Dictionary:
	var record: Dictionary = _game.store.get_character(character_id)
	if record.is_empty() or int(record["account_id"]) != session.account_id or int(record["world"]) != session.world:
		return {}
	return record


func _has_channel(world: int, channel: int) -> bool:
	for entry: Dictionary in WORLDS:
		if int(entry["id"]) == world:
			for channel_entry: Dictionary in entry["channels"]:
				if int(channel_entry["id"]) == channel:
					return true
	return false

