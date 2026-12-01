## A player shop's "attacked" leave reason on the client (field/player_shop_client.gd; social.md "Player shops"
## 10, leave reason 8): the owner's window closes with "You were attacked, so your shop has been closed.", a
## visitor's with "You were attacked and left the shop.", each as a system chat line.
extends "res://test/fixtures/cw_test.gd"

const PeopleFixture := preload("res://test/integration/client/people_helpers.gd")
const Social := preload("res://test/integration/social/social_helpers.gd")
## Free Market room 1: a map that allows shops ("personalShop") and has no mobs to hit the character first.
const SHOP_MAP: int = 80002001
const PERMIT: int = 5140000

var client: PeopleFixture


func before_each() -> void:
	client = PeopleFixture.new(self)


func after_each() -> void:
	client.free_field()


func _request(action: int, extra: Dictionary = { }) -> Dictionary:
	return PlayerShopPackets.player_shop(action, extra)


func test_the_owner_reads_that_its_shop_closed() -> void:
	await client.start("Hero", SHOP_MAP)
	var permit_slot: int = Social.give(client.own_session(), PERMIT)
	client.connection.send(_request(PlayerShopPackets.CREATE, { "slot": permit_slot, "title": "Shells" }))
	client.step(3)
	assert_true(client.field.player_shop_client.is_open(), "the shop window opened")
	var before: int = client.log_lines().size()
	client.connection.send(CombatPackets.user_hit(1))
	client.step(3)
	assert_false(client.field.player_shop_client.is_open(), "the hit closed it")
	assert_eq(
		client.log_lines_since(before),
		[[ChatType.SYSTEM, "You were attacked, so your shop has been closed."]] as Array[Array],
	)


func test_a_visitor_reads_that_it_left_the_shop() -> void:
	await client.start("Hero", SHOP_MAP)
	var bob: ClientSession = client.join_other("Bob", SHOP_MAP)
	var permit_slot: int = Social.give(bob, PERMIT)
	var shell_slot: int = Social.give(bob, Social.SNAIL_SHELL, 10)
	client.harness.send(bob, _request(PlayerShopPackets.CREATE, { "slot": permit_slot, "title": "Shells" }))
	client.harness.send(
		bob,
		_request(
			PlayerShopPackets.ADD,
			{ "tab": ItemData.Tab.ETC, "slot": shell_slot, "bundles": 1, "per_bundle": 10, "price": 100 },
		),
	)
	client.harness.send(bob, _request(PlayerShopPackets.OPEN))
	client.step(3)
	client.connection.send(_request(PlayerShopPackets.ENTER, { "shop_id": 1 }))
	client.step(3)
	assert_true(client.field.player_shop_client.is_open(), "the client is inside")
	var before: int = client.log_lines().size()
	client.connection.send(CombatPackets.user_hit(1))
	client.step(3)
	assert_false(client.field.player_shop_client.is_open())
	assert_eq(
		client.log_lines_since(before),
		[[ChatType.SYSTEM, "You were attacked and left the shop."]] as Array[Array],
	)
	assert_true(client.harness.server.player_shops.is_in_shop(bob), "the shop itself stays open")
