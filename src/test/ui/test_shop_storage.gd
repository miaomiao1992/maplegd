## The NPC shop (ui/shop_window.gd, UIShop.tscn) and storage
## (ui/storage_window.gd, Storage.tscn) windows filled from the in-memory
## server's own messages: Raymond's shop (SHOP_OPEN) with the fixture
## character's items on the sell side, and Mr. Lee's storage after putting
## items and mesos in (STORAGE_RESULT).
extends "res://test/fixtures/cw_test.gd"

const UiHelpers: GDScript = preload("res://test/ui/ui_helpers.gd")
const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")
## Raymond (Henesys' general store) and Mr. Lee (Henesys' storage keeper).
const SHOP_NPC: int = 232
const STORAGE_NPC: int = 220

var _character: Dictionary


func before_all() -> void:
	super()
	UiFixtures.redirect_options()


func after_all() -> void:
	UiFixtures.restore_options()


func before_each() -> void:
	_character = UiFixtures.make_character()


func _session() -> ClientSession:
	return _character["session"]


func _shop_message() -> Dictionary:
	ServerShops.open(_session(), SHOP_NPC)
	return ServerHarness.first_op(ServerHarness.take(_session()), Packet.SHOP_OPEN)


func _open_shop(message: Dictionary) -> ShopWindow:
	var shop: ShopWindow = ShopWindow.create()
	shop.npc_id = int(message["npc_id"])
	shop.goods = message["goods"]
	shop.buy_back = message.get("buy_back", [])
	shop.town_background = int(message.get("town_background", 0))
	shop.inventory = _character["inventory"]
	shop.stats = _character["stats"]
	await UiFixtures.show(self, shop)
	shop.refresh()
	await wait_process_frames(1)
	return shop


func test_shop_message_lists_goods() -> void:
	var message: Dictionary = _shop_message()
	assert_false(message.is_empty(), "the server opens the shop")
	assert_gt((message["goods"] as Array).size(), 0)
	assert_snapshot("ui/shop/raymond_goods", message["goods"])


func test_shop_look() -> void:
	var shop: ShopWindow = await _open_shop(_shop_message())
	var summary: String = "size %dx%d\n" % [shop.size.x, shop.size.y]
	assert_snapshot("ui/shop/raymond", summary + UiHelpers.summarize(shop))


func test_shop_shows_mesos() -> void:
	var shop: ShopWindow = await _open_shop(_shop_message())
	var mesos: String = TextFormat.group_digits(1234567)
	assert_true(UiHelpers.shows_text(shop, mesos), "the mesos as %s" % mesos)


func test_shop_with_buy_back() -> void:
	var message: Dictionary = _shop_message()
	var buy_back: Array = [{ "item_id": 4000000, "count": 12, "price": 12 }]
	var shop: ShopWindow = await _open_shop(message)
	shop.set_lists(message["goods"], buy_back)
	await wait_process_frames(1)
	assert_snapshot("ui/shop/raymond_buy_back", UiHelpers.summarize(shop))


## The slot of [param item_id] in the fixture inventory's [param tab].
func _slot_of(tab: int, item_id: int) -> int:
	var slots: Dictionary = (_character["inventory"] as Dictionary)[tab]
	for slot: int in slots:
		if int(slots[slot][0]) == item_id:
			return slot
	return 0


func _storage_message() -> Dictionary:
	var harness: RefCounted = _character["harness"]
	ServerStorage.open(_session(), STORAGE_NPC)
	ServerHarness.take(_session())
	var red_potion: int = _slot_of(ItemData.Tab.USE, 2000000)
	harness.send(_session(), StoragePackets.storage_put(ItemData.Tab.USE, red_potion, 2000000, 10))
	harness.step(_session())
	var etc: int = _slot_of(ItemData.Tab.ETC, 4000000)
	harness.send(_session(), StoragePackets.storage_put(ItemData.Tab.ETC, etc, 4000000, 12))
	harness.send(_session(), StoragePackets.storage_mesos(-5000))
	var last: Dictionary = { }
	for message: Dictionary in harness.step(_session()):
		if int(message["op"]) == Packet.STORAGE_RESULT:
			last = message
	return last


func test_storage_look() -> void:
	var message: Dictionary = _storage_message()
	assert_false(message.is_empty(), "the server answers the puts")
	var storage: StorageWindow = StorageWindow.create()
	storage.inventory = _character["inventory"]
	storage.stats = _character["stats"]
	storage.set_contents(message)
	await UiFixtures.show(self, storage)
	storage.refresh()
	await wait_process_frames(1)
	assert_eq(storage.npc_id, STORAGE_NPC)
	var summary: String = "size %dx%d\n" % [storage.size.x, storage.size.y]
	assert_snapshot("ui/storage/mr_lee", summary + UiHelpers.summarize(storage))


func test_empty_storage_look() -> void:
	ServerStorage.open(_session(), STORAGE_NPC)
	var message: Dictionary = ServerHarness.first_op(
		ServerHarness.take(_session()),
		Packet.STORAGE_RESULT,
	)
	var storage: StorageWindow = StorageWindow.create()
	storage.inventory = _character["inventory"]
	storage.stats = _character["stats"]
	storage.set_contents(message)
	await UiFixtures.show(self, storage)
	assert_snapshot("ui/storage/empty", UiHelpers.summarize(storage))
