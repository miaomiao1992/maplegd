## The local pet on the client-side Field (field/pet_client.gd): the own Character Info card's pet panel follows the
## pet while the card is open (summoned, fed / closeness, put away; the user, 2026-10-30).
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")
const Social := preload("res://test/integration/social/social_helpers.gd")
## Brown Kitty.
const KITTY: int = 5000000

var client: ClientFixture


func before_each() -> void:
	client = ClientFixture.new(self)


func after_each() -> void:
	client.free_field()


## Opens the client's own card as the server describes the character now.
func open_own_card(session: ClientSession) -> CharacterInfoWindow:
	var info: Dictionary = {
		"character_id": session.character.id,
		"name": "Hero",
		"level": 1,
		"job": 0,
		"fame": 0,
		"pet": ServerPets.get_info(session.character),
		"show_pet": true,
	}
	client.field.hud.windows.show_character_info(info, true, false, true)
	return client.field.hud.character_info_window


func panel_value(card: CharacterInfoWindow, row: String) -> String:
	return (card.get_node(^"PetInfoPanel").get_node(row) as UiText).text


func test_the_own_card_follows_the_pet_while_open() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var session: ClientSession = client.own_session()
	var pet_slot: int = Social.give(session, KITTY)
	var card: CharacterInfoWindow = open_own_card(session)
	assert_true(card.pet.is_empty(), "no pet out yet")
	client.field.send(PetPackets.pet(Pets.Action.SUMMON, { "slot": pet_slot }))
	assert_true(client.step_until(client.field.pet_client.has_pet), "the pet came out")
	assert_eq(int(card.pet.get("item_id", 0)), KITTY, "summoned: the card shows it")
	assert_true((card.get_node(CharacterInfoWindow.SHOW_PET) as CanvasItem).visible, "its button shows")
	card.pet_shown = true
	card.refresh()
	var record: Dictionary = session.character.inventory.tabs[ItemData.Tab.CASH][pet_slot][2]
	record["fullness"] = 42
	record["closeness"] = 7
	record["name"] = "Mittens"
	ServerPets.send_pet_item(session)
	client.step(3)
	assert_eq(panel_value(card, "Fullness"), "42")
	assert_eq(panel_value(card, "Closeness"), "7")
	assert_eq((card.get_node(^"PetInfoPanel/Name") as UiText).text, "Mittens")
	ServerPets.put_away(session, Pets.Hidden.SILENT)
	assert_true(
		client.step_until(
			func() -> bool:
				return not client.field.pet_client.has_pet(),
		),
		"put away",
	)
	assert_true(card.pet.is_empty(), "put away: the panel folds")
	assert_false((card.get_node(^"PetInfoPanel") as CanvasItem).visible)
	assert_false((card.get_node(CharacterInfoWindow.SHOW_PET) as CanvasItem).visible)


## Another character's card keeps its own pet: the local pet's changes don't reach it.
func test_another_characters_card_is_left_alone() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var session: ClientSession = client.own_session()
	var pet_slot: int = Social.give(session, KITTY)
	var card: CharacterInfoWindow = open_own_card(session)
	card.own = false
	client.field.send(PetPackets.pet(Pets.Action.SUMMON, { "slot": pet_slot }))
	assert_true(client.step_until(client.field.pet_client.has_pet))
	assert_true(card.pet.is_empty())
