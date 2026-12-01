## Player shops (server/server_player_shops.gd, social.md "Player shops and
## hired merchants"): the permit and map checks, listings while setting up,
## opening, visitors buying bundles with the 3% fee, the sold log, banning,
## closing with unsold items back (or to the Mailbox).
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
## The Field West of Amherst: a map that allows shops ("personalShop").
const SHOP_MAP: int = 1000
const PERMIT: int = 5140000
const SPECIAL_PERMIT: int = 5140005
const EVENT: int = Packet.PLAYER_SHOP_EVENT
const ETC: int = ItemData.Tab.ETC

var harness: Harness
var seller: ClientSession
var buyer: ClientSession
var other: ClientSession
var permit_slot: int = 0
var shell_slot: int = 0


func before_each() -> void:
	harness = Harness.new()
	var joined: Array[ClientSession] = Social.join_all(
		harness,
		["Seller", "Buyer", "Other"],
		SHOP_MAP,
		10000,
	)
	seller = joined[0]
	buyer = joined[1]
	other = joined[2]
	permit_slot = Social.give(seller, PERMIT)
	shell_slot = Social.give(seller, Social.SNAIL_SHELL, 100)


func everyone() -> Array[ClientSession]:
	return [seller, buyer, other]


func act(from: ClientSession, action: int, extra: Dictionary = { }) -> Array:
	return Social.exchange(harness, from, PlayerShopPackets.player_shop(action, extra), everyone())


func create(title: String = "Cheap shells", slot: int = -1) -> Array:
	return act(
		seller,
		PlayerShopPackets.CREATE,
		{ "slot": permit_slot if slot < 0 else slot, "title": title },
	)


func add(bundles: int, per_bundle: int, price: int, slot: int = -1, tab: int = ETC) -> Array:
	return act(
		seller,
		PlayerShopPackets.ADD,
		{
			"tab": tab,
			"slot": shell_slot if slot < 0 else slot,
			"bundles": bundles,
			"per_bundle": per_bundle,
			"price": price,
		},
	)


## A shop with 5 bundles of 10 shells at 1000 each, open, the buyer inside.
func open_with_buyer() -> void:
	create()
	add(5, 10, 1000)
	act(seller, PlayerShopPackets.OPEN)
	act(buyer, PlayerShopPackets.ENTER, { "shop_id": 1 })


func buy(index: int, bundles: int, from: ClientSession = null) -> Array:
	return act(
		buyer if from == null else from,
		PlayerShopPackets.BUY,
		{ "index": index, "bundles": bundles },
	)


func refusal(messages: Array) -> int:
	return int(
		Social.event(messages, EVENT, PlayerShopPackets.EVENT_ENTER_FAILED).get("reason", -1)
	)


func result_of(messages: Array) -> int:
	return int(Social.event(messages, EVENT, PlayerShopPackets.EVENT_RESULT).get("result", -1))


func listings_of(messages: Array) -> Array:
	return Social.event(messages, EVENT, PlayerShopPackets.EVENT_LISTINGS).get("listings", [])


func balloon(messages: Array) -> Dictionary:
	return Harness.first_op(messages, Packet.MINI_ROOM_BALLOON).get("balloon", { })


func test_create_opens_a_shop_in_setup_with_the_permits_listings() -> void:
	var replies: Array = create()
	var entered: Dictionary = Social.event(replies[0], EVENT, PlayerShopPackets.EVENT_ENTERED)
	assert_eq(int(entered["state"]), PlayerShops.SETUP)
	assert_eq(int(entered["max_listings"]), 12)
	assert_eq(int(entered["slot"]), 0)
	assert_eq(entered["sold"], [])
	assert_eq(
		balloon(replies[1]),
		{
			"kind": MiniRoomPackets.PLAYER_SHOP,
			"room_id": 1,
			"title": "Cheap shells",
			"permit": PERMIT,
			"open": false,
			"users": 0,
			"max": 3,
		},
	)
	assert_true(harness.server.player_shops.is_in_shop(seller))
	assert_snapshot("social/player_shop_create", Social.scrub(replies, everyone()))


func test_permits_set_the_listing_limit() -> void:
	assert_eq(
		PlayerShops.PERMIT_LISTINGS,
		{ 5140000: 12, 5140001: 18, 5140002: 18, 5140003: 18, 5140004: 18, 5140005: 24 },
	)
	var slot: int = Social.give(seller, SPECIAL_PERMIT)
	var replies: Array = create("Big", slot)
	assert_eq(
		int(Social.event(replies[0], EVENT, PlayerShopPackets.EVENT_ENTERED)["max_listings"]),
		24,
	)


func test_a_map_without_personal_shops_is_not_here() -> void:
	var town: ClientSession = harness.join("Towner", Harness.HENESYS)
	var slot: int = Social.give(town, PERMIT)
	harness.send(
		town,
		PlayerShopPackets.player_shop(PlayerShopPackets.CREATE, { "slot": slot, "title": "x" }),
	)
	var replies: Array[Dictionary] = harness.step(town)
	assert_eq(refusal(replies), PlayerShopPackets.NOT_HERE)


func test_create_needs_a_permit_and_a_title() -> void:
	assert_eq(refusal(create("Shells", 9)[0]), PlayerShopPackets.UNABLE, "empty slot")
	assert_eq(refusal(create("   ")[0]), PlayerShopPackets.UNABLE, "blank title")
	assert_false(harness.server.player_shops.is_in_shop(seller))


func test_the_title_is_trimmed_and_cut_to_50() -> void:
	var replies: Array = create("  " + "t".repeat(60) + "  ")
	assert_eq(str(balloon(replies[1])["title"]), "t".repeat(50))


func test_create_while_in_a_shop_or_trading_is_unable() -> void:
	create()
	assert_eq(refusal(create()[0]), PlayerShopPackets.UNABLE)
	var permit: int = Social.give(buyer, PERMIT)
	harness.send(buyer, TradePackets.trade(TradePackets.INVITE, { "character_id": other.character.id }))
	Social.drain(harness, everyone())
	var replies: Array = act(buyer, PlayerShopPackets.CREATE, { "slot": permit, "title": "x" })
	assert_eq(refusal(replies[1]), PlayerShopPackets.UNABLE)


func test_adding_a_listing_takes_the_items_and_lists_them() -> void:
	create()
	var replies: Array = add(3, 10, 500)
	assert_eq(seller.character.inventory.count_item(Social.SNAIL_SHELL), 70)
	assert_eq(
		listings_of(replies[0]),
		[{ "item": [Social.SNAIL_SHELL, 10], "bundles": 3, "price": 500 }],
	)
	assert_eq(
		Harness.first_op(replies[0], Packet.INVENTORY_OPERATION)["slots"][shell_slot],
		[Social.SNAIL_SHELL, 70],
	)


func test_listing_more_than_held_or_bad_numbers_is_refused() -> void:
	create()
	assert_eq(result_of(add(11, 10, 5)[0]), PlayerShopPackets.RESULT_STATE, "110 of 100")
	assert_eq(result_of(add(0, 10, 5)[0]), PlayerShopPackets.RESULT_STATE, "no bundles")
	assert_eq(result_of(add(1, 10, 0)[0]), PlayerShopPackets.RESULT_STATE, "free")
	assert_eq(result_of(add(1, 0, 5)[0]), PlayerShopPackets.RESULT_STATE, "empty bundle")
	assert_eq(result_of(add(1, 1, 5, 29)[0]), PlayerShopPackets.RESULT_STATE, "empty slot")
	assert_eq(
		result_of(add(2, 1, PlayerShops.MAX_TOTAL_PRICE)[0]),
		PlayerShopPackets.RESULT_STATE,
		"over the total price cap",
	)
	assert_eq(seller.character.inventory.count_item(Social.SNAIL_SHELL), 100)


func test_untradable_items_cannot_be_listed() -> void:
	var slot: int = Social.give(seller, Social.QUEST_SHELL, 5)
	create()
	assert_eq(result_of(add(1, 1, 5, slot)[0]), PlayerShopPackets.RESULT_CANT_TRADE)


func test_rechargeables_and_equipment_list_as_one_whole_bundle() -> void:
	var stars: int = Social.give(seller, Social.SUBI, 400)
	var sword: Dictionary = seller.character.inventory.add(Social.SWORD, 1, 1, { "incPAD": 17 })
	create()
	var replies: Array = add(4, 2, 50, stars, ItemData.Tab.USE)
	assert_eq(listings_of(replies[0])[0], { "item": [Social.SUBI, 400], "bundles": 1, "price": 50 })
	replies = add(3, 3, 900, int(sword.keys()[0]), ItemData.Tab.EQUIP)
	assert_eq(
		listings_of(replies[0])[1],
		{ "item": [Social.SWORD, 1, { "incPAD": 17 }], "bundles": 1, "price": 900 },
	)


func test_the_permits_listing_limit_is_enforced() -> void:
	create()
	for index: int in 12:
		add(1, 1, 10)
	assert_eq(result_of(add(1, 1, 10)[0]), PlayerShopPackets.RESULT_STATE)
	assert_eq(seller.character.inventory.count_item(Social.SNAIL_SHELL), 88)


func test_take_back_returns_a_listing_while_setting_up() -> void:
	create()
	add(2, 5, 10)
	var replies: Array = act(seller, PlayerShopPackets.TAKE_BACK, { "index": 0 })
	assert_eq(listings_of(replies[0]), [])
	assert_eq(seller.character.inventory.count_item(Social.SNAIL_SHELL), 100)


func test_open_needs_a_listing_and_shows_the_open_balloon() -> void:
	create()
	assert_eq(act(seller, PlayerShopPackets.OPEN)[0], [] as Array[Dictionary])
	add(1, 1, 10)
	var replies: Array = act(seller, PlayerShopPackets.OPEN)
	assert_eq(
		Social.event(replies[0], EVENT, PlayerShopPackets.EVENT_STATE),
		PlayerShopPackets.player_shop_event(PlayerShopPackets.EVENT_STATE, { "state": PlayerShops.OPEN }),
	)
	assert_true(bool(balloon(replies[2])["open"]))
	# Listings are frozen once open.
	assert_eq(result_of(add(1, 1, 10)[0]), PlayerShopPackets.RESULT_STATE)
	assert_eq(act(seller, PlayerShopPackets.TAKE_BACK, { "index": 0 })[0], [] as Array[Dictionary])


func test_a_shop_in_setup_cannot_be_entered() -> void:
	create()
	add(1, 1, 10)
	assert_eq(
		refusal(act(buyer, PlayerShopPackets.ENTER, { "shop_id": 1 })[1]),
		PlayerShopPackets.CLOSED,
	)
	assert_eq(
		refusal(act(buyer, PlayerShopPackets.ENTER, { "shop_id": 5 })[1]),
		PlayerShopPackets.CLOSED,
	)


func test_entering_seats_a_visitor_and_tells_the_others() -> void:
	create()
	add(5, 10, 1000)
	act(seller, PlayerShopPackets.OPEN)
	var replies: Array = act(buyer, PlayerShopPackets.ENTER, { "shop_id": 1 })
	var entered: Dictionary = Social.event(replies[1], EVENT, PlayerShopPackets.EVENT_ENTERED)
	assert_eq(int(entered["slot"]), 1)
	assert_false(entered.has("sold"), "only the owner sees the sold log")
	var seat: Dictionary = Social.event(replies[0], EVENT, PlayerShopPackets.EVENT_SEAT)
	assert_eq(str(seat["user"]["name"]), "Buyer")
	assert_eq(int(balloon(replies[2])["users"]), 1)
	assert_snapshot("social/player_shop_enter", Social.scrub(replies, everyone()))


func test_a_fourth_visitor_finds_the_shop_full() -> void:
	open_with_buyer()
	var fourth: ClientSession = harness.join("Fourth", SHOP_MAP)
	var fifth: ClientSession = harness.join("Fifth", SHOP_MAP)
	for session: ClientSession in [other, fourth]:
		harness.send(session, PlayerShopPackets.player_shop(PlayerShopPackets.ENTER, { "shop_id": 1 }))
	harness.tick()
	harness.send(fifth, PlayerShopPackets.player_shop(PlayerShopPackets.ENTER, { "shop_id": 1 }))
	assert_eq(refusal(harness.step(fifth)), PlayerShopPackets.FULL)


func test_buying_pays_the_owner_minus_three_percent() -> void:
	open_with_buyer()
	var replies: Array = buy(0, 2)
	assert_eq(buyer.character.inventory.count_item(Social.SNAIL_SHELL), 20)
	assert_eq(buyer.character.stats.meso, 8000)
	assert_eq(seller.character.stats.meso, 10000 + 2000 - 60)
	assert_eq(result_of(replies[1]), PlayerShopPackets.RESULT_BOUGHT)
	assert_eq(listings_of(replies[1])[0]["bundles"], 3)
	var sold: Dictionary = Social.event(replies[0], EVENT, PlayerShopPackets.EVENT_SOLD)
	assert_eq(
		sold,
		PlayerShopPackets.player_shop_event(
			PlayerShopPackets.EVENT_SOLD,
			{
				"sold": [
					{
						"buyer": "Buyer",
						"item_id": Social.SNAIL_SHELL,
						"quantity": 20,
						"price": 2000,
					}
				],
				"total_sales": 2000,
				"total_received": 1940,
			},
		),
	)
	assert_snapshot("social/player_shop_buy", Social.scrub(replies, everyone()))


func test_shop_fee_is_three_percent_rounded_down() -> void:
	assert_eq(ServerPlayerShops.get_fee(33), 0)
	assert_eq(ServerPlayerShops.get_fee(34), 1)
	assert_eq(ServerPlayerShops.get_fee(1000), 30)
	assert_eq(ServerPlayerShops.get_fee(999_999), 29_999)


func test_buying_more_than_listed_is_sold_out() -> void:
	open_with_buyer()
	assert_eq(result_of(buy(0, 6)[1]), PlayerShopPackets.RESULT_SOLD_OUT)
	assert_eq(result_of(buy(0, 0)[1]), PlayerShopPackets.RESULT_SOLD_OUT)
	buy(0, 5)
	assert_eq(result_of(buy(0, 1)[1]), PlayerShopPackets.RESULT_SOLD_OUT, "the listing stays at 0")
	assert_eq(result_of(buy(1, 1)[1]), PlayerShopPackets.RESULT_STATE, "no such listing")


func test_buying_without_the_mesos_is_refused() -> void:
	open_with_buyer()
	buyer.character.stats.meso = 999
	assert_eq(result_of(buy(0, 1)[1]), PlayerShopPackets.RESULT_NO_MESOS)
	assert_eq(buyer.character.stats.meso, 999)


func test_the_owners_meso_cap_blocks_a_sale() -> void:
	open_with_buyer()
	seller.character.stats.meso = ServerCharacter.MESO_CAP - 100
	assert_eq(result_of(buy(0, 1)[1]), PlayerShopPackets.RESULT_SELLER_CAP)


func test_a_full_inventory_blocks_a_purchase() -> void:
	open_with_buyer()
	Social.fill_tab(buyer, ETC, Social.BLUE_SHELL)
	assert_eq(result_of(buy(0, 1)[1]), PlayerShopPackets.RESULT_FULL)
	assert_eq(buyer.character.stats.meso, 10000)


func test_a_second_one_of_a_kind_item_is_refused() -> void:
	var helmet: int = Social.give(seller, Social.ZAKUM_HELMET)
	Social.give(buyer, Social.ZAKUM_HELMET)
	create()
	add(1, 1, 10, helmet, ItemData.Tab.EQUIP)
	act(seller, PlayerShopPackets.OPEN)
	act(buyer, PlayerShopPackets.ENTER, { "shop_id": 1 })
	assert_eq(result_of(buy(0, 1)[1]), PlayerShopPackets.RESULT_FULL)


func test_the_owner_cannot_buy() -> void:
	open_with_buyer()
	assert_eq(buy(0, 1, seller)[0], [] as Array[Dictionary])


func test_shop_chat_reaches_every_seat() -> void:
	open_with_buyer()
	var replies: Array = act(buyer, PlayerShopPackets.CHAT, { "text": "how much?" })
	var expected: Dictionary = PlayerShopPackets.player_shop_event(
		PlayerShopPackets.EVENT_CHAT,
		{ "slot": 1, "name": "Buyer", "text": "how much?" },
	)
	assert_eq(replies[0], [expected])
	assert_eq(replies[1], [expected])
	assert_eq(replies[2], [] as Array[Dictionary])


func test_a_banned_visitor_is_put_out_and_cannot_return() -> void:
	open_with_buyer()
	var replies: Array = act(seller, PlayerShopPackets.BAN, { "slot": 1 })
	assert_eq(
		Social.event(replies[1], EVENT, PlayerShopPackets.EVENT_CLOSED),
		PlayerShopPackets.player_shop_event(
			PlayerShopPackets.EVENT_CLOSED,
			{ "reason": PlayerShopPackets.BANNED },
		),
	)
	assert_false(harness.server.player_shops.is_in_shop(buyer))
	assert_eq(
		refusal(act(buyer, PlayerShopPackets.ENTER, { "shop_id": 1 })[1]),
		PlayerShopPackets.BANNED,
	)


func test_a_visitor_leaving_frees_its_seat() -> void:
	open_with_buyer()
	var replies: Array = act(buyer, PlayerShopPackets.LEAVE)
	assert_eq(
		int(Social.event(replies[1], EVENT, PlayerShopPackets.EVENT_CLOSED)["reason"]),
		PlayerShopPackets.LEFT,
	)
	assert_eq(
		Social.event(replies[0], EVENT, PlayerShopPackets.EVENT_SEAT),
		PlayerShopPackets.player_shop_event(
			PlayerShopPackets.EVENT_SEAT,
			{ "slot": 1, "user": { }, "name": "Buyer" },
		),
	)
	assert_eq(int(balloon(replies[2])["users"]), 0)


func test_closing_returns_unsold_items_and_sends_visitors_out() -> void:
	open_with_buyer()
	buy(0, 2)
	var replies: Array = act(seller, PlayerShopPackets.CLOSE)
	assert_eq(seller.character.inventory.count_item(Social.SNAIL_SHELL), 80)
	assert_eq(
		int(Social.event(replies[0], EVENT, PlayerShopPackets.EVENT_CLOSED)["reason"]),
		PlayerShopPackets.LEFT,
	)
	assert_eq(
		int(Social.event(replies[1], EVENT, PlayerShopPackets.EVENT_CLOSED)["reason"]),
		PlayerShopPackets.CLOSED_BY_OWNER,
	)
	assert_eq(Harness.first_op(replies[2], Packet.MINI_ROOM_BALLOON)["balloon"], { })
	assert_false(harness.server.player_shops.is_in_shop(buyer))
	assert_false(harness.server.player_shops.is_in_shop(seller))


func test_unsold_items_that_dont_fit_go_to_the_mailbox() -> void:
	create()
	add(1, 30, 10)
	# The shells' own stack is full too, so nothing has room.
	seller.character.inventory.tabs[ETC][shell_slot] = [Social.SNAIL_SHELL, 200]
	Social.fill_tab(seller, ETC, Social.BLUE_SHELL)
	var replies: Array = act(seller, PlayerShopPackets.CLOSE)
	assert_eq(seller.character.mail.size(), 1)
	var mail: Dictionary = seller.character.mail[0]
	assert_eq(int(mail["type"]), Mail.TYPE_ITEM)
	assert_eq(str(mail["sender"]), "Fredrick")
	assert_eq(str(mail["title"]), "Unsold Store Items")
	assert_eq(int(mail["item_id"]), Social.SNAIL_SHELL)
	assert_eq(int(mail["count"]), 30)
	var listed: Dictionary = Harness.first_op(replies[0], Packet.MAIL_LIST)
	assert_true(bool(listed["append"]))


func test_a_hit_closes_the_owners_shop() -> void:
	open_with_buyer()
	harness.send(seller, CombatPackets.user_hit(1))
	harness.tick()
	assert_false(harness.server.player_shops.is_in_shop(seller))
	assert_eq(
		int(Social.event(Harness.take(buyer), EVENT, PlayerShopPackets.EVENT_CLOSED)["reason"]),
		PlayerShopPackets.CLOSED_BY_OWNER,
	)
	# The owner hears leave reason 8 (social.md "Player shops" 10) and has its unsold items back.
	assert_eq(
		Social.event(Harness.take(seller), EVENT, PlayerShopPackets.EVENT_CLOSED),
		PlayerShopPackets.player_shop_event(
			PlayerShopPackets.EVENT_CLOSED,
			{ "reason": PlayerShopPackets.ATTACKED },
		),
	)
	assert_eq(PlayerShopPackets.ATTACKED, 8)
	assert_eq(seller.character.inventory.count_item(Social.SNAIL_SHELL), 100)


func test_a_hit_closes_a_shop_still_being_set_up() -> void:
	create()
	Social.drain(harness, everyone())
	harness.send(seller, CombatPackets.user_hit(1))
	harness.tick()
	assert_false(harness.server.player_shops.is_in_shop(seller))
	assert_eq(
		int(Social.event(Harness.take(seller), EVENT, PlayerShopPackets.EVENT_CLOSED)["reason"]),
		PlayerShopPackets.ATTACKED,
	)


func test_a_hit_visitor_leaves_the_shop_which_stays_open() -> void:
	open_with_buyer()
	Social.drain(harness, everyone())
	harness.send(buyer, CombatPackets.user_hit(1))
	harness.tick()
	assert_false(harness.server.player_shops.is_in_shop(buyer))
	assert_true(harness.server.player_shops.is_in_shop(seller), "the shop stays")
	assert_eq(
		Social.event(Harness.take(buyer), EVENT, PlayerShopPackets.EVENT_CLOSED),
		PlayerShopPackets.player_shop_event(
			PlayerShopPackets.EVENT_CLOSED,
			{ "reason": PlayerShopPackets.ATTACKED },
		),
	)
	var to_seller: Array[Dictionary] = Harness.take(seller)
	assert_eq(
		Social.event(to_seller, EVENT, PlayerShopPackets.EVENT_SEAT),
		PlayerShopPackets.player_shop_event(
			PlayerShopPackets.EVENT_SEAT,
			{ "slot": 1, "user": { }, "name": "Buyer" },
		),
	)
	assert_eq(Social.events(to_seller, EVENT, PlayerShopPackets.EVENT_CLOSED), [] as Array[Dictionary])


## A missed or guarded hit is no hit: the shop stays.
func test_a_miss_leaves_the_shop_open() -> void:
	open_with_buyer()
	harness.send(seller, CombatPackets.user_hit(0, CombatPackets.HIT_RESULT_MISS))
	harness.send(buyer, CombatPackets.user_hit(0, CombatPackets.HIT_RESULT_GUARD))
	harness.tick()
	assert_true(harness.server.player_shops.is_in_shop(seller))
	assert_true(harness.server.player_shops.is_in_shop(buyer))


func test_leaving_the_map_closes_the_shop() -> void:
	open_with_buyer()
	harness.server.set_field(seller, Harness.HENESYS)
	harness.send(seller, TransferPackets.enter_field(Harness.HENESYS))
	harness.tick()
	assert_false(harness.server.player_shops.is_in_shop(buyer))
	assert_eq(seller.character.inventory.count_item(Social.SNAIL_SHELL), 100)
