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
	harness.send(from, HousingPackets.housing(action, extra))
	return harness.step(from)


func result_code(messages: Array[Dictionary]) -> int:
	return int(Social.event(messages, EVENT, Housing.EVENT_RESULT).get("code", -1))


## Sends [param session] into [param owner]'s house and enters the map; returns the entry messages.
func go_in(session: ClientSession, house_owner: int, password: String = "") -> Array[Dictionary]:
	var replies: Array[Dictionary] = request(
		session,
		Housing.VISIT,
		{ "owner": house_owner, "password": password },
	)
	var moved: Dictionary = Harness.first_op(replies, Packet.SET_FIELD)
	if moved.is_empty():
		return replies
	harness.send(session, TransferPackets.enter_field(int(moved["map_id"])))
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
	assert_eq(str(house["home_name"]), "Yellow Mushroom House")
	assert_eq(int(house["access"]), Housing.ACCESS_OPEN)
	assert_eq(house["limits"], [14, 0, 0, 0])
	assert_eq(house["layout"], [])
	assert_eq(int(house["grade"]), 2)


func test_visiting_your_house_enters_an_instance_with_its_info() -> void:
	buy_house()
	var replies: Array[Dictionary] = go_in(owner_session, owner_key())
	assert_eq(owner_session.field.house_owner, owner_key())
	var map_id: int = owner_session.field.map_id
	assert_between(map_id, 88000000, 88000999)
	var info: Dictionary = Social.event(replies, EVENT, Housing.EVENT_HOUSE_INFO)["house"]
	assert_true(bool(info["is_owner"]))
	assert_eq(int(info["badge"]), 2)
	assert_eq(
		Social.event(replies, EVENT, Housing.EVENT_LAYOUT),
		HousingPackets.housing_event(Housing.EVENT_LAYOUT, { "pieces": [] }),
	)


func test_a_guest_sees_the_house_as_a_visitor() -> void:
	buy_house()
	go_in(owner_session, owner_key())
	var replies: Array[Dictionary] = go_in(guest, owner_key())
	assert_eq(guest.field, owner_session.field)
	var info: Dictionary = Social.event(replies, EVENT, Housing.EVENT_HOUSE_INFO)["house"]
	assert_false(bool(info["is_owner"]))
	assert_eq(str(info["resident_name"]), "Homer")


func test_visit_refusals() -> void:
	assert_eq(
		result_code(request(guest, Housing.VISIT, { "owner": owner_key() })),
		Housing.RESULT_HOUSE_GONE,
	)
	buy_house()
	guest.character.stats.hp = 0
	assert_eq(
		result_code(request(guest, Housing.VISIT, { "owner": owner_key() })),
		Housing.RESULT_DEAD,
	)
	guest.character.stats.hp = 50
	housing().get_house(owner_key())["access"] = Housing.ACCESS_LOCKED
	var replies: Array[Dictionary] = request(guest, Housing.VISIT, { "owner": owner_key() })
	assert_eq(
		Social.event(replies, EVENT, Housing.EVENT_RESULT),
		HousingPackets.housing_event(
			Housing.EVENT_RESULT,
			{ "code": Housing.RESULT_NOT_ACCEPTING, "name": "Yellow Mushroom House" },
		),
	)
	# The owner always gets in.
	var replies_own: Array[Dictionary] = request(
		owner_session,
		Housing.VISIT,
		{ "owner": owner_key() },
	)
	assert_eq(Harness.with_op(replies_own, Packet.SET_FIELD).size(), 1)


func test_a_password_house_needs_the_password() -> void:
	buy_house()
	var house: Dictionary = housing().get_house(owner_key())
	house["access"] = Housing.ACCESS_PASSWORD
	house["password"] = "12*4"
	assert_eq(
		result_code(request(guest, Housing.VISIT, { "owner": owner_key(), "password": "1234" })),
		Housing.RESULT_CANNOT_ENTER,
	)
	assert_eq(Harness.with_op(request(
			guest,
			Housing.VISIT,
			{ "owner": owner_key(), "password": "12*4" },
		), Packet.SET_FIELD).size(), 1)


func test_likes_once_a_day_and_never_your_own() -> void:
	buy_house()
	go_in(owner_session, owner_key())
	go_in(guest, owner_key())
	Social.drain(harness, [owner_session, guest])
	assert_eq(result_code(request(owner_session, Housing.LIKE)), Housing.RESULT_OWN_HOUSE_LIKE)
	var replies: Array[Dictionary] = request(guest, Housing.LIKE)
	assert_eq(int(Social.event(replies, EVENT, Housing.EVENT_HOUSE_INFO)["house"]["likes"]), 1)
	# The owner's refresh keeps its own is_owner.
	var to_owner: Array[Dictionary] = Harness.take(owner_session)
	assert_true(bool(Social.event(to_owner, EVENT, Housing.EVENT_HOUSE_INFO)["house"]["is_owner"]))
	assert_eq(result_code(request(guest, Housing.LIKE)), Housing.RESULT_LIKED_TODAY)
	assert_eq(int(housing().get_house(owner_key())["likes"]), 1)


func test_liking_outside_a_house_finds_none() -> void:
	assert_eq(result_code(request(guest, Housing.LIKE)), Housing.RESULT_HOUSE_GONE)


func test_home_management_saves_the_settings() -> void:
	buy_house()
	go_in(owner_session, owner_key())
	var settings: Dictionary = { "home_name": "  Cozy  ", "password": "0000", "pet": 5 }
	settings["access"] = Housing.ACCESS_PASSWORD
	var replies: Array[Dictionary] = request(owner_session, Housing.MANAGE_SAVE, settings)
	assert_eq(result_code(replies), Housing.RESULT_OK)
	var house: Dictionary = housing().get_house(owner_key())
	assert_eq(str(house["home_name"]), "Cozy")
	assert_eq(str(house["password"]), "0000")
	assert_eq(int(house["pet"]), 1, "clamped")
	assert_eq(
		str(Social.event(replies, EVENT, Housing.EVENT_HOUSE_INFO)["house"]["home_name"]),
		"Cozy",
	)


## The Character Info reply names the house in its town's citizenship record (characters.md "Citizenship" 6,
## v2.0.0), and the owner's client hears its home's town and name on a purchase and a rename.
func test_character_info_carries_the_home_name() -> void:
	harness.send(guest, FamePackets.character_info_request(owner_session.character.id))
	var before: Dictionary = Harness.first_op(harness.step(guest), Packet.CHARACTER_INFO)
	assert_eq(before["home_names"], ["", ""], "no house: one empty name per record")
	make_citizen(owner_session)
	assert_true(housing().buy(owner_session, Citizenship.HENESYS), "bought")
	var told: Dictionary = Social.event(harness.step(owner_session), EVENT, Housing.EVENT_HOME_TOWN)
	assert_eq(str(told.get("home_name", "")), "Yellow Mushroom House")
	go_in(owner_session, owner_key())
	var replies: Array[Dictionary] = request(owner_session, Housing.MANAGE_SAVE, { "home_name": "Cozy" })
	told = Social.event(replies, EVENT, Housing.EVENT_HOME_TOWN)
	assert_eq(int(told.get("town", 0)), Citizenship.HENESYS)
	assert_eq(str(told.get("home_name", "")), "Cozy", "a rename reaches the owner's client")
	go_in(guest, owner_key())
	harness.send(guest, FamePackets.character_info_request(owner_session.character.id))
	var after: Dictionary = Harness.first_op(harness.step(guest), Packet.CHARACTER_INFO)
	assert_eq(after["home_names"], ["Cozy", ""], "the Henesys record's name")


func test_home_management_refusals() -> void:
	buy_house()
	assert_eq(
		result_code(request(owner_session, Housing.MANAGE_SAVE, { })),
		Housing.RESULT_ONLY_OWN_HOUSE,
	)
	go_in(owner_session, owner_key())
	assert_eq(
		result_code(request(owner_session, Housing.MANAGE_SAVE, { "home_name": "x".repeat(21) })),
		Housing.RESULT_BAD_NAME,
	)
	assert_eq(
		result_code(
			request(
				owner_session,
				Housing.MANAGE_SAVE,
				{ "access": Housing.ACCESS_PASSWORD, "password": "12a4" },
			)
		),
		Housing.RESULT_BAD_PASSWORD,
	)
	assert_eq(
		result_code(
			request(owner_session, Housing.MANAGE_SAVE, { "resident_id": guest.character.id })
		),
		Housing.RESULT_NOT_YOUR_CHARACTER,
	)


func test_kick_all_sends_guests_out() -> void:
	buy_house()
	go_in(owner_session, owner_key())
	go_in(guest, owner_key())
	Social.drain(harness, [owner_session, guest])
	request(owner_session, Housing.KICK_ALL)
	var to_guest: Array[Dictionary] = Harness.take(guest)
	assert_eq(result_code(to_guest), Housing.RESULT_KICKED)
	assert_eq(Harness.with_op(to_guest, Packet.SET_FIELD).size(), 1)


func test_edit_mode_is_the_owners_and_everyone_sees_it() -> void:
	buy_house()
	go_in(owner_session, owner_key())
	go_in(guest, owner_key())
	Social.drain(harness, [owner_session, guest])
	assert_eq(
		result_code(request(guest, Housing.EDIT_MODE, { "enter": true })),
		Housing.RESULT_DECORATE_OWN,
	)
	request(owner_session, Housing.EDIT_MODE, { "enter": true })
	assert_eq(
		Social.events(Harness.take(guest), EVENT, Housing.EVENT_EDIT_STATE),
		[
			HousingPackets.housing_event(
				Housing.EVENT_EDIT_STATE,
				{ "character_id": owner_session.character.id, "state": true },
			),
		],
	)


func decorate(pieces: Array) -> Array[Dictionary]:
	return request(owner_session, Housing.DECORATION_SAVE, { "pieces": pieces })


func test_placing_furniture_takes_it_from_the_set_up_tab() -> void:
	buy_house()
	go_in(owner_session, owner_key())
	Social.give(owner_session, DECOR, 2)
	var replies: Array[Dictionary] = decorate(
		[{ "serial": 0, "item": DECOR, "x": 0, "y": 200, "z": 500, "flip": true }]
	)
	assert_eq(result_code(replies), Housing.RESULT_SAVED)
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
		Housing.RESULT_NOT_PLACEABLE,
	)
	assert_eq(
		result_code(decorate([{ "item": DECOR, "x": 5000, "y": 200 }])),
		Housing.RESULT_OUTSIDE_AREA,
	)
	assert_eq(result_code(decorate([piece, piece])), Housing.RESULT_NOT_ENOUGH_ITEMS)
	assert_eq(
		result_code(decorate([{ "item": STORAGE_PIECE, "x": 0, "y": 200 }])),
		Housing.RESULT_CATEGORY_FULL,
		"a new house has no storage slot",
	)
	var too_many: Array = []
	too_many.resize(ServerHousing.MAX_PIECES + 1)
	too_many.fill(piece)
	assert_eq(result_code(decorate(too_many)), Housing.RESULT_TOO_MANY)
	assert_eq(
		result_code(request(guest, Housing.DECORATION_SAVE, { "pieces": [] })),
		Housing.RESULT_DECORATE_OWN,
	)


func test_furniture_categories() -> void:
	var table: Dictionary = { }
	for item_id: int in [3000000, 3010000, 3020000, 3030000, 3040000, 3990000, 2000000]:
		table[item_id] = Housing.get_category(item_id)
	assert_eq(
		table,
		{ 3000000: 0, 3010000: -1, 3020000: 1, 3030000: 3, 3040000: 2, 3990000: -1, 2000000: -1 },
	)


func test_relinquishing() -> void:
	assert_eq(housing().relinquish(owner_session), Housing.RESULT_NO_HOUSE)
	buy_house()
	housing().get_house(owner_key())["layout"] = [{ "serial": 1, "item": DECOR }]
	assert_eq(housing().relinquish(owner_session), Housing.RESULT_REMOVE_ITEMS)
	housing().get_house(owner_key())["layout"] = []
	assert_eq(housing().relinquish(owner_session), Housing.RESULT_OK)
	assert_true(housing().get_house(owner_key()).is_empty())


func test_neighbor_search_and_social_lists() -> void:
	buy_house()
	housing().send_neighbors(guest, Housing.LIST_SEARCH, "homer")
	var listed: Dictionary = Social.event(Harness.take(guest), EVENT, Housing.EVENT_NEIGHBOR_LIST)
	assert_eq(int(listed["list"]), Housing.LIST_SEARCH)
	assert_eq(
		listed["rows"],
		[
			{
				"owner": owner_key(),
				"home_name": "Yellow Mushroom House",
				"resident_name": "Homer",
				"town": Citizenship.HENESYS,
				"access": Housing.ACCESS_OPEN,
				"likes": 0,
				"badge": 2,
				"own": false,
			},
		],
	)
	housing().send_neighbors(guest, Housing.LIST_SOCIAL)
	assert_eq(Social.event(Harness.take(guest), EVENT, Housing.EVENT_NEIGHBOR_LIST)["rows"], [])
	ServerBuddies.get_social(guest.character)["buddies"].append(
		{ "id": owner_session.character.id, "name": "Homer" }
	)
	housing().send_neighbors(guest, Housing.LIST_SOCIAL)
	assert_eq(
		(
			Social.event(Harness.take(guest), EVENT, Housing.EVENT_NEIGHBOR_LIST)["rows"] as Array
		).size(),
		1,
	)


func test_the_home_scroll_without_a_house_says_so() -> void:
	var slot: int = Social.give(owner_session, GameServer.HOME_SCROLL)
	harness.send(owner_session, InventoryPackets.use_item(slot, GameServer.HOME_SCROLL))
	var replies: Array[Dictionary] = harness.step(owner_session)
	assert_eq(result_code(replies), Housing.RESULT_NO_HOUSE)
	assert_true(owner_session.character.inventory.has(GameServer.HOME_SCROLL))


func test_the_home_scroll_takes_you_home() -> void:
	buy_house()
	var slot: int = Social.give(owner_session, GameServer.HOME_SCROLL, 2)
	harness.send(owner_session, InventoryPackets.use_item(slot, GameServer.HOME_SCROLL))
	var replies: Array[Dictionary] = harness.step(owner_session)
	assert_eq(owner_session.character.inventory.count_item(GameServer.HOME_SCROLL), 1)
	var moved: Dictionary = Harness.first_op(replies, Packet.SET_FIELD)
	assert_between(int(moved["map_id"]), 88000000, 88000999)


## Henesys's house portal (in05, individual/housingTownID 1): nothing without a house, the own house with one; the
## house town goes out on every map entry and after a purchase (the client shows the portal only then).
func test_the_house_portal_leads_only_into_your_house() -> void:
	var portal: PortalData = owner_session.field.data.find_portal("in05")
	assert_eq(Housing.get_portal_town(portal), Citizenship.HENESYS)
	var through: Dictionary = TransferPackets.transfer_field("in05", portal.x, portal.y)
	harness.send(owner_session, through)
	var replies: Array[Dictionary] = harness.step(owner_session)
	assert_true(Harness.first_op(replies, Packet.SET_FIELD).is_empty(), "no house: stays")
	make_citizen(owner_session)
	assert_true(housing().buy(owner_session, Citizenship.HENESYS), "bought")
	var told: Dictionary = Social.event(harness.step(owner_session), EVENT, Housing.EVENT_HOME_TOWN)
	assert_eq(int(told.get("town", -1)), Citizenship.HENESYS, "the purchase tells the client")
	harness.send(owner_session, through)
	var moved: Dictionary = Harness.first_op(harness.step(owner_session), Packet.SET_FIELD)
	assert_between(int(moved.get("map_id", 0)), 88000000, 88000999, "into the house")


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
	request(guest, Housing.LIKE)
	assert_eq(guest.character.social["house_like_day"], "2026-10-26")
	GameServer.unix_time_override = 1793030164.0 + 8 * 3600
	assert_eq(result_code(request(guest, Housing.LIKE)), Housing.RESULT_LIKED_TODAY)
	GameServer.unix_time_override = 1793030164.0 + 9 * 3600
	request(guest, Housing.LIKE)
	assert_eq(int(housing().get_house(owner_key())["likes"]), 2, "past midnight UTC")
	assert_eq(guest.character.social["house_like_day"], "2026-10-27")


## Kerning City's house portal (in10, individual/housingTownID 2) works like Henesys's for a Kerning house.
func test_the_kerning_house_portal_leads_into_a_kerning_house() -> void:
	var kerner: ClientSession = harness.join("Kerner", 10003000, Social.stats("Kerner", 10, 20000), [], { }, 0)
	Social.drain(harness, [kerner])
	ServerCitizenship.set_town(
		kerner,
		Citizenship.KERNING,
		{ "state": Citizenship.ACTIVE, "grade": 2, "contribution": 0 },
	)
	assert_true(housing().buy(kerner, Citizenship.KERNING), "bought")
	var told: Dictionary = Social.event(harness.step(kerner), EVENT, Housing.EVENT_HOME_TOWN)
	assert_eq(int(told.get("town", -1)), Citizenship.KERNING)
	var portal: PortalData = kerner.field.data.find_portal("in10")
	assert_eq(Housing.get_portal_town(portal), Citizenship.KERNING)
	harness.send(kerner, TransferPackets.transfer_field("in10", portal.x, portal.y))
	var moved: Dictionary = Harness.first_op(harness.step(kerner), Packet.SET_FIELD)
	assert_between(int(moved.get("map_id", 0)), 88001000, 88001999, "into the house")


## Roam Freely reaches everyone in the house: the house info carries the pets' behavior, again after a save.
func test_the_pet_behavior_goes_out_with_the_house_info() -> void:
	buy_house()
	var entry: Array[Dictionary] = go_in(owner_session, owner_key())
	var info: Dictionary = Social.event(entry, EVENT, Housing.EVENT_HOUSE_INFO)["house"]
	assert_eq(int(info["pet"]), Housing.PET_DEFAULT)
	go_in(guest, owner_key())
	Social.drain(harness, [owner_session, guest])
	request(owner_session, Housing.MANAGE_SAVE, { "pet": Housing.PET_ROAM })
	var seen: Dictionary = Social.event(Harness.take(guest), EVENT, Housing.EVENT_HOUSE_INFO)
	assert_eq(int(seen["house"]["pet"]), Housing.PET_ROAM, "the visitor's client hears it too")


## An expansion (the registrar's dialog from Home Decoration's +) answers with the house info and its new limits
## (the client's Home Decoration redraws from it).
func test_an_expansion_sends_the_new_limits() -> void:
	buy_house()
	make_citizen(owner_session, 3)
	go_in(owner_session, owner_key())
	Social.drain(harness, [owner_session, guest])
	request(owner_session, Housing.EXPAND, { "category": Housing.CATEGORY_DECOR })
	harness.send(owner_session, NpcPackets.npc_dialog_reply(NpcDialogs.YES_NO, NpcDialogs.YES))
	var info: Dictionary = Social.event(harness.step(owner_session), EVENT, Housing.EVENT_HOUSE_INFO)
	assert_eq(info["house"]["limits"], [16, 0, 0, 0])


## CW keeps the house in the active town: the clerk refuses a transfer away from it ("House exists in the user's
## current town - cannot inactivate."), so the house portal never ends up in a town the character left.
func test_the_house_town_cannot_be_left() -> void:
	buy_house()
	owner_session.character.stats.level = 30
	var clerk := CitizenClerkScript.new()
	clerk.town = Citizenship.KERNING
	ServerNpcs.run_script(harness.server, owner_session, clerk, 425)
	var refusal: Dictionary = Harness.first_op(Harness.take(owner_session), Packet.NPC_DIALOG)
	assert_true(str(refusal.get("text", "")).contains("Relinquish your house"))
	assert_eq(ServerCitizenship.get_active_town(owner_session.character), Citizenship.HENESYS, "still Henesys")


## Renouncing the house's town (Henesys) is refused while the house is there, so the house can't be
## stranded in a town the character left (where its portal would never show again).
func test_the_house_town_cannot_be_renounced() -> void:
	buy_house()
	var clerk := CitizenClerkScript.new()
	clerk.town = Citizenship.HENESYS
	ServerNpcs.run_script(harness.server, owner_session, clerk, 229)
	Harness.take(owner_session)
	harness.send(owner_session, NpcPackets.npc_dialog_reply(NpcDialogs.ASK_MENU, 1))
	var refusal: Dictionary = Harness.first_op(harness.step(owner_session), Packet.NPC_DIALOG)
	assert_true(str(refusal.get("text", "")).contains("Relinquish your house"))
	assert_eq(ServerCitizenship.get_active_town(owner_session.character), Citizenship.HENESYS, "still Henesys")
