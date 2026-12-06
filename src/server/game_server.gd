## The game server, running in-process for now: it owns the characters (stats, EXP, mesos, inventory), the
## fields with their mobs and drops, and talks to each client only through [Packet] messages on its
## [ClientSession]. Networking will later replace the session's queues; nothing else should need to change.
##
## Drive it with [method tick] once per game update, after the clients have sent that update's messages.
class_name GameServer
extends RefCounted

## An empty field is unloaded after this long (keeping its spawns for a quick return).
const EMPTY_FIELD_KEEP_MS: int = 300000
## Portal type 0: a spawn point.
const SPAWN_PORTAL: int = 0
const DROP_TABLE_PATH: String = "res://server/data/drop_table_cw.tres"
## The chat line every login starts with.
const WELCOME_LINE: String = "[Welcome] Welcome to MapleStory!!"
## The 1st-job passives that raise HP / MP recovery from items ("y" percent): Improved HP Recovery (warriors)
## and Improved MP Recovery (magicians).
const HP_RECOVERY_SKILL: int = 1000000
const MP_RECOVERY_SKILL: int = 2000000
## Regeneration amounts (decomp/spec/characters.md "Not settled": the client has none, these are the classic ones; the
## MP base of 3 is live-confirmed): HP per request while standing still, MP per request plus Improved MP Recovery's
## "x" percent of max MP (CW's text: 1 % of max MP every 10 s at every level), both times the map's info
## "recovery" rate. Requests closer than
## [constant REGEN_MIN_GAP_MS] are ignored (the client sends after more than 10 s; some slack for timing). Death
## (cw-systems.md §7): no EXP is lost on maps with this field-limit bit (decomp/spec/field.md "Death and revive" 7); a
## Safety Charm (Cash Shop) prevents the loss and revives with full HP and MP. Reviving in town otherwise restores this
## much HP (the classic amount; CW's isn't known). A map without a return map sends the character back to the same map.
const SAFETY_CHARM: int = 5130000
const REVIVE_HP: int = 50
const NO_RETURN_MAP: int = 999999999
const HP_REGEN_AMOUNT: int = 10
const MP_REGEN_AMOUNT: int = 3
const REGEN_MIN_GAP_MS: int = 9000
## Return Scroll to My Home (housing.md 3).
const HOME_SCROLL: int = 2030010
## How often every connected character is saved (server ms), besides on leaving.
const AUTOSAVE_MS: int = 300000
## The re-login token a logout answers with (the clone keeps the connection, so any non-empty value does).
const RELOGIN_TOKEN: String = "relogin"

## The local server, made on first use.
static var _local: GameServer

## The next in-process character id without a database, shared by every channel (ids are world-wide).
static var _next_character_id: int = 1
## A fixed wall clock (unix seconds) for tests; below 0 the system clock runs ([method get_unix_time]).
static var unix_time_override: float = -1.0

## Server time, advanced by [method tick].
var now_ms: int = 0
## The world this channel belongs to (null for a lone server) and its channel number (0-based).
var world: WorldServer
## The channel's party quest runs (KPQ).
var party_quests: PartyQuests
## The channel's trades.
var trades: ServerTrades
## The channel's mini rooms (Omok, Match Cards).
var mini_rooms: ServerMiniRooms
## The channel's player shops.
var player_shops: ServerPlayerShops
var reports: ServerReports
var channel_id: int = 0
var fields: Dictionary[int, ServerField] = { }
## The timed spawn points' respawn times of unloaded fields: map id → {point index: server ms}.
var spawn_timers: Dictionary[int, Dictionary] = { }
## When each empty field emptied (server ms).
var _empty_since_ms: Dictionary[int, int] = { }
## House owner key → the house instance map it uses on this channel ([ServerHousing]).
var house_instances: Dictionary = { }
## The houses without a world (a lone channel).
var _own_housing: ServerHousing
var sessions: Array[ClientSession] = []
var exp_table: ExpTableData
var drop_table: DropTableData
var random := RandomNumberGenerator.new()

## Where characters are kept between sessions (Phase 5 step 3); null: nothing is kept (the in-process server).
var store: CharacterStore
var _next_autosave_ms: int = AUTOSAVE_MS


func _init() -> void:
	party_quests = PartyQuests.new(self)
	trades = ServerTrades.new(self)
	mini_rooms = ServerMiniRooms.new(self)
	player_shops = ServerPlayerShops.new(self)
	reports = ServerReports.new(self)
	exp_table = load(ExpTableData.PATH) as ExpTableData
	drop_table = load(DROP_TABLE_PATH) as DropTableData
	random.randomize()


## The in-process server every local client connects to.
## It is channel 0 of a local world ([constant WorldServer.LOCAL_CHANNELS] channels), so channel changes work offline.
static func get_local() -> GameServer:
	if _local == null:
		ServerRules.load_file()
		_local = GameServer.new()
		WorldServer.new(WorldServer.DEFAULT_ID, WorldServer.DEFAULT_NAME, WorldServer.LOCAL_CHANNELS, _local)
	return _local


## Connects a client playing a character made from [param starting_stats] (a stand-in for logging in, Phase 5
## step 4). With a [member store], a character of that name is loaded when it exists, else made and saved.
## [param starting_equipment]: the item ids a new character wears, made into new items; [param starting_items]:
## item id → count put in its inventory (debug ammunition).
func connect_client(
	starting_stats: CharacterStats,
	starting_equipment: Array[int] = [],
	starting_items: Dictionary[int, int] = { },
) -> ClientSession:
	var session := ClientSession.new()
	join(session, starting_stats, starting_equipment, starting_items)
	return session


## Puts [param session] in the game with the character named in [param starting_stats] (loaded when the store has
## it, else made from the client's starting stats, equipment and items): the development stand-in for logging in.
func join(
	session: ClientSession,
	starting_stats: CharacterStats,
	starting_equipment: Array[int] = [],
	starting_items: Dictionary[int, int] = { },
) -> void:
	var record: Dictionary = (
		store.find_character(starting_stats.character_name)
		if (store != null and not starting_stats.character_name.is_empty())
		else { }
	)
	if not record.is_empty():
		session.character = ServerCharacter.from_data(int(record["id"]), record["data"])
	else:
		session.character = ServerCharacter.new(_make_character_id(starting_stats.character_name), starting_stats)
		ServerEquipment.wear_new(session.character, starting_equipment)
		for item_id: int in starting_items:
			var item: ItemData = Assets.item(item_id)
			if item != null:
				session.character.inventory.add(item_id, starting_items[item_id], item.get_slot_max())
	enter_game(session, session.character)


## Puts [param character] in the game for [param session] (after character select, or a direct connect): its totals
## are worked out and it is saved; it enters a field with its client's ENTER_FIELD.
func enter_game(session: ClientSession, character: ServerCharacter) -> void:
	# The channel it came from (a channel change), −1 for a login.
	var previous_channel: int = session.channel if session.migrating else -1
	session.welcome_pending = not session.migrating
	session.character = character
	# A login in a map that sets forcedReturn starts in that return map instead, at its default spawn: the map must
	# not be re-entered from the outside. A channel change does the same in WorldServer.change_channel.
	if not session.migrating:
		apply_forced_return(character)
	session.field = null
	session.pending_map_id = -1
	session.channel = channel_id
	character.refresh_stats()
	sessions.append(session)
	save_character(session)
	if world != null:
		world.add_session(session)
		world.parties.on_enter_game(session)
		world.buddies.on_enter_game(session, previous_channel)
		world.maple_chat.on_enter_game(session)
	# The client never asks for its mail: the server pushes the list (ui-windows.md 79).
	ServerMail.send_list(session)
	ServerRecurringQuests.refresh(session, random)


## A new character's id: its database record's with a [member store] (made now, under [param character_name] or a
## generated name), else the next in-process number.
func _make_character_id(character_name: String) -> int:
	if store == null:
		_next_character_id += 1
		return _next_character_id - 1
	var made_name: String = character_name if not character_name.is_empty() else "Guest%d" % Time.get_ticks_usec()
	var character_id: int = store.create_character(0, 0, made_name, { })
	if character_id == 0:
		push_error("Couldn't make a database record for %s." % made_name)
		_next_character_id += 1
		return -_next_character_id
	return character_id


## The map a character standing in [param map_id] re-enters the world in: that map's forcedReturn when it sets one,
## else [param map_id] itself. Maps that must not be re-entered from the outside (boss approaches, the timed Subway
## rooms, party-quest stages) set it, and the server alone applies it, on login and on a channel change
## (decomp/spec/field.md "The server alone handles ... forcedReturn on login").
static func get_forced_return(map_id: int) -> int:
	var info: MapInfoData = Assets.map(map_id).info if map_id > 0 and Assets.has_map(map_id) else null
	if info == null or info.forced_return <= 0 or info.forced_return == NO_RETURN_MAP:
		return map_id
	return info.forced_return


## Moves [param character] to its map's forcedReturn, at that map's default spawn, when the map sets one; returns
## whether it moved. The server applies this where a character re-enters the world: login and channel change.
static func apply_forced_return(character: ServerCharacter) -> bool:
	var forced: int = get_forced_return(character.map_id)
	if forced == character.map_id:
		return false
	character.map_id = forced
	character.spawn_portal = -1
	return true


## Map [param map_id]'s first spawn point, where a forced return lands, or null.
static func get_default_spawn_point(map_id: int) -> PortalData:
	if map_id <= 0 or not Assets.has_map(map_id):
		return null
	for portal: PortalData in Assets.map(map_id).portals:
		if portal.type == SPAWN_PORTAL:
			return portal
	return null


## Saves [param session]'s character to the [member store] (nothing without one): where it would log back in is its
## map's forcedReturn when the map sets one (at its default spawn), else the map itself at the spawn point nearest
## to the character.
func save_character(session: ClientSession) -> void:
	if store == null or session.character == null or session.character.id <= 0:
		return
	var map_id: int = session.field.map_id if session.field != null else session.character.map_id
	# In its own map it comes back at the spawn point nearest to where it was; a forcedReturn map at its default.
	if session.field != null:
		var nearest: PortalData = get_nearest_spawn_point(session)
		session.character.spawn_portal = nearest.id if nearest != null else -1
	var forced: int = get_forced_return(map_id)
	if forced != map_id:
		map_id = forced
		session.character.spawn_portal = -1
	if not store.save_character(session.character.id, session.character.to_data(map_id)):
		push_error("Couldn't save character %d." % session.character.id)


## The wall clock the server dates saved records with (unix seconds): the system's, or
## [member unix_time_override] when set.
static func get_unix_time() -> float:
	return unix_time_override if unix_time_override >= 0.0 else Time.get_unix_time_from_system()


## Shuffles [param items] in place with [param generator] (uniform, as [method Array.shuffle]).
static func shuffle(items: Array, generator: RandomNumberGenerator) -> void:
	for index: int in range(items.size() - 1, 0, -1):
		var other: int = generator.randi_range(0, index)
		var held: Variant = items[index]
		items[index] = items[other]
		items[other] = held


## A random 62-bit serial for a locker record or a pet, drawn from [param generator] (the global generator when null).
static func make_serial(generator: RandomNumberGenerator = null) -> int:
	if generator == null:
		return randi() << 31 | randi()
	return generator.randi() << 31 | generator.randi()


## Saves every character on this channel and its account (nothing without a [member store]). Returns how many
## characters it went through.
func save_sessions() -> int:
	var saved: int = 0
	for session: ClientSession in sessions:
		if session.character == null:
			continue
		save_character(session)
		if session.account_id > 0 and store != null:
			store.save_account(session.account_id, session.account_data)
		saved += 1
	return saved


## The spawn point of [param session]'s map nearest to the character, or null.
func get_nearest_spawn_point(session: ClientSession) -> PortalData:
	if session.field == null:
		return null
	var best: PortalData = null
	var best_distance: float = INF
	var at := Vector2(session.character.x, session.character.y)
	for portal: PortalData in session.field.data.portals:
		if portal.type != SPAWN_PORTAL:
			continue
		var distance: float = at.distance_squared_to(Vector2(portal.x, portal.y))
		if distance < best_distance:
			best_distance = distance
			best = portal
	return best


## Takes [param session]'s character out of the game (logout to character select, or a disconnect): it and its
## account are saved and it leaves its field; the connection stays for the login server.
func leave_game(session: ClientSession) -> void:
	if session.character == null:
		return
	save_character(session)
	if session.account_id > 0 and store != null:
		store.save_account(session.account_id, session.account_data)
	leave_field(session)
	sessions.erase(session)
	if world != null:
		world.remove_session(session)
		world.parties.on_leave_game(session, session.migrating)
		world.buddies.on_leave_game(session, session.migrating)
		# A channel change keeps the room (the window stays open on the client).
		if not session.migrating:
			world.maple_chat.leave(session)
	session.character = null
	session.field = null
	session.pending_map_id = -1


## Takes [param session]'s character out of its field (a map change, the Cash Shop, leaving the game): any
## conversation, shop, storage or craft ends (their windows are gone on the client), it leaves its trade, mini room
## and player shop, then the field.
func leave_field(session: ClientSession) -> void:
	ServerNpcs.stop(session)
	ServerCrafting.stop(session)
	ServerShops.close(session)
	ServerStorage.close(session)
	trades.on_left_map(session)
	mini_rooms.leave(session)
	player_shops.leave(session)
	if session.field != null:
		session.field.remove_session(session)


## Answers a request that changes nothing, so the client may send the next one (an empty "exclusive" stat change).
static func unlock(session: ClientSession) -> void:
	session.send_to_client(CharacterPackets.stat_changed({ }, true))


## Takes [param count] of the stack in [param tab] slot [param slot] (all of it when larger) and sends the slot as it
## is now (nothing at all once the slot is clear); [param exclusive] also frees the client's pending request.
## [param keep_empty] keeps an emptied rechargeable in its slot at count 0 ([method Inventory.take]). Returns the
## taken [item id, count]; empty, and nothing is sent, when the slot is empty.
static func consume(
	session: ClientSession,
	tab: int,
	slot: int,
	count: int = 1,
	exclusive: bool = false,
	keep_empty: bool = false,
) -> Array:
	var inventory: Inventory = session.character.inventory
	var taken: Array = inventory.take(tab, slot, count, keep_empty)
	if not taken.is_empty():
		var left: Array = inventory.tabs.get(tab, { }).get(slot, [])
		session.send_to_client(InventoryPackets.inventory_operation(tab, { slot: left }, exclusive))
	return taken


## Gives [param count] of [param item_id] and sends the changed slots: [param stats] is the item's own data, by
## default a new item's ([method Inventory.make_item_stats]: an equip's stats). Returns the changed slots; empty,
## and nothing changes, when the item is unknown or doesn't fit.
static func give_item(session: ClientSession, item_id: int, count: int, stats: Variant = null) -> Dictionary:
	var item: ItemData = Assets.item(item_id)
	if item == null:
		return { }
	var data: Dictionary = Inventory.make_item_stats(item) if stats == null else stats
	var changed: Dictionary = session.character.inventory.add(item_id, count, item.get_slot_max(), data)
	if not changed.is_empty():
		session.send_to_client(InventoryPackets.inventory_operation(ItemData.get_tab(item_id), changed))
	return changed


## Logout to character select: the character is saved and leaves the game; the connection stays with the login
## server, which takes the session's next requests (the world list, the character list) with no new login.
func _logout(session: ClientSession) -> void:
	if session.character == null:
		return
	leave_game(session)
	session.send_to_client(LoginPackets.go_to_select(RELOGIN_TOKEN, session.world, session.channel))


## Disconnects [param session]: its character is saved and leaves its field.
func disconnect_client(session: ClientSession) -> void:
	leave_game(session)


## Sends the character to map [param map_id] (at [param portal_name], the spawn point when empty); the client
## loads it and enters it with ENTER_FIELD, which the server accepts only for this map.
func set_field(
	session: ClientSession,
	map_id: int,
	portal_name: String = "",
	portal_id: int = -1,
	at: Variant = null,
) -> void:
	session.pending_map_id = map_id
	session.character.chair_id = 0
	session.character.seat_id = -1
	session.send_to_client(TransferPackets.set_field(map_id, portal_name, portal_id, at))


## Runs the fields with someone in them; an empty field stops (its timers are absolute, so it catches up when
## someone returns) and is unloaded after [constant EMPTY_FIELD_KEEP_MS] (Phase 3 audit HLT-03).
func _tick_fields() -> void:
	for map_id: int in fields.keys():
		var field: ServerField = fields[map_id]
		if not field.sessions.is_empty():
			_empty_since_ms.erase(map_id)
			field.tick(now_ms)
			continue
		var since: int = _empty_since_ms.get_or_add(map_id, now_ms)
		if now_ms - since >= EMPTY_FIELD_KEEP_MS:
			spawn_timers[map_id] = field.get_spawn_timers()
			fields.erase(map_id)
			_empty_since_ms.erase(map_id)


## A free copy of the instanced map based at [param base_map_id] (decomp/spec/field.md "Ships and instanced maps"
## 1): the first id base + term · i nobody is in or on the way to, reset (an empty one still loaded is dropped, so
## entering rebuilds it); 0 when every copy is taken or the map isn't instanced.
func allocate_instance(base_map_id: int) -> int:
	var generator: FieldGeneratorData = Assets.field_generator()
	var entry: Dictionary = generator.get_entry(base_map_id) if generator != null else { }
	if entry.is_empty():
		return 0
	var taken: Dictionary[int, bool] = { }
	for session: ClientSession in sessions:
		taken[session.pending_map_id] = true
		if session.field != null:
			taken[session.field.map_id] = true
	for index: int in int(entry["count"]):
		var map_id: int = int(entry["base"]) + maxi(int(entry["term"]), 1) * index
		if taken.has(map_id):
			continue
		fields.erase(map_id)
		_empty_since_ms.erase(map_id)
		return map_id
	return 0


## Every online session of the world (this channel's alone without one).
func get_world_sessions() -> Array[ClientSession]:
	return world.get_all_sessions() if world != null else sessions


## The world's housing registry (this channel's own without a world).
func get_housing() -> ServerHousing:
	var housing: ServerHousing = world.housing if world != null else _own_housing
	if housing == null:
		_own_housing = ServerHousing.new()
		housing = _own_housing
	if housing.store == null and store != null:
		housing.store = store
		housing.world_id = world.id if world != null else 0
	return housing


## The Return Scroll to My Home in Use slot [param slot] (housing.md 3): into the account's house; refused without
## one (6), on a house map or a map that blocks scrolls (19), and while the item's cooldown runs (15).
func _use_home_scroll(session: ClientSession, slot: int) -> void:
	var character: ServerCharacter = session.character
	var housing: ServerHousing = get_housing()
	var owner: int = ServerHousing.get_owner_key(session)
	var item: ItemData = Assets.item(HOME_SCROLL)
	var info: MapInfoData = session.field.data.info if session.field != null else null
	var code: int = Housing.RESULT_OK
	if housing.get_house(owner).is_empty():
		code = Housing.RESULT_NO_HOUSE
	elif (
		session.field.house_owner != 0 or (info != null and info.field_limit & MapInfoData.FieldLimit.NO_RETURN_SCROLL)
	):
		code = 19
	elif character.cooldowns.has(HOME_SCROLL):
		code = 15
	elif int(character.inventory.tabs[ItemData.Tab.USE].get(slot, [0])[0]) != HOME_SCROLL:
		code = 1
	if code != Housing.RESULT_OK:
		session.send_to_client(HousingPackets.housing_event(Housing.EVENT_RESULT, { "code": code }))
		unlock(session)
		return
	consume(session, ItemData.Tab.USE, slot)
	var seconds: int = int(item.info.get("useCooldown", 0)) if item != null else 0
	if seconds > 0:
		character.cooldowns[HOME_SCROLL] = now_ms + seconds * 1000
		session.send_to_client(InventoryPackets.item_cooldown(HOME_SCROLL, false, seconds * 1000))
	unlock(session)
	housing.visit(self, session, owner, "")


## The field of map [param map_id], loaded on first use.
func get_field(map_id: int) -> ServerField:
	if not fields.has(map_id):
		fields[map_id] = ServerField.new(self, map_id)
	return fields[map_id]


## Advances the server by [param elapsed_ms]: handles what the clients sent, then runs every field.
func tick(elapsed_ms: int) -> void:
	now_ms += elapsed_ms
	party_quests.tick()
	for session: ClientSession in sessions.duplicate():
		var messages: Array[Dictionary] = session.take_from_client()
		while not messages.is_empty() and session.character != null and session.channel == channel_id:
			# Every handler sees the totals of what is worn, learned and buffed now (Phase 4 audit P4-01).
			session.character.refresh_stats()
			_handle(session, messages.pop_front())
		# A logout leaves the rest for the login server, a channel change for the new channel.
		for message: Dictionary in messages:
			session.send_to_server(message)
	_tick_fields()
	_end_cooldowns()
	for session: ClientSession in sessions:
		ServerBuffs.tick(self, session)
		ServerPets.tick(self, session)
		ServerCashShop.tick(self, session)
	_end_time_limits()
	if store != null and now_ms >= _next_autosave_ms:
		_next_autosave_ms = now_ms + AUTOSAVE_MS
		for session: ClientSession in sessions:
			save_character(session)


## A sit request (field.md "Seats and chairs" 4, 6): a seat of the map, or a chair the character holds; anything
## else (or neither) stands the character up.
func _sit(session: ClientSession, seat_id: int, chair_id: int) -> void:
	var seated: bool = false
	if seat_id >= 0 and session.field != null:
		seated = seat_id < session.field.data.seats.size()
		chair_id = 0
	elif chair_id > 0 and ItemData.is_chair(chair_id):
		for entry: Variant in session.character.inventory.tabs.get(ItemData.Tab.SETUP, { }).values():
			if int((entry as Array)[0]) == chair_id:
				seated = true
		seat_id = -1
	if not seated:
		seat_id = -1
		chair_id = 0
	# The others see the character sit down and stand up, and its chair.
	var changed: bool = chair_id != session.character.chair_id or seat_id != session.character.seat_id
	if changed and session.field != null:
		session.field.broadcast_others(session, UserPackets.user_chair(session.character.id, seat_id, chair_id))
	session.character.seat_id = seat_id
	session.character.chair_id = chair_id
	session.send_to_client(CharacterPackets.sit_result(seat_id, chair_id))


## The clocks of the map [param session] just entered (field.md "Clocks"): a timeLimit map gets a type-2 timer
## (the client never reads timeLimit); a map with a time-of-day clock gets the time (type 1).
func _start_clocks(session: ClientSession) -> void:
	var data: MapData = session.field.data
	var limit: int = int(data.info.properties.get("timeLimit", 0)) if data.info != null else 0
	session.time_limit_end_ms = now_ms + limit * 1000 if limit > 0 else 0
	if limit > 0:
		session.send_to_client(ClockPackets.clock_timer(limit))
	if data.clock.has_area():
		var time: Dictionary = Time.get_time_dict_from_system()
		session.send_to_client(ClockPackets.clock_time_of_day(time["hour"], time["minute"], time["second"]))


## Sends whoever's time limit ran out to the map's forced return (else its return map); the timer goes with the
## map change (the client does nothing at 0).
func _end_time_limits() -> void:
	for session: ClientSession in sessions:
		if session.time_limit_end_ms <= 0 or now_ms < session.time_limit_end_ms or session.field == null:
			continue
		session.time_limit_end_ms = 0
		var info: MapInfoData = session.field.data.info
		var target: int = info.forced_return if info.forced_return != NO_RETURN_MAP else info.return_map
		if target != NO_RETURN_MAP:
			set_field(session, target)


## Ends the item cooldowns whose time is up; the client never clears one itself (decomp/spec/items.md 6).
func _end_cooldowns() -> void:
	for session: ClientSession in sessions:
		var cooldowns: Dictionary[int, int] = session.character.cooldowns
		for item_id: int in cooldowns.keys():
			if now_ms >= cooldowns[item_id]:
				cooldowns.erase(item_id)
				session.send_to_client(InventoryPackets.item_cooldown(item_id, true))


## An item use (decomp/spec/items.md "Using items"): the slot must hold the item, the character be alive and
## level enough, and the item (or its group) off cooldown. One is used up, its HP / MP recovery applied (flat
## "hp" / "mp" plus "hpR" / "mpR" percent of the maximum, raised by Improved HP / MP Recovery's "y" percent,
## capped; decomp/notes/research_passes/items_use_followup.md 6: the client never computes it, and whether the
## passive raises the total or only the flat part isn't known, so the total), and its cooldown started. Every
## answer clears the client's pending request. Buff items ("time" with stat keys) set their temporary stats
## (ServerBuffs.use_item), morph items too (the Morph stat, items.md "Special consumables" 1).
## [param from_pet]: the pet's pouch, which skips the item's own cooldown (pets.md "HP / MP pouch" 6).
func _use_item(session: ClientSession, message: Dictionary, from_pet: bool = false) -> void:
	var character: ServerCharacter = session.character
	var slot: int = int(message.get("slot", 0))
	var item_id: int = int(message.get("item_id", 0))
	var slots: Dictionary = character.inventory.tabs[ItemData.Tab.USE]
	var item: ItemData = Assets.item(item_id)
	if item_id == HOME_SCROLL:
		_use_home_scroll(session, slot)
		return
	var refused: bool = (
		item == null or not slots.has(slot) or int(slots[slot][0]) != item_id or character.stats.hp <= 0
		or character.stats.level < int(item.info.get("reqLevel", 0))
		or (not from_pet and character.cooldowns.has(_get_cooldown_group(item)))
		or (
			item.restores_hp_or_mp() and session.field != null and session.field.data.info != null
			and session.field.data.info.field_limit & MapInfoData.FieldLimit.NO_POTIONS
		)
		or not (
			item.spec.has("hp") or item.spec.has("mp") or item.spec.has("hpR") or item.spec.has("mpR")
			or not TemporaryStats.get_item_values(item).is_empty() or item.spec.has("exp")
			or item.spec.has("moveTo") or not item.summons.is_empty() or Beauty.is_cosmetic(item)
		)
		or character.stats.level > int(item.info.get("maxLevel", character.stats.level))
	)
	var scroll_target: int = 0
	if not refused and item.spec.has("moveTo"):
		var info: MapInfoData = session.field.data.info if session.field != null else null
		var checked: Array = ItemData.get_scroll_target(
			item,
			session.field.map_id if session.field != null else 0,
			info,
		)
		scroll_target = int(checked[0])
		refused = not str(checked[1]).is_empty()
	# The client's own refusals re-checked (Phase 3 audit SHP-06): no sack on a field-limit bit 2 map, no morph item
	# while already transformed.
	if (
		not refused and not item.summons.is_empty() and session.field != null and session.field.data.info != null
		and session.field.data.info.field_limit & MapInfoData.FieldLimit.NO_SUMMON_SACK
	):
		refused = true
	if not refused and ItemData.is_morph_item(item) and character.stats.temporary.has_stat(TemporaryStats.MORPH):
		refused = true
	# A cosmetic coupon of the wrong gender or the same style (items.md "Beauty" 4).
	var cosmetic_look: Dictionary = (
		ServerBeauty.get_cosmetic_look(character, item)
		if (not refused and Beauty.is_cosmetic(item))
		else { }
	)
	if not refused and Beauty.is_cosmetic(item) and cosmetic_look.is_empty():
		refused = true
	# A profession kit while its stat runs (the client refuses it too: items.md).
	if not refused and TemporaryStats.KIT_STATS.has(item_id) and character.stats.temporary.has_stat(
			TemporaryStats.KIT_STATS[item_id]
		):
		refused = true
	if refused:
		unlock(session)
		return
	consume(session, ItemData.Tab.USE, slot)
	var stats: CharacterStats = character.stats
	var max_hp: int = character.get_max_hp()
	var max_mp: int = character.get_max_mp()
	stats.hp = mini(stats.hp + _get_recovery(stats, item, "hp", max_hp, HP_RECOVERY_SKILL), max_hp)
	stats.mp = mini(stats.mp + _get_recovery(stats, item, "mp", max_mp, MP_RECOVERY_SKILL), max_mp)
	if not TemporaryStats.get_item_values(item).is_empty():
		ServerBuffs.use_item(self, session, item)
	if not cosmetic_look.is_empty():
		ServerBeauty.set_appearance(session, cosmetic_look)
	if scroll_target != 0:
		# A return scroll: to the target's start (no portal named), which also frees the client.
		set_field(session, scroll_target)
		return
	if not item.summons.is_empty() and session.field != null:
		session.field.summon_from_sack(character, item)
	var changed: Array[String] = ["hp", "mp"]
	var book_exp: int = int(item.spec.get("exp", 0))
	if book_exp > 0:
		changed.append_array(character.gain_exp(book_exp, exp_table))
		session.send_to_client(MessagePackets.inc_exp(book_exp, true))
	session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(changed), true))
	var seconds: int = int(item.info.get("useCooldown", 0))
	if seconds > 0:
		var group: int = _get_cooldown_group(item)
		character.cooldowns[group] = now_ms + seconds * 1000
		session.send_to_client(InventoryPackets.item_cooldown(group, false, seconds * 1000))


## Keeps the pet's HP (kind 0) or MP (1) potion: a Use-tab item that restores HP or MP, or 0 to clear it.
func _set_pet_potion(session: ClientSession, kind: int, item_id: int) -> void:
	if kind < 0 or kind > 1:
		return
	if item_id != 0:
		var item: ItemData = Assets.item(item_id)
		if item == null or not item.fits_pet_potion(kind == 1):
			return
	session.character.key_settings.pet_potions[kind] = item_id


## The pet's HP / MP pouch (pets.md "HP / MP pouch"): a summoned pet with the matching flag uses the potion as an
## ordinary item use.
func use_pet_potion(session: ClientSession, message: Dictionary) -> void:
	var pet: Dictionary = ServerPets.get_pet(session.character)
	var skill: int = int(pet.get("skill", 0))
	if pet.is_empty() or not skill & (Pets.SKILL_CONSUME_HP | Pets.SKILL_CONSUME_MP):
		unlock(session)
		return
	_use_item(session, message, true)


## What [param item] restores of [param stat] ("hp" or "mp"): its flat amount plus its percent ("hpR") of
## [param maximum], raised by [param skill_id]'s "y" percent when the character has it.
static func _get_recovery(stats: CharacterStats, item: ItemData, stat: String, maximum: int, skill_id: int) -> int:
	@warning_ignore("integer_division")
	var amount: int = int(item.spec.get(stat, 0)) + maximum * int(item.spec.get(stat + "R", 0)) / 100
	var level: int = int(stats.skills.get(skill_id, 0))
	var skill: SkillData = Assets.skill(skill_id) if level > 0 else null
	if skill != null:
		@warning_ignore("integer_division")
		amount = amount * (100 + skill.get_value(level, "y")) / 100
	return amount


## The character died (HP reached 0): it loses EXP (cw-systems.md §7: floor(EXP to the next level × (5 + 20 / base
## LUK) / 100), never below 0) unless the map is a town or has field-limit bit 19, or it carries a Safety Charm (one
## is used up and the revive will restore it fully); then the revive dialog opens. Reviving on the spot needs a
## temporary stat the clone doesn't have yet, so it isn't offered. Every buff ends (skill cooldowns stay).
func _on_death(session: ClientSession) -> void:
	var character: ServerCharacter = session.character
	# Death ends a trade (social.md "Trade" 11).
	trades.cancel(session, TradePackets.RESULT_CANCELED)
	var stats: CharacterStats = character.stats
	var info: MapInfoData = session.field.data.info if session.field != null else null
	var protected: bool = info != null and (info.town or info.field_limit & MapInfoData.FieldLimit.NO_EXP_LOSS != 0)
	# No charm is used where no EXP would be lost (fixed live on Aug 7; cw-systems.md 7).
	character.charm_used = not protected and _use_safety_charm(session)
	if character.charm_used:
		session.send_to_client(CharacterPackets.safety_charm_used(SAFETY_CHARM))
	elif not protected and exp_table != null:
		var needed: int = exp_table.get_exp_to_next(stats.level)
		var lost: int = mini(int(floorf(needed * (5.0 + 20.0 / maxi(stats.luck, 1)) / 100.0)), stats.experience)
		stats.experience -= lost
		session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(["experience"])))
		if lost > 0:
			session.send_to_client(CharacterPackets.exp_changed(-lost))
	ServerBuffs.reset_all(session)
	session.send_to_client(CharacterPackets.death_dialog(false))


## Uses up a Safety Charm from the Cash tab, if there is one.
func _use_safety_charm(session: ClientSession) -> bool:
	var slots: Dictionary = session.character.inventory.tabs[ItemData.Tab.CASH]
	for slot: int in slots:
		if int(slots[slot][0]) == SAFETY_CHARM:
			consume(session, ItemData.Tab.CASH, slot)
			return true
	return false


## Revive in town: the dead character goes to the map's return map (the map itself for towns) with
## [constant REVIVE_HP] HP, or full HP and MP after a Safety Charm (the client restores nothing itself).
func _revive_in_town(session: ClientSession) -> void:
	var character: ServerCharacter = session.character
	var stats: CharacterStats = character.stats
	if stats.hp > 0 or session.field == null:
		return
	var info: MapInfoData = session.field.data.info
	var target: int = info.return_map if info != null and info.return_map != NO_RETURN_MAP else session.field.map_id
	# A copy of an instanced map with "genReturnMap" returns to return map + its own instance number (field.md "Ships
	# and instanced maps" 1): a party quest's dead revive in their own run's maps.
	if info != null and info.return_map != NO_RETURN_MAP and int(info.properties.get("genReturnMap", 0)) != 0:
		target += session.field.map_id - Assets.get_map_template(session.field.map_id)
	if character.charm_used:
		stats.hp = character.get_max_hp()
		stats.mp = character.get_max_mp()
	else:
		stats.hp = mini(REVIVE_HP, character.get_max_hp())
	character.charm_used = false
	# HP first: a character still at 0 HP on arrival would die again (decomp death.md 6).
	session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(["hp", "mp"]), true))
	set_field(session, target)


## The chair [param character] sits on's [param key] ("recoveryHP" / "recoveryMP"), 0 off a chair.
static func _get_chair_recovery(character: ServerCharacter, key: String) -> int:
	var chair: ItemData = Assets.item(character.chair_id) if character.chair_id != 0 else null
	return int(chair.info.get(key, 0)) if chair != null else 0


## A regeneration request: alive, below the maximum and not too soon after the last one, the character gets its
## HP or MP back by the regen amounts (× the map's "recovery", plus a chair's recoveryHP for HP), answered with a stat
## change. HP also sends the heal number; MP shows none. The two are independent: each request is answered on its
## own, whatever the other pool is at.
func _regenerate(session: ClientSession, hp: bool) -> void:
	var character: ServerCharacter = session.character
	var stats: CharacterStats = character.stats
	var last: int = character.last_hp_regen_ms if hp else character.last_mp_regen_ms
	if stats.hp <= 0 or now_ms - last < REGEN_MIN_GAP_MS:
		return
	var rate: float = 1.0
	if session.field != null and session.field.data.info != null:
		rate = float(session.field.data.info.properties.get("recovery", 1.0))
	if hp:
		if stats.hp >= character.get_max_hp():
			return
		character.last_hp_regen_ms = now_ms
		var before: int = stats.hp
		# A chair's recoveryHP adds to the tick while sitting on it (characters.md "Not settled"; Phase 3 audit LIF-06).
		var chair_hp: int = _get_chair_recovery(character, "recoveryHP")
		stats.hp = mini(stats.hp + int(HP_REGEN_AMOUNT * rate) + chair_hp, character.get_max_hp())
		session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(["hp"])))
		# Live CW shows the healed amount as a blue number over the character.
		session.send_to_client(UserEffectPackets.user_effect_heal(stats.hp - before))
		return
	if stats.mp >= character.get_max_mp():
		return
	character.last_mp_regen_ms = now_ms
	var amount: int = MP_REGEN_AMOUNT
	var level: int = int(stats.skills.get(MP_RECOVERY_SKILL, 0))
	var skill: SkillData = Assets.skill(MP_RECOVERY_SKILL) if level > 0 else null
	if skill != null:
		@warning_ignore("integer_division")
		amount += character.get_max_mp() * skill.get_value(level, "x") / 100
	stats.mp = mini(
		stats.mp + int(amount * rate) + _get_chair_recovery(character, "recoveryMP"),
		character.get_max_mp(),
	)
	session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(["mp"])))


## Gathers or sorts one tab (decomp/spec/items.md 11; refused while dead) and sends every changed slot back as one
## exclusive inventory operation, which also frees the client's request.
func _arrange_items(session: ClientSession, tab: int, sorted: bool) -> void:
	var character: ServerCharacter = session.character
	var changed: Dictionary = { }
	if character.stats.hp > 0 and character.inventory.tabs.has(tab):
		changed = character.inventory.arrange(
			tab,
			sorted,
			func(item_id: int) -> int:
				var item: ItemData = Assets.item(item_id)
				return item.get_slot_max() if item != null else ItemData.DEFAULT_SLOT_MAX,
		)
	session.send_to_client(InventoryPackets.inventory_operation(tab, changed, true))


## An AP request: spent if the character is alive and [method CharacterGrowth.spend_ap] allows it; always answered
## with an exclusive stat change (the client's request stays pending until then).
func _spend_ap(session: ClientSession, stat: String, amount: int) -> void:
	var character: ServerCharacter = session.character
	var keys: Array[String] = ["ap"]
	if character.stats.hp > 0 and CharacterGrowth.spend_ap(character.stats, stat, amount, random):
		keys.append(stat)
	session.send_to_client(CharacterPackets.stat_changed(character.get_stat_values(keys), true))


## Applies key binding changes to [param preset] (scan code → [type, id]; type 0 unbinds). Keys the client can't
## bind (and the right-hand aliases) are ignored.
func _change_key_map(session: ClientSession, preset: int, changes: Dictionary) -> void:
	var pad: bool = preset == KeySettingsData.CONTROLLER_PRESET
	if (preset < 0 or preset >= KeySettingsData.PRESETS) and not pad:
		return
	var settings: KeySettingsData = session.character.key_settings
	var bindings: Dictionary[int, Array] = settings.controller.bindings if pad else settings.presets[preset].bindings
	for key: Variant in changes:
		# A malformed change (not a code → [type, id] pair) is ignored.
		if not key is int or not changes[key] is Array or (changes[key] as Array).size() < 2:
			continue
		var scan: int = key
		# The controller map takes pad codes (the left stick and the stick clicks aren't bindable).
		if pad and (scan < 0 or scan >= KeySettingsData.CONTROLLER_CODES):
			continue
		if not pad and (not ScanCodes.KEYS.has(scan) or KeyMapData.SHARED_KEYS.has(scan)):
			continue
		var binding: Array = changes[scan]
		if int(binding[0]) == KeyMapData.Type.NONE:
			bindings.erase(scan)
		else:
			bindings[scan] = [int(binding[0]), int(binding[1])]


## An SP request: spent if the character is alive and [method CharacterGrowth.spend_sp] allows it; the SP goes
## back as a stat change and the skill's level as an exclusive skill change (always sent, so the client's request
## clears).
func _spend_sp(session: ClientSession, skill_id: int, count: int) -> void:
	var stats: CharacterStats = session.character.stats
	if stats.hp > 0 and CharacterGrowth.spend_sp(stats, Assets.skill(skill_id), count):
		session.send_to_client(CharacterPackets.stat_changed(session.character.get_stat_values(["sp"])))
		session.send_to_client(SkillPackets.skill_changed({ skill_id: int(stats.skills[skill_id]) }, true))
	else:
		session.send_to_client(SkillPackets.skill_changed({ }, true))


static func _is_int(value: Variant) -> bool:
	return value is int


## The id an item's cooldown is kept under: its shared group, or itself.
static func _get_cooldown_group(item: ItemData) -> int:
	return int(item.info.get("useCooldownSharedItemID", item.id))


## A client entering the map the server sent it to (or, on its first stage, the map it starts in): the character
## leaves its old field for the new one and gets the map's clocks; the first stage also gets the whole character,
## its key settings, buffs and quests; every entry resends its stats, inventory, pet and house state.
func _enter_field(session: ClientSession, message: Dictionary) -> void:
	var first_stage: bool = session.field == null
	var map_id: int = int(message.get("map_id", -1))
	# After the first stage a client only enters the map the server sent it to.
	if map_id < 0 or (not first_stage and map_id != session.pending_map_id):
		return
	# A loaded character starts in the map it was saved in: the client is sent there first.
	var saved_map: int = session.character.map_id
	if first_stage and saved_map > 0 and saved_map != map_id and Assets.has_map(saved_map):
		set_field(session, saved_map)
		return
	session.pending_map_id = -1
	# A map change ends any conversation, shop, storage or craft (their windows are gone on the client).
	leave_field(session)
	# Where the character appears, for the others in the map.
	var at: Dictionary = message.get("at", { }) if message.get("at") is Dictionary else { }
	if not at.is_empty():
		session.character.x = int(at.get("x", 0))
		session.character.y = int(at.get("y", 0))
		session.character.action = int(at.get("action", 0))
		session.character.foothold = int(at.get("foothold", 0))
	get_field(map_id).add_session(session)
	session.character.map_id = map_id
	_start_clocks(session)
	# The first stage brings the whole character (a loaded one replaces what the client started with).
	if first_stage:
		session.send_to_client(
			LoginPackets.character_data(session.character.stats.to_data(), session.character.appearance, channel_id)
		)
		# The channel window's list (a client from the login screen keeps the login's).
		if world != null:
			session.send_to_client(LoginPackets.world_list(world.get_world_list(), world.id))
	session.send_to_client(
		CharacterPackets.stat_changed(
			session
			.character
			.get_stat_values(["level", "job", "experience", "meso", "hp", "mp", "max_hp", "max_mp", "ap", "sp"])
		)
	)
	# Like CW, the key settings come once, with the first stage (not again on every map change).
	if first_stage:
		session.send_to_client(KeyMapPackets.key_map(session.character.key_settings.copy()))
	# The daily report count and the open byte (social.md "Report" 7; when live sends them is M).
	reports.send_state(session)
	# The account's trade restriction while one runs (items.md "Dropping an item on the field").
	if first_stage:
		ServerTrades.send_restriction(session)
	# Whether the dev tools are open to it, and its switches.
	ServerDevTools.send_state(session)
	# The welcome line, on login only: not after a channel change or the Cash Shop (a live capture,
	# 2026-10-29_20-47-22).
	if session.welcome_pending:
		session.welcome_pending = false
		session.send_to_client(ChatPackets.chat_line(WELCOME_LINE, ChatType.YELLOW))
	# A GM's scrolling notice, on login.
	if first_stage and world != null and not world.ticker.is_empty():
		session.send_to_client(ChatPackets.notice_ticker(world.ticker))
	# Every tab, worn equipment included (the clone has no character-data packet yet), and the tabs' sizes.
	session.send_to_client(InventoryPackets.inventory_slots(session.character.inventory.slot_counts))
	for tab: int in session.character.inventory.tabs:
		session.send_to_client(
			InventoryPackets.inventory_operation(
				tab,
				session.character.inventory.tabs[tab].duplicate(true),
				false,
				true,
			)
		)
	# The saved effect item comes back while its item is held; Portable Storage's cooldown shows.
	ServerEffectItems.restore(session)
	var storage_wait: int = session.character.portable_storage_ready - int(Time.get_unix_time_from_system() * 1000.0)
	if storage_wait > 0:
		session.send_to_client(InventoryPackets.item_cooldown(StorageRules.PORTABLE_STORAGE, false, storage_wait))
	# A house: its info, layout and furniture state (housing.md 5).
	get_housing().on_enter(session)
	get_housing().send_home_town(session)
	# The pet comes along: the owner's client makes it again by the character.
	var pet: Dictionary = ServerPets.get_pet(session.character)
	if not pet.is_empty() and Pets.is_dead(pet):
		session.character.pet_slot = 0
	elif not pet.is_empty():
		var shown: Dictionary = ServerPets.get_remote_info(session.character)
		shown.merge(
			{
				"character_id": session.character.id,
				"slot": session.character.pet_slot,
				"first": false,
				"pet": pet.duplicate(),
			}
		)
		session.send_to_client(PetPackets.pet_event(Pets.Event.SHOWN, shown))
	# Buffs carry over ordinary map changes; only the first stage after connecting gets the whole set.
	if first_stage:
		ServerBuffs.send_all(self, session)
		ServerQuests.send_all(session)
		ServerBeautyAlbum.send(session)
	# Everything about the map and the character is out: the client's fade-in can start.
	session.send_to_client(TransferPackets.field_ready())


func _handle(session: ClientSession, message: Dictionary) -> void:
	var op: int = int(message.get("op", -1))
	match op:
		Packet.PARTY_REQUEST:
			if world != null:
				world.parties.handle_request(session, message)
		Packet.PARTY_REPLY:
			if world != null:
				world.parties.handle_reply(session, message)
		Packet.MEGAPHONE:
			ServerMegaphones.use(self, session, message)
		Packet.WEATHER_USE:
			ServerWeather.use(self, session, message)
		Packet.STAT_RESET:
			ServerStatReset.use(session, message)
		Packet.SCRIPT_ITEM:
			ServerScriptItems.use(self, session, message)
		Packet.EFFECT_ITEM_USE:
			ServerEffectItems.use(session, message)
		Packet.EFFECT_OPTIONS_CHANGE:
			ServerEffectOptions.change(session, message)
		Packet.PORTABLE_STORAGE:
			ServerStorage.open_portable(session, int(message.get("slot", 0)))
		Packet.WHISPER:
			ServerWhispers.whisper(world, session, message)
		Packet.WHISPER_BLOCK:
			ServerWhispers.block(world, session, message)
		Packet.FIND:
			ServerWhispers.find(world, session, message)
		Packet.GROUP_CHAT:
			if world != null and int(message.get("kind", -1)) == ChatPackets.GROUP_PARTY:
				world.parties.relay_chat(session, message)
			elif world != null and int(message.get("kind", -1)) == ChatPackets.GROUP_BUDDY:
				world.buddies.relay_chat(session, message)
		Packet.CHARACTER_INFO_REQUEST:
			ServerFame.request_info(self, session, message)
		Packet.FAME:
			ServerFame.give(session, message)
		Packet.BUDDY_REQUEST:
			if world != null:
				world.buddies.handle(session, message)
		Packet.MAPLE_CHAT:
			if world != null:
				world.maple_chat.handle(session, message)
		Packet.TRADE:
			trades.handle(session, message)
		Packet.MINI_ROOM:
			mini_rooms.handle(session, message)
		Packet.PLAYER_SHOP:
			player_shops.handle(session, message)
		Packet.MAIL:
			ServerMail.handle(self, session, message)
		Packet.CRAFT:
			ServerCrafting.handle(self, session, message)
		Packet.BEAUTY_ALBUM:
			ServerBeautyAlbum.handle(self, session, message)
		Packet.HOUSING:
			get_housing().handle(self, session, message)
		Packet.CASH_SHOP:
			ServerCashShop.handle(self, session, message)
		Packet.PET:
			if int(message.get("action", -1)) == Pets.Action.POTION:
				use_pet_potion(session, message)
			else:
				ServerPets.handle(self, session, message)
		Packet.CHANGE_CHANNEL:
			if world != null:
				world.change_channel(session, int(message.get("channel", -1)))
			else:
				session.send_to_client(ChannelPackets.channel_change_refused(ChannelPackets.REFUSED))
		Packet.LOGOUT:
			_logout(session)
		Packet.DEBUG_SPAWN_MOB:
			# A debug scene's extra mobs (debug builds only).
			var template_id: int = int(message.get("template_id", 0))
			if OS.is_debug_build() and session.field != null and template_id > 0:
				var field: ServerField = session.field
				field.spawn_mob(
					template_id,
					int(message.get("x", 0)),
					int(message.get("y", 0)),
					field.space.get_foothold(int(message.get("foothold_id", 0))),
					false,
					-1,
				)
		Packet.ENTER_FIELD:
			_enter_field(session, message)
		Packet.USER_MOVE:
			if session.field != null:
				session.field.handle_user_move(session, message)
		Packet.EMOTION:
			var expression: int = int(message.get("expression", 0))
			if session.field != null and expression > 0 and expression <= UserPackets.MAX_EXPRESSION:
				session.field.broadcast_others(
					session,
					UserPackets.user_emotion(session.character.id, expression, int(message.get("duration_ms", -1))),
				)
		Packet.TELEPORT_REPORT:
			# Both portals must be in the map; the target becomes the character's position.
			var from: String = str(message.get("from", ""))
			var to: String = str(message.get("to", ""))
			if session.field != null and session.field.has_portal(from) and session.field.has_portal(to):
				session.character.x = int(message.get("to_x", session.character.x))
				session.character.y = int(message.get("to_y", session.character.y))
		Packet.SHIP_REQUEST:
			if session.field != null and not session.field.data.ship.is_empty():
				var docked: bool = session.field.is_ship_docked()
				session.field.ship_docked = docked
				session.send_to_client(ShipPackets.ship_state(ShipPackets.DOCKED if docked else ShipPackets.AWAY))
		Packet.SIT:
			_sit(session, int(message.get("seat_id", -1)), int(message.get("chair_id", 0)))
		Packet.REACTOR_HIT:
			if session.field != null:
				session.field.handle_reactor_hit(session, message)
		Packet.MOB_MOVE:
			if session.field != null:
				session.field.handle_mob_move(session, message)
		Packet.MOB_HIT_BY_MOB:
			if session.field != null:
				session.field.handle_mob_hit_by_mob(session, message)
		Packet.MELEE_ATTACK, Packet.SHOOT_ATTACK, Packet.MAGIC_ATTACK:
			if session.field != null:
				session.field.handle_attack(session, message)
		Packet.REPORT:
			reports.handle(session, message)
		Packet.DEV:
			ServerDevTools.handle(self, session, message)
		Packet.COMMAND:
			ServerCommands.run(self, session, str(message.get("line", "")))
		Packet.USER_HIT:
			# The others see the hit, its miss or guard (remote-players.md 21).
			if session.field != null:
				session.field.broadcast_others(session, UserPackets.user_hurt(session.character.id, message))
			var result: int = int(message.get("result", CombatPackets.HIT_RESULT_HIT))
			if result != CombatPackets.HIT_RESULT_HIT:
				if result == CombatPackets.HIT_RESULT_MISS:
					ServerPassives.on_avoid(self, session)
				return
			session.character.last_active_ms = now_ms
			# A hit closes a player shop: the owner's shop closes, a visitor is put out of it (live, 2026-10-26), with
			# the "attacked" leave reason (social.md "Player shops" 10).
			player_shops.on_hit(session)
			var alive: bool = session.character.stats.hp > 0
			var changed: Array[String] = session.character.take_damage(int(message.get("damage", 0)))
			session.send_to_client(CharacterPackets.stat_changed(session.character.get_stat_values(changed)))
			if alive and session.character.stats.hp <= 0:
				_on_death(session)
			elif session.field != null:
				session.field.apply_attack_disease(
					session,
					int(message.get("mob_id", 0)),
					int(message.get("attack", -1)),
				)
			if session.field != null and int(message.get("reflect", 0)) > 0:
				session.field.apply_reflect(session, message)
		Packet.TRANSFER_FIELD:
			if int(message.get("target", TransferPackets.BY_PORTAL)) == TransferPackets.REVIVE:
				_revive_in_town(session)
			else:
				ServerPortals.transfer(self, session, message)
		Packet.SCRIPT_PORTAL:
			ServerPortals.run_script(self, session, message)
		Packet.DROP_PICKUP:
			if session.field != null:
				session.field.handle_pickup(session, message)
			else:
				unlock(session)
		Packet.ITEM_MOVE:
			if session.field != null:
				session.field.handle_item_move(session, message)
		Packet.SCROLL:
			if session.field != null:
				ServerScrolls.use(session.field, session, message)
		Packet.USE_ITEM:
			_use_item(session, message)
		Packet.HP_REGEN, Packet.MP_REGEN:
			_regenerate(session, op == Packet.HP_REGEN)
		Packet.GATHER_ITEMS, Packet.SORT_ITEMS:
			_arrange_items(session, int(message.get("tab", -1)), op == Packet.SORT_ITEMS)
		Packet.MESO_DROP:
			if session.field != null:
				session.field.handle_meso_drop(session, message)
		Packet.CHAT:
			if session.field != null:
				session.field.handle_chat(session, message)
		Packet.ABILITY_UP:
			_spend_ap(session, str(message.get("stat", "")), int(message.get("amount", 0)))
		Packet.CHANGE_KEY_MAP:
			var changes: Variant = message.get("changes")
			if changes is Dictionary:
				_change_key_map(session, int(message.get("preset", -1)), changes)
		Packet.SELECT_KEY_PRESET:
			var preset: int = int(message.get("preset", -1))
			if preset >= 0 and preset < KeySettingsData.PRESETS:
				session.character.key_settings.active = preset
				session.send_to_client(KeyMapPackets.key_preset(preset))
		Packet.SET_PET_POTION:
			_set_pet_potion(session, int(message.get("kind", -1)), int(message.get("item_id", 0)))
		Packet.CHANGE_QUICK_SLOT_KEYS:
			var keys: Variant = message.get("keys")
			if (
				keys is Array and (keys as Array).size() == KeyMapData.CLASSIC_QUICK_SLOTS.size()
				and (keys as Array).all(_is_int)
			):
				session.character.key_settings.quick_slot_keys.assign(keys)
		Packet.NPC_TALK:
			ServerNpcs.talk(self, session, message)
		Packet.NPC_DIALOG_REPLY:
			ServerNpcs.reply(session, message)
		Packet.SHOP_REQUEST:
			ServerShops.handle(session, message)
		Packet.QUEST_ACTION:
			ServerQuests.handle(self, session, message)
		Packet.STORAGE_REQUEST:
			ServerStorage.handle(session, message)
		Packet.SKILL_USE:
			ServerBuffs.use_skill(self, session, message)
		Packet.SKILL_CANCEL:
			ServerBuffs.cancel(session, int(message.get("skill_id", 0)))
		Packet.BUFF_EXPIRED:
			# The update resets what has expired; the request needs no answer of its own.
			pass
		Packet.SKILL_UP:
			_spend_sp(session, int(message.get("skill_id", 0)), int(message.get("count", 0)))
		_:
			push_warning("The server can't handle message %s." % message)
