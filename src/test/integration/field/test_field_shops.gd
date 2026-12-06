## NPC shops (server_shops.gd: buy, sell, buy back, recharge, meso and space checks) and storage
## (server_storage.gd: open, put, get, fees, slots, mesos, sort, close), opened by talking to
## their NPCs (server_npcs.gd).
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

## Henesys Department Store and its shop NPC (potions at index 0 for 50, Subi at 22 for 500).
const DEPARTMENT_STORE: int = 10001042
const STORE_NPC: int = 212
## Henesys Weapon Store: the Sword (1302000) at index 8 for 50.
const WEAPON_STORE: int = 10001041
const WEAPON_NPC: int = 210
## Henesys Park and its storage keeper (put fee 100, no get fee).
const PARK: int = 10001050
const KEEPER: int = 220
const RED_POTION: int = 2000000
const SUBI: int = 2070000

var harness: Harness


func before_each() -> void:
	seed(19)
	harness = Harness.new()


## A character with [param meso] mesos and [param items] standing at [param npc_id] of
## [param map_id],
## its shop or storage open.
func _visit(map_id: int, npc_id: int, meso: int, items: Dictionary[int, int] = { }) -> ClientSession:
	var stats: CharacterStats = Helpers.make_stats("Customer", 10, 0, meso)
	var session: ClientSession = harness.join("Customer", map_id, stats, [], items)
	harness.send(session, Helpers.talk(map_id, npc_id))
	harness.step(session)
	return session


func _result(code: int) -> Dictionary:
	return ShopPackets.shop_result(code)


func test_talking_to_a_shop_npc_opens_its_shop() -> void:
	var session: ClientSession = harness.join("Browser", DEPARTMENT_STORE)
	harness.send(session, Helpers.talk(DEPARTMENT_STORE, STORE_NPC))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(Harness.ops(replies), [Packet.SHOP_OPEN] as Array[int])
	assert_eq(session.character.shop_npc, STORE_NPC)
	var goods: Array = replies[0]["goods"]
	assert_eq(goods[0]["item_id"], RED_POTION)
	assert_eq(int(goods[0]["price"]), 50)
	assert_snapshot("field/shops_department_store_open", replies[0])


func test_talk_out_of_range_or_to_an_absent_npc_does_nothing() -> void:
	var session: ClientSession = harness.join("Far", DEPARTMENT_STORE)
	var at: Vector2i = Helpers.npc_position(DEPARTMENT_STORE, STORE_NPC)
	harness.send(session, NpcPackets.npc_talk(STORE_NPC, at.x + ServerNpcs.TALK_RANGE, at.y))
	harness.send(session, NpcPackets.npc_talk(WEAPON_NPC, at.x, at.y))
	assert_eq(harness.step(session), [] as Array[Dictionary])
	assert_eq(session.character.shop_npc, 0)


func test_buying_potions() -> void:
	var session: ClientSession = _visit(DEPARTMENT_STORE, STORE_NPC, 1000)
	harness.send(session, ShopPackets.shop_buy(0, RED_POTION, 5))
	var replies: Array[Dictionary] = harness.step(session)
	var expected: Array[Dictionary] = [
		InventoryPackets.inventory_operation(ItemData.Tab.USE, { 1: [RED_POTION, 5] }),
		CharacterPackets.stat_changed({ "meso": 750 }),
		_result(ShopPackets.OK),
	]
	assert_eq(replies, expected)


func test_buy_refusals() -> void:
	var session: ClientSession = _visit(DEPARTMENT_STORE, STORE_NPC, 100)
	harness.send(session, ShopPackets.shop_buy(0, RED_POTION, 3))
	assert_eq(harness.step(session), [_result(ShopPackets.NO_MESOS)] as Array[Dictionary], "150 > 100")
	harness.send(session, ShopPackets.shop_buy(0, 2000001, 1))
	assert_eq(harness.step(session), [_result(ShopPackets.UNKNOWN_ERROR)] as Array[Dictionary], "wrong item")
	harness.send(session, ShopPackets.shop_buy(99, RED_POTION, 1))
	assert_eq(harness.step(session), [_result(ShopPackets.UNKNOWN_ERROR)] as Array[Dictionary], "no such row")
	assert_eq(session.character.stats.meso, 100)


func test_buy_with_a_full_tab_keeps_the_mesos() -> void:
	var session: ClientSession = _visit(DEPARTMENT_STORE, STORE_NPC, 1000)
	for index: int in Inventory.SLOTS_PER_TAB:
		Helpers.give(session, 2000001, 100)
	harness.send(session, ShopPackets.shop_buy(0, RED_POTION, 1))
	assert_eq(harness.step(session), [_result(ShopPackets.INVENTORY_FULL)] as Array[Dictionary])
	assert_eq(session.character.stats.meso, 1000)


func test_stars_come_as_a_full_stack() -> void:
	var session: ClientSession = _visit(DEPARTMENT_STORE, STORE_NPC, 1000)
	harness.send(session, ShopPackets.shop_buy(22, SUBI, 7))
	harness.step(session)
	assert_eq(session.character.inventory.count_item(SUBI), 500)
	assert_eq(session.character.stats.meso, 500)


func test_equipment_is_bought_one_at_a_time() -> void:
	var session: ClientSession = _visit(WEAPON_STORE, WEAPON_NPC, 1000)
	harness.send(session, ShopPackets.shop_buy(8, 1302000, 5))
	harness.step(session)
	assert_eq(session.character.stats.meso, 950)
	var bought: Array = Helpers.slots(session, ItemData.Tab.EQUIP)[1]
	assert_eq(int(bought[0]), 1302000)
	assert_eq(int(bought[2]["incWAT"]), 17, "a shop equip has its base stats")


func test_selling_and_buying_back() -> void:
	var session: ClientSession = _visit(DEPARTMENT_STORE, STORE_NPC, 0, { RED_POTION: 10 })
	var price: int = Assets.item(RED_POTION).get_sell_price(4)
	harness.send(session, ShopPackets.shop_sell(ItemData.Tab.USE, 1, RED_POTION, 4))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(replies[0], InventoryPackets.inventory_operation(ItemData.Tab.USE, { 1: [RED_POTION, 6] }))
	assert_eq(replies[1], CharacterPackets.stat_changed({ "meso": price }))
	assert_eq(replies[2], _result(ShopPackets.OK))
	assert_eq(replies[3]["buy_back"], [{ "item_id": RED_POTION, "count": 4, "price": price }])
	assert_eq(price, 20, "5 mesos each")
	harness.send(session, ShopPackets.shop_buy_back(0))
	replies = harness.step(session)
	assert_eq(session.character.inventory.count_item(RED_POTION), 10)
	assert_eq(session.character.stats.meso, 0)
	assert_eq(replies[2], _result(ShopPackets.OK))
	assert_eq(replies[3]["buy_back"], [])


func test_quest_items_cannot_be_sold() -> void:
	var session: ClientSession = _visit(DEPARTMENT_STORE, STORE_NPC, 0, { 4000000: 1 })
	harness.send(session, ShopPackets.shop_sell(ItemData.Tab.ETC, 1, 4000000, 1))
	assert_eq(harness.step(session), [_result(ShopPackets.UNKNOWN_ERROR)] as Array[Dictionary])


func test_recharging_stars() -> void:
	var session: ClientSession = _visit(DEPARTMENT_STORE, STORE_NPC, 1000, { SUBI: 100 })
	harness.send(session, ShopPackets.shop_recharge(1))
	var replies: Array[Dictionary] = harness.step(session)
	# 400 missing × 0.3 a star = 120 mesos.
	var expected: Array[Dictionary] = [
		InventoryPackets.inventory_operation(ItemData.Tab.USE, { 1: [SUBI, 500] }),
		CharacterPackets.stat_changed({ "meso": 880 }),
		_result(ShopPackets.OK),
	]
	assert_eq(replies, expected)
	harness.send(session, ShopPackets.shop_recharge(1))
	assert_eq(harness.step(session), [_result(ShopPackets.UNKNOWN_ERROR)] as Array[Dictionary], "already full")


## An emptied star stack keeps its slot, so the shop refills it from 0.
func test_recharging_an_emptied_stack() -> void:
	var session: ClientSession = _visit(DEPARTMENT_STORE, STORE_NPC, 1000, { SUBI: 1 })
	session.character.inventory.take(ItemData.Tab.USE, 1, 1, true)
	assert_eq(session.character.inventory.tabs[ItemData.Tab.USE][1], [SUBI, 0], "the stack stays, empty")
	harness.send(session, ShopPackets.shop_recharge(1))
	var replies: Array[Dictionary] = harness.step(session)
	# 500 missing × 0.3 a star = 150 mesos.
	assert_eq(replies[0], InventoryPackets.inventory_operation(ItemData.Tab.USE, { 1: [SUBI, 500] }))
	assert_eq(replies[1], CharacterPackets.stat_changed({ "meso": 850 }))
	assert_eq(replies[2], _result(ShopPackets.OK))


func test_closing_the_shop_ignores_later_requests() -> void:
	var session: ClientSession = _visit(DEPARTMENT_STORE, STORE_NPC, 1000)
	harness.send(session, ShopPackets.shop_close())
	harness.send(session, ShopPackets.shop_buy(0, RED_POTION, 1))
	assert_eq(harness.step(session), [] as Array[Dictionary])
	assert_eq(session.character.shop_npc, 0)
	assert_eq(session.character.stats.meso, 1000)


func test_map_change_closes_the_shop() -> void:
	var session: ClientSession = _visit(DEPARTMENT_STORE, STORE_NPC, 1000)
	harness.server.set_field(session, Helpers.HENESYS)
	harness.step(session)
	Helpers.enter(harness, session, Helpers.HENESYS)
	assert_eq(session.character.shop_npc, 0)


func test_opening_storage() -> void:
	var session: ClientSession = _visit(PARK, KEEPER, 0)
	assert_eq(session.character.storage_npc, KEEPER)
	harness.send(session, Helpers.talk(PARK, KEEPER))
	assert_eq(harness.step(session), [] as Array[Dictionary], "already open")
	var reopened: ClientSession = harness.join("Second", PARK)
	harness.send(reopened, Helpers.talk(PARK, KEEPER))
	var expected: Dictionary = StoragePackets.storage_result(
		StoragePackets.OPENED,
		{ "npc_id": KEEPER, "slots": StorageRules.DEFAULT_SLOTS, "mesos": 0, "items": { } },
	)
	assert_eq(harness.step(reopened), [expected] as Array[Dictionary])


func test_storing_an_item_takes_the_fee() -> void:
	var session: ClientSession = _visit(PARK, KEEPER, 500, { RED_POTION: 5 })
	harness.send(session, StoragePackets.storage_put(ItemData.Tab.USE, 1, RED_POTION, 3))
	var replies: Array[Dictionary] = harness.step(session)
	var expected: Array[Dictionary] = [
		InventoryPackets.inventory_operation(ItemData.Tab.USE, { 1: [RED_POTION, 2] }),
		CharacterPackets.stat_changed({ "meso": 400 }),
		StoragePackets.storage_result(
			StoragePackets.PUT_DONE,
			{
				"npc_id": KEEPER,
				"slots": StorageRules.DEFAULT_SLOTS,
				"mesos": 0,
				"items": { ItemData.Tab.USE: [[RED_POTION, 3]] },
			},
		),
	]
	assert_eq(replies, expected)


func test_store_refusals() -> void:
	var session: ClientSession = _visit(PARK, KEEPER, 50, { RED_POTION: 5, 4000000: 1 })
	harness.send(session, StoragePackets.storage_put(ItemData.Tab.USE, 1, RED_POTION, 1))
	var no_fee: Dictionary = StoragePackets.storage_result(StoragePackets.NO_FEE, { "fee": 100 })
	assert_eq(harness.step(session), [no_fee] as Array[Dictionary])
	session.character.stats.meso = 500
	harness.send(session, StoragePackets.storage_put(ItemData.Tab.ETC, 1, 4000000, 1))
	var unknown: Array[Dictionary] = [StoragePackets.storage_result(StoragePackets.UNKNOWN_ERROR)]
	assert_eq(harness.step(session), unknown, "quest items")
	session.character.storage["slots"] = 1
	(session.character.storage["items"] as Dictionary)[ItemData.Tab.ETC] = [[4000001, 1]]
	harness.send(session, StoragePackets.storage_put(ItemData.Tab.USE, 1, RED_POTION, 1))
	assert_eq(harness.step(session), [StoragePackets.storage_result(StoragePackets.FULL)] as Array[Dictionary])
	assert_eq(session.character.stats.meso, 500)


func test_taking_an_item_back() -> void:
	var session: ClientSession = _visit(PARK, KEEPER, 0)
	(session.character.storage["items"] as Dictionary)[ItemData.Tab.USE] = [[RED_POTION, 5]]
	harness.send(session, StoragePackets.storage_get(ItemData.Tab.USE, 0, 2))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(replies[0], InventoryPackets.inventory_operation(ItemData.Tab.USE, { 1: [RED_POTION, 2] }))
	assert_eq(int(replies[1]["code"]), StoragePackets.GOT, "no get fee: no meso change")
	assert_eq(session.character.storage["items"], { ItemData.Tab.USE: [[RED_POTION, 3]] })
	harness.send(session, StoragePackets.storage_get(ItemData.Tab.USE, 0, 9))
	harness.step(session)
	assert_eq(session.character.storage["items"], { }, "an emptied tab goes away")
	assert_eq(session.character.inventory.count_item(RED_POTION), 5)
	harness.send(session, StoragePackets.storage_get(ItemData.Tab.USE, 0, 1))
	assert_eq(int(harness.step(session)[0]["code"]), StoragePackets.UNKNOWN_ERROR)


func test_storage_mesos() -> void:
	var session: ClientSession = _visit(PARK, KEEPER, 1000)
	harness.send(session, StoragePackets.storage_mesos(-300))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(replies[0], CharacterPackets.stat_changed({ "meso": 700 }))
	assert_eq(int(replies[1]["code"]), StoragePackets.MESOS_DONE)
	assert_eq(int(session.character.storage["mesos"]), 300)
	harness.send(session, StoragePackets.storage_mesos(301))
	assert_eq(int(harness.step(session)[0]["code"]), StoragePackets.UNKNOWN_ERROR, "more than stored")
	harness.send(session, StoragePackets.storage_mesos(-701))
	assert_eq(int(harness.step(session)[0]["code"]), StoragePackets.NO_MESOS, "more than held")
	harness.send(session, StoragePackets.storage_mesos(0))
	assert_eq(int(harness.step(session)[0]["code"]), StoragePackets.UNKNOWN_ERROR)
	harness.send(session, StoragePackets.storage_mesos(300))
	harness.step(session)
	assert_eq(session.character.stats.meso, 1000)


func test_storage_sort_and_close() -> void:
	var session: ClientSession = _visit(PARK, KEEPER, 0)
	(session.character.storage["items"] as Dictionary)[ItemData.Tab.USE] = [[2000003, 1], [RED_POTION, 2]]
	harness.send(session, StoragePackets.storage_sort())
	var sorted: Dictionary = harness.step(session)[0]
	assert_eq(int(sorted["code"]), StoragePackets.SORTED)
	assert_eq(sorted["items"], { ItemData.Tab.USE: [[RED_POTION, 2], [2000003, 1]] })
	harness.send(session, StoragePackets.storage_close())
	harness.send(session, StoragePackets.storage_sort())
	assert_eq(harness.step(session), [] as Array[Dictionary])
	assert_eq(session.character.storage_npc, 0)
