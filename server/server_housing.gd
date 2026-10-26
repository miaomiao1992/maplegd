## Player houses on the server (decomp/spec/housing.md): one house per account (the owner key: the account id, or
## −character id without one), bought from the town's estate agent for [constant PRICE] mesos (the user, live) by an
## active citizen of grade 2 or more there. A house is an instance of its town's house map (088000000 Henesys,
## 088001000 Kerning City; 1000 copies from FieldGenerator.img) given to its owner while anyone is in it. Visits go by
## access (Locked: owner only; Password: the 4-character password; Open), the visitor limit, the owner's settings
## (Home Management through the mailbox), likes (one a day per account, never one's own), the neighbor lists, the
## owner's decoration (validated: the placement grid, the floor under functional items, the category limits, the Set
## Up tab's items), seats and toggles, and the house NPCs / training dummy the functional furniture places. One
## registry per world; records are saved through the store ([method CharacterStore.save_house]).
class_name ServerHousing
extends RefCounted

const PRICE: int = 15000
const TOWN_MAPS: Dictionary[int, int] = { Citizenship.HENESYS: 88000000, Citizenship.KERNING: 88001000 }
## The town maps a house's out portal leads to (its map's returnMap).
const VISITOR_LIMIT: int = 10
## The furniture use ranges the server accepts: a seat's (the client's stand-up bounds) and a toggle's (its 44 × 65
## box around the piece, M).
const SEAT_RANGE_SLACK: int = 24
const SEAT_RANGE_Y: int = 42
const TOGGLE_REACH_X: int = 22
const TOGGLE_REACH_Y: int = 65
const MIN_GRADE: int = 2
const ACCESS_LOCKED: int = 0
const ACCESS_PASSWORD: int = 1
const ACCESS_OPEN: int = 2
const PASSWORD_LENGTH: int = 4
const PASSWORD_CHARACTERS: String = "0123456789*"
const NAME_MAX_BYTES: int = 20
## The furniture categories (0 decor 300xxxx, 1 storage 302xxxx, 2 training 304xxxx, 3 crafting 303xxxx): a new
## house's limits (live: 14 decor, no functional slots), raised by the registrar's expansions ([constant EXPANSIONS]),
## at most 120 pieces in all.
const CATEGORY_DECOR: int = 0
const CATEGORY_STORAGE: int = 1
const CATEGORY_TRAINING: int = 2
const CATEGORY_CRAFTING: int = 3
const START_LIMITS: Array[int] = [14, 0, 0, 0]
## Per category: each step's added slots, the most, the mesos and the citizenship grade the first step needs
## ("grade_step" more each further step). Live: decor 16 needs Helpful Stranger (3), storage 1 for 10,000 (its most,
## per meowdb), training 1 needs Recognized Guest (4), crafting 1 for 50,000; the rest assumed.
const EXPANSIONS: Array[Dictionary] = [
	{ "step": 2, "max": 30, "mesos": 0, "grade": 3, "grade_step": 1 },
	{ "step": 1, "max": 1, "mesos": 10000, "grade": 0, "grade_step": 0 },
	{ "step": 1, "max": 1, "mesos": 0, "grade": 4, "grade_step": 0 },
	{ "step": 1, "max": 6, "mesos": 50000, "grade": 0, "grade_step": 0 },
]
const CATEGORY_NAMES: Array[String] = ["furniture", "storage", "training", "crafting station"]
## The registrar who expands a house of each town (Bianca 231, Scarlett 427).
const HOUSE_REGISTRARS: Dictionary[int, int] = { Citizenship.HENESYS: 231, Citizenship.KERNING: 427 }
const MAX_PIECES: int = 120
## Functional items must stand on a floor this close below them.
const FLOOR_SNAP: int = 12
const DUMMY_MOB: int = 910000
const NEIGHBOR_ROWS: int = 20
const LIST_RANDOM: int = 0
const LIST_SOCIAL: int = 1
const LIST_SEARCH: int = 2
const FURNITURE_SEAT: int = 2
const FURNITURE_TOGGLE: int = 3

## Requests ([constant Packet.HOUSING] "action").
const VISIT: int = 1
const NEIGHBORS: int = 2
const LIKE: int = 3
const MANAGE_SAVE: int = 4
const KICK_ALL: int = 5
const DECORATION_SAVE: int = 6
const EDIT_MODE: int = 7
const USE_FURNITURE: int = 8
const RESET_FURNITURE: int = 9
const EXPAND: int = 10
## Events ([constant Packet.HOUSING_EVENT] "action").
const EVENT_RESULT: int = 1
const EVENT_HOUSE_INFO: int = 2
const EVENT_NEIGHBOR_LIST: int = 3
const EVENT_SHOW_NEIGHBORS: int = 4
const EVENT_SHOW_MANAGEMENT: int = 5
const EVENT_LAYOUT: int = 6
const EVENT_EDIT_STATE: int = 7
const EVENT_FURNITURE_STATE: int = 8
## Result codes (housing.md "Results").
const RESULT_OK: int = 0
const RESULT_NOT_ACCEPTING: int = 2
const RESULT_CANNOT_ENTER: int = 3
const RESULT_DEAD: int = 4
const RESULT_FULL: int = 5
const RESULT_NO_HOUSE: int = 6
const RESULT_REMOVE_ITEMS: int = 13
const RESULT_OWN_HOUSE_LIKE: int = 16
const RESULT_LIKED_TODAY: int = 17
const RESULT_HOUSE_GONE: int = 18
const RESULT_ONLY_OWN_HOUSE: int = 20
const RESULT_BAD_NAME: int = 21
const RESULT_BAD_PASSWORD: int = 22
const RESULT_NOT_YOUR_CHARACTER: int = 23
const RESULT_KICKED: int = 24
const RESULT_DECORATE_OWN: int = 25
const RESULT_NOT_PLACEABLE: int = 26
const RESULT_OUTSIDE_AREA: int = 27
const RESULT_CATEGORY_FULL: int = 28
const RESULT_NOT_ON_FLOOR: int = 29
const RESULT_NOT_ENOUGH_ITEMS: int = 30
const RESULT_TOO_MANY: int = 31
const RESULT_SAVED: int = 100

var world: WorldServer
var store: CharacterStore
var world_id: int = 0
## Owner key → house record.
var houses: Dictionary[int, Dictionary] = { }
var _loaded: bool = false


func _init(owner_world: WorldServer = null) -> void:
	world = owner_world


static func get_owner_key(session: ClientSession) -> int:
	return session.account_id if session.account_id > 0 else -session.character.id


## The category of furniture item [param item_id] (−1 when it can't be placed: chairs 301 / 399 and others).
static func get_category(item_id: int) -> int:
	@warning_ignore("integer_division")
	match item_id / 10000:
		300:
			return CATEGORY_DECOR
		302:
			return CATEGORY_STORAGE
		303:
			return CATEGORY_CRAFTING
		304:
			return CATEGORY_TRAINING
	return -1


func load_all() -> void:
	if _loaded:
		return
	_loaded = true
	if store == null:
		return
	for record: Dictionary in store.list_houses(world_id):
		houses[int(record.get("owner", 0))] = record


func get_house(owner: int) -> Dictionary:
	load_all()
	return houses.get(owner, { })


func save(owner: int) -> void:
	if store != null:
		store.save_house(owner, world_id, houses.get(owner, { }))


## Buys a house in [param town] for [param session]'s account (the estate agent's script): false when the account
## owns one, the character isn't an active citizen of grade 2+ there, or lacks the mesos.
func buy(session: ClientSession, town: int) -> bool:
	var owner: int = get_owner_key(session)
	var character: ServerCharacter = session.character
	if (
		not get_house(owner).is_empty() or ServerCitizenship.get_active_town(character) != town
		or int(ServerCitizenship.get_town(character, town)["grade"]) < MIN_GRADE or character.stats.meso < PRICE
	):
		return false
	character.stats.meso -= PRICE
	session.send_to_client(Packet.stat_changed(character.get_stat_values(["meso"])))
	houses[owner] = {
		"owner": owner,
		"town": town,
		"home_name": "%s's House" % character.stats.character_name,
		"resident_id": character.id,
		"resident_name": character.stats.character_name,
		"start": int(GameServer.get_unix_time()),
		"access": ACCESS_OPEN,
		"password": "",
		"pet": 0,
		"likes": 0,
		"liked": { },
		"layout": [],
		"next_serial": 1,
		"limits": START_LIMITS.duplicate(),
		"grade": int(ServerCitizenship.get_town(character, town)["grade"]),
	}
	save(owner)
	return true


## Gives the account's house up (the registrar): false with placed items (code 13) or without a house.
func relinquish(session: ClientSession) -> int:
	var owner: int = get_owner_key(session)
	var house: Dictionary = get_house(owner)
	if house.is_empty():
		return RESULT_NO_HOUSE
	if not (house["layout"] as Array).is_empty():
		return RESULT_REMOVE_ITEMS
	houses.erase(owner)
	save(owner)
	return RESULT_OK


## A housing request from [param session] (this registry is [method GameServer.get_housing]'s).
func handle(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	match int(message.get("action", 0)):
		VISIT:
			visit(server, session, int(message.get("owner", 0)), str(message.get("password", "")))
		NEIGHBORS:
			send_neighbors(session, int(message.get("list", LIST_RANDOM)), str(message.get("name", "")))
		LIKE:
			_like(session)
		MANAGE_SAVE:
			_save_management(session, message)
		KICK_ALL:
			_kick_all(server, session)
		DECORATION_SAVE:
			var pieces: Variant = message.get("pieces", [])
			if pieces is Array:
				_save_decoration(session, pieces)
		EDIT_MODE:
			_edit_mode(session, bool(message.get("enter", false)))
		USE_FURNITURE:
			_use_furniture(
				session,
				int(message.get("serial", 0)),
				int(message.get("kind", 0)),
				int(message.get("value", 0)),
			)
		RESET_FURNITURE:
			_reset_furniture(session, int(message.get("serial", 0)))
		EXPAND:
			_expand(server, session, int(message.get("category", 0)))


## The house of the field [param session] stands in (by its owner), {} outside houses.
func get_house_here(session: ClientSession) -> Dictionary:
	return get_house(session.field.house_owner) if session.field != null and session.field.house_owner != 0 else { }


func is_owner_here(session: ClientSession) -> bool:
	return (
		session.field != null and session.field.house_owner != 0 and session.field.house_owner == get_owner_key(session)
	)


## A visit to [param owner]'s house (the Visit button, the Return Scroll to My Home with the own key).
func visit(server: GameServer, session: ClientSession, owner: int, password: String) -> void:
	var house: Dictionary = get_house(owner)
	if house.is_empty():
		_result(session, RESULT_HOUSE_GONE)
		return
	if session.character.stats.hp <= 0:
		_result(session, RESULT_DEAD)
		return
	var own: bool = owner == get_owner_key(session)
	if not own:
		match int(house["access"]):
			ACCESS_LOCKED:
				_result(session, RESULT_NOT_ACCEPTING, str(house["home_name"]))
				return
			ACCESS_PASSWORD:
				if password != str(house["password"]):
					_result(session, RESULT_CANNOT_ENTER)
					return
	var map_id: int = get_instance(server, owner)
	if map_id == 0:
		_result(session, RESULT_CANNOT_ENTER)
		return
	# Visitors only count against the limit (the owner's place is always kept; audit HOME-27).
	var visitors: int = server \
			.get_field(map_id) \
			.sessions \
			.filter(
		func(other: ClientSession) -> bool:
			return get_owner_key(other) != owner,
	) \
			.size()
	if not own and visitors >= VISITOR_LIMIT:
		_result(session, RESULT_FULL)
		return
	server.set_field(session, map_id)


## The instance [param owner]'s house uses on this channel, allocated (and its field set up) when it has none.
func get_instance(server: GameServer, owner: int) -> int:
	var map_id: int = int(server.house_instances.get(owner, 0))
	if map_id != 0 and server.fields.has(map_id) and server.fields[map_id].house_owner == owner:
		return map_id
	var base: int = TOWN_MAPS.get(int(get_house(owner).get("town", 0)), 0)
	map_id = server.allocate_instance(base) if base != 0 else 0
	if map_id == 0:
		return 0
	for other: Variant in server.house_instances.keys():
		if int(server.house_instances[other]) == map_id:
			server.house_instances.erase(other)
	server.house_instances[owner] = map_id
	var field: ServerField = server.get_field(map_id)
	field.house_owner = owner
	_place_functional(field, get_house(owner))
	return map_id


## The owner's citizenship badge grade for [param house] (housing.md 7, 9: the current one): the resident's grade
## in the house's town while it is online (kept as the house's "grade"), else the last one seen.
func get_badge(house: Dictionary) -> int:
	var resident: ClientSession = world.find_session_by_id(int(house.get("resident_id", 0))) if world != null else null
	if resident != null and resident.character != null:
		var grade: int = int(ServerCitizenship.get_town(resident.character, int(house["town"]))["grade"])
		if grade != int(house.get("grade", MIN_GRADE)):
			house["grade"] = grade
			save(int(house["owner"]))
	return int(house.get("grade", MIN_GRADE))


## A character entered a house field: the house info, the layout and the seat / toggle state.
func on_enter(session: ClientSession) -> void:
	var house: Dictionary = get_house_here(session)
	if house.is_empty():
		return
	var owner: int = int(house["owner"])
	var info: Dictionary = {
		"owner": owner,
		"home_name": house["home_name"],
		"resident_name": house["resident_name"],
		"town": house["town"],
		"access": house["access"],
		"likes": house["likes"],
		"badge": get_badge(house),
		"is_owner": owner == get_owner_key(session),
		"limits": get_limits(house),
	}
	session.send_to_client(Packet.housing_event(EVENT_HOUSE_INFO, { "house": info }))
	session.send_to_client(Packet.housing_event(EVENT_LAYOUT, { "pieces": house["layout"] }))
	for serial: Variant in session.field.furniture_state:
		var state: Dictionary = session.field.furniture_state[serial]
		session.send_to_client(Packet.housing_event(EVENT_FURNITURE_STATE, { "serial": int(serial) }.merged(state)))
	# Someone decorating already shows "Editing Home..." to the newcomer (audit HOME-23).
	for other: ClientSession in session.field.sessions:
		if other != session and session.field.house_editors.has(other.character.id):
			session.send_to_client(
				Packet.housing_event(EVENT_EDIT_STATE, { "character_id": other.character.id, "state": true })
			)


## A character left a house field (a map change or a disconnect): it stands up from any seat and stops decorating.
func on_leave(field: ServerField, character_id: int) -> void:
	if field.house_editors.has(character_id):
		field.house_editors.erase(character_id)
		field.broadcast(Packet.housing_event(EVENT_EDIT_STATE, { "character_id": character_id, "state": false }))
	for serial: Variant in field.furniture_state.keys():
		var state: Dictionary = field.furniture_state[serial]
		if int(state.get("kind", 0)) == FURNITURE_SEAT and character_id in (state.get("seated", []) as Array):
			var seated: Array = state["seated"]
			seated[seated.find(character_id)] = 0
			field.broadcast(Packet.housing_event(EVENT_FURNITURE_STATE, { "serial": int(serial) }.merged(state)))


## The neighbor list [param list] (Random, Social: the buddies' houses, Search by
## [param name] in the home or resident name).
func send_neighbors(session: ClientSession, list: int, name: String = "") -> void:
	load_all()
	var rows: Array = []
	var picked: Array = []
	match list:
		LIST_SEARCH:
			var wanted: String = name.strip_edges().to_lower()
			for owner: int in houses:
				var house: Dictionary = houses[owner]
				if (
					not wanted.is_empty()
					and (
						wanted in str(house["home_name"]).to_lower() or wanted in str(house["resident_name"]).to_lower()
					)
				):
					picked.append(house)
		LIST_SOCIAL:
			# Only the buddies' houses, not your own (live; audit P56-14).
			for buddy_name: String in _get_buddy_names(session):
				for owner: int in houses:
					if str(houses[owner]["resident_name"]).to_lower() == buddy_name.to_lower():
						picked.append(houses[owner])
		_:
			picked = houses.values()
			picked.shuffle()
	for house: Dictionary in picked.slice(0, NEIGHBOR_ROWS):
		rows.append(
			{
				"owner": house["owner"],
				"home_name": house["home_name"],
				"resident_name": house["resident_name"],
				"town": house["town"],
				"access": house["access"],
				"likes": house["likes"],
				"badge": get_badge(house),
				"own": int(house["owner"]) == get_owner_key(session),
			}
		)
	session.send_to_client(Packet.housing_event(EVENT_NEIGHBOR_LIST, { "list": list, "rows": rows }))


## Opens Visit Neighbors (the doorbell) with the Random list.
func show_neighbors(session: ClientSession) -> void:
	session.send_to_client(Packet.housing_event(EVENT_SHOW_NEIGHBORS))
	send_neighbors(session, LIST_RANDOM)


## Opens Home Management for the owner (the house mailbox): the house's settings and decoration counts.
func show_management(session: ClientSession) -> void:
	if not is_owner_here(session):
		return
	var house: Dictionary = get_house_here(session)
	var counts: Array[int] = [0, 0, 0, 0]
	for piece: Dictionary in house["layout"]:
		var category: int = get_category(int(piece["item"]))
		if category >= 0:
			counts[category] += 1
	var characters: Array = [{ "id": session.character.id, "name": session.character.stats.character_name }]
	if store != null and session.account_id > 0:
		characters = []
		for record: Dictionary in store.list_characters(session.account_id, session.world):
			characters.append({ "id": int(record["id"]), "name": str(record["name"]) })
	session.send_to_client(
		Packet.housing_event(
			EVENT_SHOW_MANAGEMENT,
			{
				"home_name": house["home_name"],
				"resident_id": house["resident_id"],
				"resident_name": house["resident_name"],
				"start": house["start"],
				"access": house["access"],
				"has_password": not str(house["password"]).is_empty(),
				"pet": house["pet"],
				"counts": counts,
				"limits": get_limits(house),
				"characters": characters,
			},
		)
	)


func _like(session: ClientSession) -> void:
	var house: Dictionary = get_house_here(session)
	if house.is_empty():
		_result(session, RESULT_HOUSE_GONE)
		return
	var own: int = get_owner_key(session)
	if int(house["owner"]) == own:
		_result(session, RESULT_OWN_HOUSE_LIKE)
		return
	var today: String = Time.get_date_string_from_unix_time(int(GameServer.get_unix_time()))
	# One like a day per account (the account's data; the character's without an account).
	var liked: Dictionary = session.account_data if session.account_id > 0 else session.character.social
	if str(liked.get("house_like_day", "")) == today:
		_result(session, RESULT_LIKED_TODAY)
		return
	liked["house_like_day"] = today
	house["likes"] = int(house["likes"]) + 1
	save(int(house["owner"]))
	# Everyone in the house sees the new count, each with its own is_owner (a shared false made the owner's client
	# lose its edit rights).
	if session.field != null:
		for other: ClientSession in session.field.sessions:
			if get_owner_key(other) == int(house["owner"]):
				on_enter(other)
			else:
				other.send_to_client(
					Packet.housing_event(
						EVENT_HOUSE_INFO,
						{
							"house": {
								"owner": house["owner"],
								"home_name": house["home_name"],
								"resident_name": house["resident_name"],
								"town": house["town"],
								"access": house["access"],
								"likes": house["likes"],
								"badge": get_badge(house),
								"is_owner": false,
								"limits": get_limits(house),
							}
						},
					)
				)


func _save_management(session: ClientSession, message: Dictionary) -> void:
	if not is_owner_here(session):
		_result(session, RESULT_ONLY_OWN_HOUSE)
		return
	var house: Dictionary = get_house_here(session)
	var name: String = str(message.get("home_name", house["home_name"])).strip_edges()
	if name.is_empty() or name.to_utf8_buffer().size() > NAME_MAX_BYTES:
		_result(session, RESULT_BAD_NAME)
		return
	var access: int = clampi(int(message.get("access", house["access"])), ACCESS_LOCKED, ACCESS_OPEN)
	var password: String = str(message.get("password", house["password"]))
	if access == ACCESS_PASSWORD and not _is_valid_password(password):
		_result(session, RESULT_BAD_PASSWORD)
		return
	var resident_id: int = int(message.get("resident_id", house["resident_id"]))
	var resident_name: String = str(house["resident_name"])
	if resident_id != int(house["resident_id"]):
		resident_name = _get_account_character_name(session, resident_id)
		if resident_name.is_empty():
			_result(session, RESULT_NOT_YOUR_CHARACTER)
			return
	house["home_name"] = name
	house["access"] = access
	house["password"] = password if access == ACCESS_PASSWORD else str(house["password"])
	house["resident_id"] = resident_id
	house["resident_name"] = resident_name
	house["pet"] = clampi(int(message.get("pet", house["pet"])), 0, 1)
	save(int(house["owner"]))
	_result(session, RESULT_OK)
	for other: ClientSession in session.field.sessions:
		on_enter(other)


func _kick_all(server: GameServer, session: ClientSession) -> void:
	if not is_owner_here(session):
		return
	var info: MapInfoData = session.field.data.info
	for other: ClientSession in session.field.sessions.duplicate():
		if other != session:
			_result(other, RESULT_KICKED)
			server.set_field(other, info.return_map if info != null else 10001000)


func _edit_mode(session: ClientSession, enter: bool) -> void:
	if not is_owner_here(session):
		_result(session, RESULT_DECORATE_OWN)
		return
	if enter:
		session.field.house_editors[session.character.id] = true
	else:
		session.field.house_editors.erase(session.character.id)
	session.field.broadcast(
		Packet.housing_event(EVENT_EDIT_STATE, { "character_id": session.character.id, "state": enter })
	)


## Saves the owner's decoration: every placed piece {serial (0 new), item, x, y, z, flip}. New pieces come out of the
## Set Up tab, removed ones go back.
func _save_decoration(session: ClientSession, pieces: Array) -> void:
	if not is_owner_here(session):
		_result(session, RESULT_DECORATE_OWN)
		return
	if pieces.size() > MAX_PIECES:
		_result(session, RESULT_TOO_MANY)
		return
	var house: Dictionary = get_house_here(session)
	var field: ServerField = session.field
	var counts: Array[int] = [0, 0, 0, 0]
	var wanted: Dictionary[int, int] = { }
	var cleaned: Array = []
	for entry: Variant in pieces:
		var piece: Dictionary = entry
		var item_id: int = int(piece.get("item", 0))
		var category: int = get_category(item_id)
		var item: ItemData = Assets.item(item_id)
		if category < 0 or item == null:
			_result(session, RESULT_NOT_PLACEABLE)
			return
		counts[category] += 1
		if counts[category] > int(get_limits(house)[category]):
			_result(session, RESULT_CATEGORY_FULL)
			return
		var at := Vector2i(int(piece.get("x", 0)), int(piece.get("y", 0)))
		if not is_inside_grid(field.data, item, at):
			_result(session, RESULT_OUTSIDE_AREA)
			return
		if category != CATEGORY_DECOR:
			var below: Array = field.space.find_foothold_below(at.x, at.y - 1, at.y + FLOOR_SNAP)
			if below[0] == null:
				_result(session, RESULT_NOT_ON_FLOOR)
				return
			at.y = int(below[1])
		wanted[item_id] = int(wanted.get(item_id, 0)) + 1
		cleaned.append(
			{
				"serial": int(piece.get("serial", 0)),
				"item": item_id,
				"x": at.x,
				"y": at.y,
				"z": clampi(int(piece.get("z", 0)), 0, 100),
				"flip": bool(piece.get("flip", false)),
			}
		)
	var placed: Dictionary[int, int] = { }
	for piece: Dictionary in house["layout"]:
		placed[int(piece["item"])] = int(placed.get(int(piece["item"]), 0)) + 1
	var inventory: Inventory = session.character.inventory
	var changes: Dictionary[int, int] = { }
	for item_id: int in wanted.keys() + placed.keys():
		changes[item_id] = int(wanted.get(item_id, 0)) - int(placed.get(item_id, 0))
	for item_id: int in changes:
		if changes[item_id] > 0 and inventory.count_item(item_id) < changes[item_id]:
			_result(session, RESULT_NOT_ENOUGH_ITEMS)
			return
	# All or nothing (audit HOME-21): the exchange runs on a copy first, so a returned piece that doesn't fit the Set
	# Up tab refuses the save (error 30) before anything is taken.
	var trial := Inventory.new()
	trial.tabs = inventory.tabs.duplicate(true)
	trial.slot_counts = inventory.slot_counts.duplicate()
	if not _exchange(
		trial,
		changes,
		func(_tab: int, _changed: Dictionary) -> void:
			pass,
	):
		_result(session, RESULT_NOT_ENOUGH_ITEMS)
		return
	_exchange(
		inventory,
		changes,
		func(tab: int, changed: Dictionary) -> void:
			session.send_to_client(Packet.inventory_operation(tab, changed)),
	)
	var serial: int = int(house["next_serial"])
	var known: Dictionary = { }
	for piece: Dictionary in house["layout"]:
		known[int(piece["serial"])] = true
	for piece: Dictionary in cleaned:
		if int(piece["serial"]) == 0 or not known.has(int(piece["serial"])):
			piece["serial"] = serial
			serial += 1
	house["next_serial"] = serial
	house["layout"] = cleaned
	save(int(house["owner"]))
	# Unmoved pieces keep their seats and toggles; moved or removed ones were reset by the editor (housing.md 19).
	var kept: Dictionary = { }
	for piece: Dictionary in cleaned:
		kept[int(piece["serial"])] = true
	for state_serial: Variant in field.furniture_state.keys():
		if not kept.has(int(state_serial)):
			field.furniture_state.erase(state_serial)
	_place_functional(field, house)
	field.broadcast(Packet.housing_event(EVENT_LAYOUT, { "pieces": cleaned }))
	_result(session, RESULT_SAVED)


## Takes the newly placed pieces from [param inventory] and returns the removed ones ([param changes]: item id →
## count, positive taken), the takes first; [param on_change] gets each tab's changed slots. False when a return
## doesn't fit.
static func _exchange(inventory: Inventory, changes: Dictionary[int, int], on_change: Callable) -> bool:
	for item_id: int in changes:
		if changes[item_id] > 0:
			on_change.call(ItemData.get_tab(item_id), inventory.take_item(item_id, changes[item_id]))
	for item_id: int in changes:
		if changes[item_id] < 0:
			var item: ItemData = Assets.item(item_id)
			var changed: Dictionary = inventory.add(
				item_id,
				-changes[item_id],
				item.get_slot_max() if item != null else 1,
			)
			if changed.is_empty():
				return false
			on_change.call(ItemData.get_tab(item_id), changed)
	return true


static func get_limits(house: Dictionary) -> Array:
	var limits: Array = house.get("limits", START_LIMITS)
	return limits if limits.size() == START_LIMITS.size() else START_LIMITS.duplicate()


## An expand button (HomeDecoration's +): the registrar's dialog for [param category]'s next step.
func _expand(server: GameServer, session: ClientSession, category: int) -> void:
	if not is_owner_here(session) or category < 0 or category >= EXPANSIONS.size():
		return
	var house: Dictionary = get_house_here(session)
	var script := HousingExpansionScript.new()
	script.housing = self
	script.category = category
	ServerNpcs.run_script(server, session, script, HOUSE_REGISTRARS.get(int(house["town"]), 231))


## Whether [param item] placed with its feet at [param at] lies inside one of the map's housing grid rects.
static func is_inside_grid(data: MapData, item: ItemData, at: Vector2i) -> bool:
	var housing: Dictionary = data.info.properties.get("housing", { }) if data != null and data.info != null else { }
	var width: int = int(item.info.get("width", 0))
	var height: int = int(item.info.get("height", 0))
	@warning_ignore("integer_division")
	var rect := Rect2i(at.x - width / 2, at.y - height, width, height)
	for grid: Variant in (housing.get("grid", { }) as Dictionary).values():
		var lt: Vector2i = (grid as Dictionary).get("lt", Vector2i.ZERO)
		var rb: Vector2i = (grid as Dictionary).get("rb", Vector2i.ZERO)
		if Rect2i(lt, rb - lt).encloses(rect):
			return true
	return false


## The storage / crafting NPCs and the training dummy the functional furniture places in [param field].
func _place_functional(field: ServerField, house: Dictionary) -> void:
	field.house_npcs.clear()
	for mob: ServerMob in field.mobs.values().duplicate():
		if mob.template_id == DUMMY_MOB:
			field.remove_mob(mob)
	for piece: Dictionary in house.get("layout", []):
		var item: ItemData = Assets.item(int(piece["item"]))
		if item == null:
			continue
		var npc_id: int = int(item.info.get("npcID", 0))
		if npc_id != 0:
			field.house_npcs.append(
				{ "npc_id": npc_id, "x": int(piece["x"]), "y": int(piece["y"]), "serial": int(piece["serial"]) }
			)
		var mob_id: int = int(item.info.get("mobID", 0))
		if mob_id != 0:
			var below: Array = field.space.find_foothold_below(int(piece["x"]), int(piece["y"]) - 1)
			field.spawn_mob(mob_id, int(piece["x"]), int(piece["y"]), below[0], false, -1)


func _use_furniture(session: ClientSession, serial: int, kind: int, value: int) -> void:
	var house: Dictionary = get_house_here(session)
	var piece: Dictionary = { }
	for entry: Dictionary in house.get("layout", []):
		if int(entry["serial"]) == serial:
			piece = entry
	var item: ItemData = Assets.item(int(piece.get("item", 0)))
	if item == null or item.furniture.is_empty() or not _may_use(session, item, piece, kind, value):
		return
	var field: ServerField = session.field
	var state: Dictionary = field.furniture_state.get_or_add(serial, { "kind": kind })
	var character_id: int = session.character.id
	if kind == FURNITURE_SEAT:
		var seats: Array = item.furniture.get("seats", [])
		var seated: Array = state.get_or_add("seated", [])
		seated.resize(seats.size())
		for index: int in seated.size():
			if seated[index] == null or int(seated[index]) == character_id:
				seated[index] = 0
		if value == 1:
			var free: int = _nearest_free_seat(item, piece, seated, session.character.x)
			if free < 0:
				return
			seated[free] = character_id
	elif kind == FURNITURE_TOGGLE:
		var states: int = (item.furniture.get("selector", []) as Array).size()
		if states <= 0:
			return
		state["state"] = posmod(value, states)
		state["effect"] = true
	field.broadcast(Packet.housing_event(EVENT_FURNITURE_STATE, { "serial": serial }.merged(state)))
	state.erase("effect")


## Whether [param session] may use [param piece] as [param kind] (audit HOME-26; housing.md 14): the kind fits the
## item (a seat its seats, a toggle its states), not while decorating, a sit within the seat range (2·|dx| ≤ dist +
## 24, |dy| ≤ 42, the client's stand-up bounds), a toggle near the piece and to the next state.
func _may_use(session: ClientSession, item: ItemData, piece: Dictionary, kind: int, value: int) -> bool:
	if session.field.house_editors.has(session.character.id):
		return false
	var dx: int = absi(session.character.x - int(piece["x"]))
	var dy: int = absi(session.character.y - int(piece["y"]))
	match kind:
		FURNITURE_SEAT:
			if (item.furniture.get("seats", []) as Array).is_empty():
				return false
			return (
				value == 0 or (2 * dx <= int(item.furniture.get("dist", 0)) + SEAT_RANGE_SLACK and dy <= SEAT_RANGE_Y)
			)
		FURNITURE_TOGGLE:
			var states: int = (item.furniture.get("selector", []) as Array).size()
			if states <= 1:
				return false
			var current: int = int(
				(session.field.furniture_state.get(int(piece["serial"]), { }) as Dictionary).get("state", 0)
			)
			@warning_ignore("integer_division")
			var reach: int = int(item.info.get("width", 0)) / 2 + TOGGLE_REACH_X
			return (
				value == posmod(current + 1, states) and dx <= reach
				and dy <= int(item.info.get("height", 0)) + TOGGLE_REACH_Y
			)
	return false


static func _nearest_free_seat(item: ItemData, piece: Dictionary, seated: Array, x: int) -> int:
	var best: int = -1
	var best_dx: int = 0x7FFFFFFF
	var seats: Array = item.furniture.get("seats", [])
	for index: int in seats.size():
		if int(seated[index]) != 0:
			continue
		var pos: Vector2i = (seats[index] as Dictionary).get("pos", Vector2i.ZERO)
		var seat_x: int = int(piece["x"]) + (-pos.x if bool(piece.get("flip", false)) else pos.x)
		if absi(seat_x - x) < best_dx:
			best = index
			best_dx = absi(seat_x - x)
	return best


func _reset_furniture(session: ClientSession, serial: int) -> void:
	if not is_owner_here(session) or not session.field.furniture_state.has(serial):
		return
	session.field.furniture_state.erase(serial)
	session.field.broadcast(Packet.housing_event(EVENT_FURNITURE_STATE, { "serial": serial, "kind": 0 }))


func _get_buddy_names(session: ClientSession) -> Array[String]:
	var names: Array[String] = []
	for buddy: Variant in ServerBuddies.get_social(session.character).get("buddies", []):
		if buddy is Dictionary:
			names.append(str((buddy as Dictionary).get("name", "")))
	return names


func _get_account_character_name(session: ClientSession, character_id: int) -> String:
	if character_id == session.character.id:
		return session.character.stats.character_name
	if store == null or session.account_id <= 0:
		return ""
	for record: Dictionary in store.list_characters(session.account_id, session.world):
		if int(record["id"]) == character_id:
			return str(record["name"])
	return ""


static func _is_valid_password(password: String) -> bool:
	if password.length() != PASSWORD_LENGTH:
		return false
	for character: String in password:
		if not character in PASSWORD_CHARACTERS:
			return false
	return true


static func _result(session: ClientSession, code: int, name: String = "") -> void:
	session.send_to_client(Packet.housing_event(EVENT_RESULT, { "code": code, "name": name }))
