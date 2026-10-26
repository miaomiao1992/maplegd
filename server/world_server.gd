## One world (Phase 5 step 5; login-and-channels.md): its channels, each a [GameServer] with its own fields and
## characters, all in one process and ticked together (so their clocks agree and timers survive a channel change).
## A channel change moves the character itself from one channel to another; the client then enters its map as on a
## first login and is sent the whole character again.
class_name WorldServer
extends RefCounted

## Live CW's one world: Windia (id 80, the only world with its own button art), 40 channels (the user's screenshots
## 2026-10-23). The in-process world (offline play) has fewer.
const DEFAULT_ID: int = 80
const DEFAULT_NAME: String = "Windia"
const DEFAULT_CHANNELS: int = 40
const LOCAL_CHANNELS: int = 4
## Channel change refusals (login-and-channels.md "Channel change" 5): 1 can't move there, 15 not on this map.
const REFUSED: int = 1
const REFUSED_ON_MAP: int = 15
## fieldLimit bit 4: no channel change or Cash Shop on the map (field.md "Field limits").
const NO_MIGRATE_LIMIT: int = 0x10

var id: int = 0
var world_name: String = ""
var channels: Array[GameServer] = []
## When the world started (engine ms), for /uptime.
var started_ms: int = Time.get_ticks_msec()
## The GM scrolling notice everyone sees ("" for none; /notice).
var ticker: String = ""
## The world's parties (members may be on different channels).
var parties := ServerParties.new(self)
## The world's buddy lists and blacklists.
var buddies := ServerBuddies.new(self)
## The world's MapleChat rooms.
var maple_chat := ServerMapleChat.new(self)
## The world's houses (one registry for every channel).
var housing := ServerHousing.new(self)
## The database every channel saves to (null: nothing is kept).
var store: CharacterStore:
	set(value):
		store = value
		for channel: GameServer in channels:
			channel.store = value

## The online sessions by character id and by lowercase character name, kept by [method add_session] and
## [method remove_session] as characters enter and leave the game on any channel.
var _sessions_by_id: Dictionary[int, ClientSession] = { }
var _sessions_by_name: Dictionary[String, ClientSession] = { }


## A world [param world_id] named [param name] with [param channel_count] channels; [param first], when given,
## becomes channel 0 (the in-process server debug scenes already use).
func _init(world_id: int, name: String, channel_count: int, first: GameServer = null) -> void:
	id = world_id
	world_name = name
	for index: int in maxi(channel_count, 1):
		var channel: GameServer = first if index == 0 and first != null else GameServer.new()
		channel.world = self
		channel.channel_id = index
		channels.append(channel)


## Adds [param count] channels (/addchannels) and tells everyone the new list. Returns how many it has now.
func add_channels(count: int) -> int:
	for index: int in count:
		var channel := GameServer.new()
		channel.world = self
		channel.channel_id = channels.size()
		channel.store = store
		channels.append(channel)
	for channel: GameServer in channels:
		for session: ClientSession in channel.sessions:
			session.send_to_client(Packet.world_list(get_world_list(), id))
	return channels.size()


## Every online session in every channel.
func get_all_sessions() -> Array[ClientSession]:
	var all: Array[ClientSession] = []
	for channel: GameServer in channels:
		all.append_array(channel.sessions)
	return all


## The online session of the character named [param character_name] (any case) in any channel, or null.
func find_session_by_name(character_name: String) -> ClientSession:
	return _sessions_by_name.get(character_name.to_lower())


## The online session of character [param character_id] in any channel, or null.
func find_session_by_id(character_id: int) -> ClientSession:
	return _sessions_by_id.get(character_id)


## Indexes [param session]'s character as online ([method GameServer.enter_game]).
func add_session(session: ClientSession) -> void:
	_sessions_by_id[session.character.id] = session
	_sessions_by_name[session.character.stats.character_name.to_lower()] = session


## Drops [param session]'s character from the online index ([method GameServer.leave_game]).
func remove_session(session: ClientSession) -> void:
	var character: ServerCharacter = session.character
	if _sessions_by_id.get(character.id) == session:
		_sessions_by_id.erase(character.id)
	var key: String = character.stats.character_name.to_lower()
	if _sessions_by_name.get(key) == session:
		_sessions_by_name.erase(key)


## Saves every channel's characters and accounts ([method GameServer.save_sessions]). Returns how many characters.
func save_all() -> int:
	var saved: int = 0
	for channel: GameServer in channels:
		saved += channel.save_sessions()
	return saved


## Channel [param channel]'s name, as the channel list shows it ("Windia-3").
func get_channel_name(channel: int) -> String:
	return "%s-%d" % [world_name, channel + 1]


## Advances every channel by [param elapsed_ms].
func tick(elapsed_ms: int) -> void:
	for channel: GameServer in channels:
		channel.tick(elapsed_ms)
	parties.tick(elapsed_ms)


## The channel list the login sends: {"id", "name" (World-n), "load"} per channel ([param load_of]: channel → its
## gauge fill).
func describe_channels(load_of: Callable) -> Array:
	var list: Array = []
	for channel: GameServer in channels:
		list.append(
			{
				"id": channel.channel_id,
				"name": "%s-%d" % [world_name, channel.channel_id + 1],
				"load": int(load_of.call(channel.channel_id)),
			}
		)
	return list


## [param channel]'s load gauge fill (0..[constant LoginServer.LOAD_GAUGE_PX] px; full at
## [constant LoginServer.CHANNEL_CAPACITY] players, assumed).
func get_load(channel: int) -> int:
	@warning_ignore("integer_division")
	return mini(
		get_user_count(channel) * LoginServer.LOAD_GAUGE_PX / LoginServer.CHANNEL_CAPACITY,
		LoginServer.LOAD_GAUGE_PX,
	)


## The world list (the login's form): this world with its channels and their loads (the flag and event message are
## never shown in CW).
func get_world_list() -> Array:
	return [{ "id": id, "name": world_name, "flag": 0, "event_message": "", "channels": describe_channels(get_load) }]


## How many characters play on [param channel].
func get_user_count(channel: int) -> int:
	return channels[channel].sessions.size() if channel >= 0 and channel < channels.size() else 0


## Moves [param session]'s character from its channel to [param target], or refuses with a reason. The character
## keeps everything the server holds (stats, inventory, buffs, cooldowns); it re-enters its map where it stood (the
## field entry's chase position; the nearest spawn portal is the fallback).
func change_channel(session: ClientSession, target: int) -> void:
	var from: GameServer = (
		channels[session.channel] if session.channel >= 0 and session.channel < channels.size() else null
	)
	if (
		from == null or target < 0 or target >= channels.size() or target == session.channel
		or session.character == null or session.character.stats.hp <= 0
	):
		session.send_to_client(Packet.channel_change_refused(REFUSED))
		return
	var data: MapData = session.field.data if session.field != null else null
	if data != null and data.info != null and data.info.field_limit & NO_MIGRATE_LIMIT:
		session.send_to_client(Packet.channel_change_refused(REFUSED_ON_MAP))
		return
	var character: ServerCharacter = session.character
	var map_id: int = session.field.map_id if session.field != null else character.map_id
	# Live CW lands the character at the nearest spawn point (the user, 2026-10-24); spawn points mostly share the
	# name "sp", so its position goes as the chase.
	var spawn: PortalData = from.get_nearest_spawn_point(session)
	var landing := Vector2i(spawn.x, spawn.y) if spawn != null else Vector2i(character.x, character.y)
	# A migration isn't a disconnect: the party keeps the member online and its leader.
	session.migrating = true
	from.leave_game(session)
	character.map_id = map_id
	channels[target].enter_game(session, character)
	session.migrating = false
	session.send_to_client(
		Packet.channel_changed(target, map_id, spawn.portal_name if spawn != null else "sp", landing)
	)
