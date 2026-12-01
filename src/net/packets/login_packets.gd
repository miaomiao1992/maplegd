## The login flow's messages (login-and-channels.md, characters.md): login, worlds and channels, the character
## list, creation, deletion, selection, logout, back to select, and the network join stand-in. The result codes
## are in [LoginCodes].
## The ops stay in [Packet], the op registry.
class_name LoginPackets
extends RefCounted


static func join(stats: Dictionary, equipment: Array[int], items: Dictionary[int, int]) -> Dictionary:
	return { "op": Packet.JOIN, "stats": stats, "equipment": equipment, "items": items }


static func login(account_name: String, password: String) -> Dictionary:
	return { "op": Packet.LOGIN, "account": account_name, "password": password }


static func login_result(result: int, account_id: int = 0, account_name: String = "", gm: bool = false) -> Dictionary:
	return { "op": Packet.LOGIN_RESULT, "result": result, "account_id": account_id, "account": account_name, "gm": gm }


static func world_list_request() -> Dictionary:
	return { "op": Packet.WORLD_LIST_REQUEST }


## [param worlds]: each {"id", "name", "flag", "event_message", "channels": [{"id", "name", "load"}]} (the load
## as in [method channel_status]).
static func world_list(worlds: Array, last_world: int) -> Dictionary:
	return { "op": Packet.WORLD_LIST, "worlds": worlds, "last_world": last_world }


static func world_select(world: int) -> Dictionary:
	return { "op": Packet.WORLD_SELECT, "world": world }


## [param channels]: each {"id", "load" (the gauge fill, 0..58 px), "status" (0 normal, 1 unselectable, 2 closed)};
## empty when the world can't be picked.
static func channel_status(world: int, channels: Array) -> Dictionary:
	return { "op": Packet.CHANNEL_STATUS, "world": world, "channels": channels }


static func channel_select(world: int, channel: int) -> Dictionary:
	return { "op": Packet.CHANNEL_SELECT, "world": world, "channel": channel }


## [param characters]: the list entries ([method LoginServer.make_entry]), in display order.
## The character list; "server_time" is the server's clock (Unix seconds) when sent, which the deletion countdowns
## count against.
static func character_list(result: int, characters: Array, last_selected: int, slots: int) -> Dictionary:
	return {
		"op": Packet.CHARACTER_LIST,
		"result": result,
		"characters": characters,
		"last_selected": last_selected,
		"slots": slots,
		"server_time": int(Time.get_unix_time_from_system()),
	}


static func name_check(character_name: String) -> Dictionary:
	return { "op": Packet.NAME_CHECK, "name": character_name }


static func name_check_result(character_name: String, result: int) -> Dictionary:
	return { "op": Packet.NAME_CHECK_RESULT, "name": character_name, "result": result }


## [param choice]: "name", "gender", "skin", "face", "hair", "top", "bottom", "shoes", "weapon", "strength",
## "dexterity", "intelligence", "luck".
static func create_character(choice: Dictionary) -> Dictionary:
	var message: Dictionary = choice.duplicate()
	message["op"] = Packet.CREATE_CHARACTER
	return message


static func create_result(result: int, entry: Dictionary = { }) -> Dictionary:
	return { "op": Packet.CREATE_RESULT, "result": result, "character": entry }


static func delete_request(op: int, character_id: int) -> Dictionary:
	return { "op": op, "character_id": character_id }


## [param reserved_at]: the reservation's unix time (0 when canceled or deleted).
static func delete_result(character_id: int, result: int, reserved_at: int = 0) -> Dictionary:
	return { "op": Packet.DELETE_RESULT, "character_id": character_id, "result": result, "reserved_at": reserved_at }


static func select_character(character_id: int) -> Dictionary:
	return { "op": Packet.SELECT_CHARACTER, "character_id": character_id }


## [param spawn_portal]: the portal id the character spawns at (-1 for the map's default spawn).
static func select_result(result: int, character_id: int = 0, map_id: int = 0, spawn_portal: int = -1) -> Dictionary:
	return {
		"op": Packet.SELECT_RESULT,
		"result": result,
		"character_id": character_id,
		"map_id": map_id,
		"spawn_portal": spawn_portal,
	}


static func logout() -> Dictionary:
	return { "op": Packet.LOGOUT }


## [param appearance]: {"skin", "face", "hair"} (empty: the client keeps its own look).
## [param channel]: the channel the character is on (0-based).
static func character_data(stats: Dictionary, appearance: Dictionary = { }, channel: int = 0) -> Dictionary:
	return { "op": Packet.CHARACTER_DATA, "stats": stats, "appearance": appearance, "channel": channel }


static func joined(character_id: int) -> Dictionary:
	return { "op": Packet.JOINED, "character_id": character_id }


static func go_to_select(token: String, world: int, channel: int) -> Dictionary:
	return { "op": Packet.GO_TO_SELECT, "token": token, "world": world, "channel": channel }
