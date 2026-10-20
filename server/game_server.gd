## The game server, running in-process for now: it owns the characters (stats, EXP, mesos, inventory), the
## fields with their mobs and drops, and talks to each client only through [Packet] messages on its
## [ClientSession]. Networking will later replace the session's queues; nothing else should need to change.
##
## Drive it with [method tick] once per game update, after the clients have sent that update's messages.
class_name GameServer
extends RefCounted

const EXP_TABLE_PATH: String = "res://server/data/exp_table_cw.tres"
const DROP_TABLE_PATH: String = "res://server/data/drop_table_cw.tres"

## The local server, made on first use.
static var _local: GameServer

## Server time, advanced by [method tick].
var now_ms: int = 0
var fields: Dictionary[int, ServerField] = {}
var sessions: Array[ClientSession] = []
var exp_table: ExpTableData
var drop_table: DropTableData
var random := RandomNumberGenerator.new()

var _next_character_id: int = 1


func _init() -> void:
	exp_table = load(EXP_TABLE_PATH) as ExpTableData
	drop_table = load(DROP_TABLE_PATH) as DropTableData
	random.randomize()


## The in-process server every local client connects to.
static func get_local() -> GameServer:
	if _local == null:
		_local = GameServer.new()
	return _local


## Connects a client playing a character made from [param starting_stats] (there are no accounts yet).
func connect_client(starting_stats: CharacterStats) -> ClientSession:
	var session := ClientSession.new()
	session.character = ServerCharacter.new(_next_character_id, starting_stats)
	_next_character_id += 1
	sessions.append(session)
	return session


## Disconnects [param session]: its character leaves its field.
func disconnect_client(session: ClientSession) -> void:
	if session.field != null:
		session.field.remove_session(session)
	sessions.erase(session)


## The field of map [param map_id], loaded on first use.
func get_field(map_id: int) -> ServerField:
	if not fields.has(map_id):
		fields[map_id] = ServerField.new(self, map_id)
	return fields[map_id]


## Advances the server by [param elapsed_ms]: handles what the clients sent, then runs every field.
func tick(elapsed_ms: int) -> void:
	now_ms += elapsed_ms
	for session: ClientSession in sessions.duplicate():
		for message: Dictionary in session.take_from_client():
			_handle(session, message)
	for field: ServerField in fields.values():
		field.tick(now_ms)


func _handle(session: ClientSession, message: Dictionary) -> void:
	match int(message.get("op", -1)):
		Packet.ENTER_FIELD:
			if session.field != null:
				session.field.remove_session(session)
			get_field(int(message["map_id"])).add_session(session)
			session.send_to_client(Packet.stat_changed(session.character.get_stat_values(
					["level", "job", "experience", "meso", "hp", "mp", "max_hp", "max_mp", "ap", "sp"])))
		Packet.MOB_MOVE:
			if session.field != null:
				session.field.handle_mob_move(session, message)
		Packet.MELEE_ATTACK, Packet.SHOOT_ATTACK, Packet.MAGIC_ATTACK:
			if session.field != null:
				session.field.handle_attack(session, message)
		Packet.USER_HIT:
			session.character.take_damage(int(message["damage"]))
			session.send_to_client(Packet.stat_changed(session.character.get_stat_values(["hp"])))
		Packet.DROP_PICKUP:
			if session.field != null:
				session.field.handle_pickup(session, message)
		Packet.ITEM_MOVE:
			if session.field != null:
				session.field.handle_item_move(session, message)
		Packet.MESO_DROP:
			if session.field != null:
				session.field.handle_meso_drop(session, message)
		Packet.CHAT:
			if session.field != null:
				session.field.handle_chat(session, message)
		_:
			push_warning("The server can't handle message %s." % message)
