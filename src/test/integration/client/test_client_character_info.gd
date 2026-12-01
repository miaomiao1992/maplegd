## The Shortcut menu's Character Info entry and the citizenship panel's house name on the client-side Field
## (ui-windows.md 71 and characters.md "Citizenship" 6, v2.0.0): the entry opens, closes or switches the info window
## to the local character, whose home name comes from its own housing data; another character's comes with the reply.
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")

var client: ClientFixture


func before_each() -> void:
	client = ClientFixture.new(self)


func after_each() -> void:
	client.free_field()


func card() -> CharacterInfoWindow:
	return client.field.hud.character_info_window


func is_card_open() -> bool:
	return card() != null and card().visible


func choose_character_info() -> void:
	client.field.hud.status_bar.submenu.entry_chosen.emit("shortcut", "CharacterInfo")


func make_homeowner(session: ClientSession, town: int) -> void:
	ServerCitizenship.set_town(session, town, { "state": Citizenship.ACTIVE, "grade": 2, "contribution": 0 })
	session.character.stats.meso = ServerHousing.PRICE
	assert_true(client.harness.server.get_housing().buy(session, town), "bought")


func test_the_shortcut_entry_opens_closes_and_switches_to_yourself() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var own_id: int = client.own_session().character.id
	var other: ClientSession = client.join_other("Friend", ServerHarness.HENESYS)
	client.step(2)
	choose_character_info()
	assert_true(client.step_until(is_card_open), "closed: it opens")
	assert_eq(card().character_id, own_id, "on yourself")
	assert_true(card().own)
	choose_character_info()
	assert_false(card().visible, "open on yourself: it closes")
	client.field.send(FamePackets.character_info_request(other.character.id))
	assert_true(client.step_until(is_card_open), "another character's info")
	assert_eq(card().character_id, other.character.id)
	choose_character_info()
	assert_true(card().visible, "open on someone else: it stays open")
	assert_true(
		client.step_until(
			func() -> bool:
				return card().own,
		),
		"and switches to yourself",
	)
	assert_eq(card().character_id, own_id)


func test_your_own_house_name_comes_from_your_housing_data() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	make_homeowner(client.own_session(), Citizenship.HENESYS)
	assert_true(
		client.step_until(
			func() -> bool:
				return client.field.housing_client.home_town == Citizenship.HENESYS,
		),
		"the purchase tells the client its home",
	)
	var home_name: String = client.field.housing_client.home_name
	assert_false(home_name.is_empty(), "with its name")
	choose_character_info()
	assert_true(client.step_until(is_card_open))
	var records: Dictionary = card().get_citizenship_records()
	assert_eq(str(records[Citizenship.HENESYS]["home_name"]), home_name, "the home town's record")
	assert_eq(str(records[Citizenship.KERNING]["home_name"]), "", "no house there")
	card().citizenship_requested.emit()
	var panel: CitizenshipInfoWindow = client.field.hud.citizenship_info_window
	assert_eq((panel.get_node(^"Content/Row0/Value3") as UiText).text, home_name, "the HOUSE row")
	assert_eq((panel.get_node(^"Content/Row1/Value3") as UiText).text, "-")


func test_another_characters_house_name_comes_with_the_reply() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var other: ClientSession = client.join_other("Friend", ServerHarness.HENESYS)
	make_homeowner(other, Citizenship.KERNING)
	client.step(2)
	client.field.send(FamePackets.character_info_request(other.character.id))
	assert_true(client.step_until(is_card_open))
	var house: Dictionary = client.harness.server.get_housing().get_house(ServerHousing.get_owner_key(other))
	var records: Dictionary = card().get_citizenship_records()
	assert_eq(str(records[Citizenship.KERNING]["home_name"]), str(house["home_name"]))
	assert_eq(str(records[Citizenship.HENESYS]["home_name"]), "")
	# An open panel follows the card when the Shortcut entry switches it to the local character (no house).
	card().citizenship_requested.emit()
	var panel: CitizenshipInfoWindow = client.field.hud.citizenship_info_window
	assert_eq((panel.get_node(^"Content/Row0/Value3") as UiText).text, str(house["home_name"]))
