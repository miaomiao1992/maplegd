## Houses without a store (server/server_housing.gd, housing.md): buying,
## visiting by access (open, locked, password), the visitor's view, likes,
## Home Management, kicking, edit mode, decoration rules, neighbors,
## relinquishing and the Return Scroll to My Home.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
const EVENT: int = Packet.HOUSING_EVENT
## A decor piece (89 × 74) and a storage piece (places NPC 238).
const DECOR: int = 3000000
const STORAGE_PIECE: int = 3020000
const SETUP: int = ItemData.Tab.SETUP

var harness: Harness
var owner_session: ClientSession
var guest: ClientSession


func before_each() -> void:
	GameServer.unix_time_override = -1.0
	harness = Harness.new()
	var joined: Array[ClientSession] = Social.join_all(
		harness,
		["Homer", "Guest"],
		Harness.HENESYS,
		20000,
	)
	owner_session = joined[0]
	guest = joined[1]


func housing() -> ServerHousing:
	return harness.server.get_housing()


func owner_key() -> int:
	return ServerHousing.get_owner_key(owner_session)


func make_citizen(session: ClientSession, grade: int = 2) -> void:
	ServerCitizenship.set_town(
		session,
		Citizenship.HENESYS,
		{ "state": Citizenship.ACTIVE, "grade": grade, "contribution": 0 },
	)


func buy_house() -> void:
	make_citizen(owner_session)
	assert_true(housing().buy(owner_session, Citizenship.HENESYS), "bought")
	Social.drain(harness, [owner_session, guest])


func request(from: ClientSession, action: int, extra: Dictionary = { }) -> Array[Dictionary]:
	harness.send(from, Packet.housing(action, extra))
	return harness.step(from)


func result_code(messages: Array[Dictionary]) -> int:
	return int(Social.event(messages, EVENT, ServerHousing.EVENT_RESULT).get("code", -1))


## Sends [param session] into [param owner]'s house and enters the map; returns the entry messages.
func go_in(session: ClientSession, house_owner: int, password: String = "") -> Array[Dictionary]:
	var replies: Array[Dictionary] = request(
		session,
		ServerHousing.VISIT,
		{ "owner": house_owner, "password": password },
	)
	var moved: Dictionary = Harness.first_op(replies, Packet.SET_FIELD)
	if moved.is_empty():
		return replies
	harness.send(session, Packet.enter_field(int(moved["map_id"])))
	return harness.step(session)


func test_buying_needs_an_active_grade_two_citizen_with_the_price() -> void:
	assert_false(housing().buy(owner_session, Citizenship.HENESYS), "not a citizen")
	make_citizen(owner_session, 1)
	assert_false(housing().buy(owner_session, Citizenship.HENESYS), "grade 1")
	make_citizen(owner_session, 2)
	assert_false(housing().buy(owner_session, Citizenship.KERNING), "another town")
	owner_session.character.stats.meso = ServerHousing.PRICE - 1
	assert_false(housing().buy(owner_session, Citizenship.HENESYS), "short of mesos")
	owner_session.character.stats.meso = ServerHousing.PRICE
	assert_true(housing().buy(owner_session, Citizenship.HENESYS))
	assert_eq(owner_session.character.stats.meso, 0)
	assert_false(housing().buy(owner_session, Citizenship.HENESYS), "one per account")


func test_a_new_house_record() -> void:
	buy_house()
	var house: Dictionary = housing().get_house(owner_key())
	assert_eq(owner_key(), -owner_session.character.id, "no account: the negative character id")
	assert_eq(str(house["home_name"]), "Homer's House")
	assert_eq(int(house["access"]), ServerHousing.ACCESS_OPEN)
	assert_eq(house["limits"], [14, 0, 0, 0])
	assert_eq(house["layout"], [])
	assert_eq(int(house["grade"]), 2)


func test_visiting_your_house_enters_an_instance_with_its_info() -> void:
	buy_house()
	var replies: Array[Dictionary] = go_in(owner_session, owner_key())
	assert_eq(owner_session.field.house_owner, owner_key())
	var map_id: int = owner_session.field.map_id
	assert_between(map_id, 88000000, 88000999)
	var info: Dictionary = Social.event(replies, EVENT, ServerHousing.EVENT_HOUSE_INFO)["house"]
	assert_true(bool(info["is_owner"]))
	assert_eq(int(info["badge"]), 2)
	assert_eq(
		Social.event(replies, EVENT, ServerHousing.EVENT_LAYOUT),
		Packet.housing_event(ServerHousing.EVENT_LAYOUT, { "pieces": [] }),
	)


func test_a_guest_sees_the_house_as_a_visitor() -> void:
	buy_house()
	go_in(owner_session, owner_key())
	var replies: Array[Dictionary] = go_in(guest, owner_key())
	assert_eq(guest.field, owner_session.field)
	var info: Dictionary = Social.event(replies, EVENT, ServerHousing.EVENT_HOUSE_INFO)["house"]
	assert_false(bool(info["is_owner"]))
	assert_eq(str(info["resident_name"]), "Homer")


func test_visit_refusals() -> void:
	assert_eq(
		result_code(request(guest, ServerHousing.VISIT, { "owner": owner_key() })),
		ServerHousing.RESULT_HOUSE_GONE,
	)
	buy_house()
	guest.character.stats.hp = 0
	assert_eq(
		result_code(request(guest, ServerHousing.VISIT, { "owner": owner_key() })),
		ServerHousing.RESULT_DEAD,
	)
	guest.character.stats.hp = 50
	housing().get_house(owner_key())["access"] = ServerHousing.ACCESS_LOCKED
	var replies: Array[Dictionary] = request(guest, ServerHousing.VISIT, { "owner": owner_key() })
	assert_eq(
		Social.event(replies, EVENT, ServerHousing.EVENT_RESULT),
		Packet.housing_event(
			ServerHousing.EVENT_RESULT,
			{ "code": ServerHousing.RESULT_NOT_ACCEPTING, "name": "Homer's House" },
		),
	)
	# The owner always gets in.
	var replies_own: Array[Dictionary] = request(
		owner_session,
		ServerHousing.VISIT,
		{ "owner": owner_key() },
	)
	assert_eq(Harness.with_op(replies_own, Packet.SET_FIELD).size(), 1)


func test_a_password_house_needs_the_password() -> void:
	buy_house()
	var house: Dictionary = housing().get_house(owner_key())
	house["access"] = ServerHousing.ACCESS_PASSWORD
	house["password"] = "12*4"
	assert_eq(
		result_code(
			request(guest, ServerHousing.VISIT, { "owner": owner_key(), "password": "1234" })
		),
		ServerHousing.RESULT_CANNOT_ENTER,
	)
	assert_eq(Harness.with_op(request(
			guest,
			ServerHousing.VISIT,
			{ "owner": owner_key(), "password": "12*4" },
		), Packet.SET_FIELD).size(), 1)


func test_likes_once_a_day_and_never_your_own() -> void:
	buy_house()
	go_in(owner_session, owner_key())
	go_in(guest, owner_key())
	Social.drain(harness, [owner_session, guest])
	assert_eq(
		result_code(request(owner_session, ServerHousing.LIKE)),
		ServerHousing.RESULT_OWN_HOUSE_LIKE,
	)
	var replies: Array[Dictionary] = request(guest, ServerHousing.LIKE)
	assert_eq(
		int(Social.event(replies, EVENT, ServerHousing.EVENT_HOUSE_INFO)["house"]["likes"]),
		1,
	)
	# The owner's refresh keeps its own is_owner.
	var to_owner: Array[Dictionary] = Harness.take(owner_session)
	assert_true(
		bool(Social.event(to_owner, EVENT, ServerHousing.EVENT_HOUSE_INFO)["house"]["is_owner"])
	)
	assert_eq(result_code(request(guest, ServerHousing.LIKE)), ServerHousing.RESULT_LIKED_TODAY)
	assert_eq(int(housing().get_house(owner_key())["likes"]), 1)


func test_liking_outside_a_house_finds_none() -> void:
	assert_eq(result_code(request(guest, ServerHousing.LIKE)), ServerHousing.RESULT_HOUSE_GONE)


func test_home_management_saves_the_settings() -> void:
	buy_house()
	go_in(owner_session, owner_key())
	var replies: Array[Dictionary] = request(
		owner_session,
		ServerHousing.MANAGE_SAVE,
		{
			"home_name": "  Cozy  ",
			"access": ServerHousing.ACCESS_PASSWORD,
			"password": "0000",
			"pet": 5,
		},
	)
	assert_eq(result_code(replies), ServerHousing.RESULT_OK)
	var house: Dictionary = housing().get_house(owner_key())
	assert_eq(str(house["home_name"]), "Cozy")
	assert_eq(str(house["password"]), "0000")
	assert_eq(int(house["pet"]), 1, "clamped")
	assert_eq(
		str(Social.event(replies, EVENT, ServerHousing.EVENT_HOUSE_INFO)["house"]["home_name"]),
		"Cozy",
	)


func test_home_management_refusals() -> void:
	buy_house()
	assert_eq(
		result_code(request(owner_session, ServerHousing.MANAGE_SAVE, { })),
		ServerHousing.RESULT_ONLY_OWN_HOUSE,
	)
	go_in(owner_session, owner_key())
	assert_eq(
		result_code(
			request(owner_session, ServerHousing.MANAGE_SAVE, { "home_name": "x".repeat(21) })
		),
		ServerHousing.RESULT_BAD_NAME,
	)
	assert_eq(
		result_code(
			request(
				owner_session,
				ServerHousing.MANAGE_SAVE,
				{ "access": ServerHousing.ACCESS_PASSWORD, "password": "12a4" },
			)
		),
		ServerHousing.RESULT_BAD_PASSWORD,
	)
	assert_eq(
		result_code(
			request(owner_session, ServerHousing.MANAGE_SAVE, { "resident_id": guest.character.id })
		),
		ServerHousing.RESULT_NOT_YOUR_CHARACTER,
	)


func test_kick_all_sends_guests_out() -> void:
	buy_house()
	go_in(owner_session, owner_key())
	go_in(guest, owner_key())
	Social.drain(harness, [owner_session, guest])
	request(owner_session, ServerHousing.KICK_ALL)
	var to_guest: Array[Dictionary] = Harness.take(guest)
	assert_eq(result_code(to_guest), ServerHousing.RESULT_KICKED)
	assert_eq(Harness.with_op(to_guest, Packet.SET_FIELD).size(), 1)


func test_edit_mode_is_the_owners_and_everyone_sees_it() -> void:
	buy_house()
	go_in(owner_session, owner_key())
	go_in(guest, owner_key())
	Social.drain(harness, [owner_session, guest])
	assert_eq(
		result_code(request(guest, ServerHousing.EDIT_MODE, { "enter": true })),
		ServerHousing.RESULT_DECORATE_OWN,
	)
	request(owner_session, ServerHousing.EDIT_MODE, { "enter": true })
	assert_eq(
		Social.events(Harness.take(guest), EVENT, ServerHousing.EVENT_EDIT_STATE),
		[
			Packet.housing_event(
				ServerHousing.EVENT_EDIT_STATE,
				{ "character_id": owner_session.character.id, "state": true },
			),
		],
	)


func decorate(pieces: Array) -> Array[Dictionary]:
	return request(owner_session, ServerHousing.DECORATION_SAVE, { "pieces": pieces })


func test_placing_furniture_takes_it_from_the_set_up_tab() -> void:
	buy_house()
	go_in(owner_session, owner_key())
	Social.give(owner_session, DECOR, 2)
	var replies: Array[Dictionary] = decorate(
		[{ "serial": 0, "item": DECOR, "x": 0, "y": 200, "z": 500, "flip": true }]
	)
	assert_eq(result_code(replies), ServerHousing.RESULT_SAVED)
	assert_eq(owner_session.character.inventory.count_item(DECOR), 1)
	var layout: Array = housing().get_house(owner_key())["layout"]
	assert_eq(layout, [{ "serial": 1, "item": DECOR, "x": 0, "y": 200, "z": 100, "flip": true }])
	# Taking it down gives it back.
	decorate([])
	assert_eq(owner_session.character.inventory.count_item(DECOR), 2)


func test_decoration_refusals() -> void:
	buy_house()
	go_in(owner_session, owner_key())
	Social.give(owner_session, DECOR, 1)
	Social.give(owner_session, STORAGE_PIECE, 1)
	var piece: Dictionary = { "serial": 0, "item": DECOR, "x": 0, "y": 200 }
	assert_eq(
		result_code(decorate([{ "item": 2000000, "x": 0, "y": 200 }])),
		ServerHousing.RESULT_NOT_PLACEABLE,
	)
	assert_eq(
		result_code(decorate([{ "item": DECOR, "x": 5000, "y": 200 }])),
		ServerHousing.RESULT_OUTSIDE_AREA,
	)
	assert_eq(result_code(decorate([piece, piece])), ServerHousing.RESULT_NOT_ENOUGH_ITEMS)
	assert_eq(
		result_code(decorate([{ "item": STORAGE_PIECE, "x": 0, "y": 200 }])),
		ServerHousing.RESULT_CATEGORY_FULL,
		"a new house has no storage slot",
	)
	var too_many: Array = []
	too_many.resize(ServerHousing.MAX_PIECES + 1)
	too_many.fill(piece)
	assert_eq(result_code(decorate(too_many)), ServerHousing.RESULT_TOO_MANY)
	assert_eq(
		result_code(request(guest, ServerHousing.DECORATION_SAVE, { "pieces": [] })),
		ServerHousing.RESULT_DECORATE_OWN,
	)


func test_furniture_categories() -> void:
	var table: Dictionary = { }
	for item_id: int in [3000000, 3010000, 3020000, 3030000, 3040000, 3990000, 2000000]:
		table[item_id] = ServerHousing.get_category(item_id)
	assert_eq(
		table,
		{ 3000000: 0, 3010000: -1, 3020000: 1, 3030000: 3, 3040000: 2, 3990000: -1, 2000000: -1 },
	)


func test_relinquishing() -> void:
	assert_eq(housing().relinquish(owner_session), ServerHousing.RESULT_NO_HOUSE)
	buy_house()
	housing().get_house(owner_key())["layout"] = [{ "serial": 1, "item": DECOR }]
	assert_eq(housing().relinquish(owner_session), ServerHousing.RESULT_REMOVE_ITEMS)
	housing().get_house(owner_key())["layout"] = []
	assert_eq(housing().relinquish(owner_session), ServerHousing.RESULT_OK)
	assert_true(housing().get_house(owner_key()).is_empty())


func test_neighbor_search_and_social_lists() -> void:
	buy_house()
	housing().send_neighbors(guest, ServerHousing.LIST_SEARCH, "homer")
	var listed: Dictionary = Social.event(
		Harness.take(guest),
		EVENT,
		ServerHousing.EVENT_NEIGHBOR_LIST,
	)
	assert_eq(int(listed["list"]), ServerHousing.LIST_SEARCH)
	assert_eq(
		listed["rows"],
		[
			{
				"owner": owner_key(),
				"home_name": "Homer's House",
				"resident_name": "Homer",
				"town": Citizenship.HENESYS,
				"access": ServerHousing.ACCESS_OPEN,
				"likes": 0,
				"badge": 2,
				"own": false,
			},
		],
	)
	housing().send_neighbors(guest, ServerHousing.LIST_SOCIAL)
	assert_eq(
		Social.event(Harness.take(guest), EVENT, ServerHousing.EVENT_NEIGHBOR_LIST)["rows"],
		[],
	)
	ServerBuddies.get_social(guest.character)["buddies"].append(
		{ "id": owner_session.character.id, "name": "Homer" }
	)
	housing().send_neighbors(guest, ServerHousing.LIST_SOCIAL)
	assert_eq(
		(
			Social.event(Harness.take(guest), EVENT, ServerHousing.EVENT_NEIGHBOR_LIST)["rows"]
			as Array
		).size(),
		1,
	)


func test_the_home_scroll_without_a_house_says_so() -> void:
	var slot: int = Social.give(owner_session, GameServer.HOME_SCROLL)
	harness.send(owner_session, Packet.use_item(slot, GameServer.HOME_SCROLL))
	var replies: Array[Dictionary] = harness.step(owner_session)
	assert_eq(result_code(replies), ServerHousing.RESULT_NO_HOUSE)
	assert_true(owner_session.character.inventory.has(GameServer.HOME_SCROLL))


func test_the_home_scroll_takes_you_home() -> void:
	buy_house()
	var slot: int = Social.give(owner_session, GameServer.HOME_SCROLL, 2)
	harness.send(owner_session, Packet.use_item(slot, GameServer.HOME_SCROLL))
	var replies: Array[Dictionary] = harness.step(owner_session)
	assert_eq(owner_session.character.inventory.count_item(GameServer.HOME_SCROLL), 1)
	var moved: Dictionary = Harness.first_op(replies, Packet.SET_FIELD)
	assert_between(int(moved["map_id"]), 88000000, 88000999)


func after_each() -> void:
	GameServer.unix_time_override = -1.0


## The like day is the server clock's date (GameServer.get_unix_time,
## ac2dff2): one like a day, and the next day counts again.
func test_a_like_the_next_day_counts_again() -> void:
	buy_house()
	go_in(owner_session, owner_key())
	go_in(guest, owner_key())
	Social.drain(harness, [owner_session, guest])
	GameServer.unix_time_override = 1793030164.0
	request(guest, ServerHousing.LIKE)
	assert_eq(guest.character.social["house_like_day"], "2026-10-26")
	GameServer.unix_time_override = 1793030164.0 + 8 * 3600
	assert_eq(result_code(request(guest, ServerHousing.LIKE)), ServerHousing.RESULT_LIKED_TODAY)
	GameServer.unix_time_override = 1793030164.0 + 9 * 3600
	request(guest, ServerHousing.LIKE)
	assert_eq(int(housing().get_house(owner_key())["likes"]), 2, "past midnight UTC")
	assert_eq(guest.character.social["house_like_day"], "2026-10-27")
