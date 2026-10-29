## The client-side Field entering a CW map on the in-memory server.
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")

var client: ClientFixture


func before_each() -> void:
	client = ClientFixture.new(self)


func after_each() -> void:
	client.free_field()


func test_entering_henesys_shows_the_map_player_and_hud() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var field: Field = client.field
	assert_eq(field.map_id, ServerHarness.HENESYS)
	assert_not_null(field.player)
	assert_not_null(field.data)
	assert_false(field.npcs.is_empty(), "Henesys has NPCs")
	assert_not_null(field.hud)
	assert_false(client.sent_with_op(Packet.ENTER_FIELD).is_empty())


func test_the_inventory_sent_on_entering_marks_nothing_new() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var mark: NewItemMark = client.field.hud.item_window.new_mark
	client.field.character_client._on_inventory_operation(
		InventoryPackets.inventory_operation(ItemData.Tab.CASH, { 1: [Pets.PREMIUM_FOOD, 5] }, false, true)
	)
	assert_false(mark.is_marked(), "the login load isn't a gain")
	client.field.character_client._on_inventory_operation(
		InventoryPackets.inventory_operation(ItemData.Tab.CASH, { 2: [Pets.PREMIUM_FOOD, 1] })
	)
	assert_eq(mark.slot, 2, "a later gain still marks")
