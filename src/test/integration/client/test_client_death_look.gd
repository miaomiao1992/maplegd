## The dead character's look on the client (avatar/avatar.gd, life/player.gd; avatar.md "The dead look",
## field.md "Death and revive" 1): HP reaching 0 turns the move action dead at once, the body draws its "dead"
## ghost frame with the head on the ghost's neck, every other equipped part is dropped, and the tombstone falls
## next to it. HP coming back puts the character back on its feet and takes the tombstone away.
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")

var client: ClientFixture


func before_each() -> void:
	client = ClientFixture.new(self)


func after_each() -> void:
	client.free_field()


func test_zero_hp_shows_the_ghost_and_the_tombstone() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var player: Player = client.field.player
	assert_eq(player.avatar.action, &"stand1", "alive, the character stands")
	assert_null(client.field.tombstone, "no tombstone while alive")
	player.stats.hp = 0
	client.step(2)
	assert_true(player.controller.dead, "0 HP turns the move action dead at once")
	assert_eq(player.avatar.action, Avatar.DEAD_ACTION, "the body draws its dead ghost frame")
	assert_not_null(client.field.tombstone, "the tombstone falls on the dead character")


func test_hp_back_stands_the_character_up_again() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var player: Player = client.field.player
	player.stats.hp = 0
	client.step(2)
	assert_eq(player.avatar.action, Avatar.DEAD_ACTION)
	player.stats.hp = player.stats.max_hp
	client.step(2)
	assert_false(player.controller.dead)
	assert_ne(player.avatar.action, Avatar.DEAD_ACTION, "the character is on its feet again")
	assert_null(client.field.tombstone, "the tombstone goes with the dead state")
