## Trades between two characters in one map (server/server_trades.gd,
## social.md "Trade"): invite, accept / decline, offers, confirm, the swap
## with its 5% meso fee, cancels and the all-or-nothing checks.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
const ETC: int = ItemData.Tab.ETC
const USE: int = ItemData.Tab.USE
const EQUIP: int = ItemData.Tab.EQUIP

var harness: Harness
var alice: ClientSession
var bob: ClientSession


func before_each() -> void:
	harness = Harness.new()
	var joined: Array[ClientSession] = Social.join_all(
		harness,
		["Alice", "Bob"],
		Harness.HENESYS,
		1000,
	)
	alice = joined[0]
	bob = joined[1]


## Alice invites Bob; returns [alice's replies, bob's replies].
func invite(target: ClientSession = null) -> Array:
	var target_id: int = (target if target != null else bob).character.id
	return Social.exchange(
		harness,
		alice,
		TradePackets.trade(TradePackets.INVITE, { "character_id": target_id }),
		[alice, bob],
	)


## Alice invites Bob and Bob accepts; every reply is drained.
func open_trade() -> void:
	invite()
	harness.send(bob, TradePackets.trade(TradePackets.ACCEPT, { "trade_id": 1 }))
	Social.drain(harness, [alice, bob])


func put_item(
	session: ClientSession,
	slot: int,
	item_id: int,
	quantity: int,
	tab: int = ETC,
) -> Array:
	var message: Dictionary = TradePackets.trade(
		TradePackets.PUT_ITEM,
		{ "tab": tab, "slot": slot, "item_id": item_id, "quantity": quantity, "cell": -1 },
	)
	return Social.exchange(harness, session, message, [alice, bob])


func put_mesos(session: ClientSession, amount: int) -> Array:
	return Social.exchange(
		harness,
		session,
		TradePackets.trade(TradePackets.PUT_MESOS, { "amount": amount }),
		[alice, bob],
	)


func confirm(session: ClientSession) -> Array:
	return Social.exchange(harness, session, TradePackets.trade(TradePackets.CONFIRM), [alice, bob])


func trade_events(messages: Array, action: int) -> Array[Dictionary]:
	return Social.events(messages, Packet.TRADE_EVENT, action)


func result_of(messages: Array) -> int:
	var found: Dictionary = Social.event(messages, Packet.TRADE_EVENT, TradePackets.EVENT_RESULT)
	return int(found.get("result", -1))


func test_invite_opens_the_inviters_room_and_invites_the_target() -> void:
	var replies: Array = invite()
	assert_eq(replies[0], [TradePackets.trade_event(TradePackets.EVENT_OPENED, { "partner": { } })])
	assert_eq(
		replies[1],
		[TradePackets.trade_event(TradePackets.EVENT_INVITED, { "trade_id": 1, "name": "Alice" })],
	)
	assert_true(harness.server.trades.is_trading(alice), "the inviter waits in its room")
	assert_false(harness.server.trades.is_trading(bob), "the invitee isn't in it yet")


func test_inviting_yourself_is_not_found() -> void:
	var replies: Array = invite(alice)
	assert_eq(Harness.ops(replies[0]), [Packet.TRADE_EVENT, Packet.TRADE_EVENT])
	var refused: Dictionary = trade_events(replies[0], TradePackets.EVENT_REFUSED)[0]
	assert_eq(int(refused["reason"]), TradePackets.REFUSED_NOT_FOUND)
	assert_true(harness.server.trades.is_trading(alice), "the room stays open alone")


func test_inviting_someone_in_another_map_is_not_found() -> void:
	var carol: ClientSession = harness.join("Carol", Social.OTHER_MAP)
	Social.drain(harness, [alice, bob, carol])
	var replies: Array = invite(carol)
	var refused: Dictionary = trade_events(replies[0], TradePackets.EVENT_REFUSED)[0]
	assert_eq(int(refused["reason"]), TradePackets.REFUSED_NOT_FOUND)
	assert_eq(Harness.take(carol), [] as Array[Dictionary])


func test_inviting_a_busy_target_names_it() -> void:
	var carol: ClientSession = harness.join("Carol")
	Social.drain(harness, [alice, bob, carol])
	# Bob waits in his own room (an invitee with a pending invite isn't busy).
	harness.send(bob, TradePackets.trade(TradePackets.INVITE, { "character_id": carol.character.id }))
	Social.drain(harness, [alice, bob, carol])
	var replies: Array = invite()
	assert_eq(
		trade_events(replies[0], TradePackets.EVENT_REFUSED),
		[
			TradePackets.trade_event(
				TradePackets.EVENT_REFUSED,
				{ "reason": TradePackets.REFUSED_BUSY, "name": "Bob" },
			),
		],
	)
	assert_eq(trade_events(replies[1], TradePackets.EVENT_INVITED), [] as Array[Dictionary])


func test_inviting_while_already_trading_is_refused_later() -> void:
	invite()
	var replies: Array = invite()
	assert_eq(
		replies[0],
		[TradePackets.trade_event(TradePackets.EVENT_REFUSED, { "reason": TradePackets.REFUSED_LATER })],
	)
	assert_eq(replies[1], [] as Array[Dictionary])


func test_accept_opens_both_rooms_with_the_partner() -> void:
	invite()
	var replies: Array = Social.exchange(
		harness,
		bob,
		TradePackets.trade(TradePackets.ACCEPT, { "trade_id": 1 }),
		[alice, bob],
	)
	var joined: Dictionary = trade_events(replies[0], TradePackets.EVENT_JOINED)[0]
	var opened: Dictionary = trade_events(replies[1], TradePackets.EVENT_OPENED)[0]
	assert_eq(str(joined["partner"]["name"]), "Bob")
	assert_eq(str(opened["partner"]["name"]), "Alice")
	assert_eq(opened["partner"]["look"], alice.character.get_look())
	assert_true(harness.server.trades.is_trading(bob))
	assert_snapshot("social/trade_accept", Social.scrub(replies, [alice, bob]))


func test_accepting_an_unknown_trade_is_refused_later() -> void:
	var replies: Array = Social.exchange(
		harness,
		bob,
		TradePackets.trade(TradePackets.ACCEPT, { "trade_id": 42 }),
		[alice, bob],
	)
	assert_eq(
		replies[1],
		[TradePackets.trade_event(TradePackets.EVENT_REFUSED, { "reason": TradePackets.REFUSED_LATER })],
	)


func test_accepting_a_started_trade_again_is_refused() -> void:
	var carol: ClientSession = harness.join("Carol")
	Social.drain(harness, [alice, bob, carol])
	open_trade()
	harness.send(carol, TradePackets.trade(TradePackets.ACCEPT, { "trade_id": 1 }))
	var replies: Array[Dictionary] = harness.step(carol)
	assert_eq(
		int(trade_events(replies, TradePackets.EVENT_REFUSED)[0]["reason"]),
		TradePackets.REFUSED_LATER,
	)
	assert_false(harness.server.trades.is_trading(carol))


func test_accepting_after_the_inviter_left_the_map_is_refused() -> void:
	invite()
	harness.server.set_field(alice, Social.OTHER_MAP)
	harness.send(alice, TransferPackets.enter_field(Social.OTHER_MAP))
	harness.tick()
	# Leaving the map ended the inviter's trade.
	assert_false(harness.server.trades.is_trading(alice))
	harness.send(bob, TradePackets.trade(TradePackets.ACCEPT, { "trade_id": 1 }))
	var replies: Array[Dictionary] = harness.step(bob)
	var refused: Array[Dictionary] = trade_events(replies, TradePackets.EVENT_REFUSED)
	assert_eq(int(refused[0]["reason"]), TradePackets.REFUSED_LATER)


func test_decline_tells_the_inviter_and_keeps_its_room() -> void:
	invite()
	var replies: Array = Social.exchange(
		harness,
		bob,
		TradePackets.trade(
			TradePackets.DECLINE,
			{ "trade_id": 1, "reason": TradePackets.REFUSED_DECLINED },
		),
		[alice, bob],
	)
	assert_eq(
		replies[0],
		[
			TradePackets.trade_event(
				TradePackets.EVENT_REFUSED,
				{ "reason": TradePackets.REFUSED_DECLINED, "name": "Bob" },
			),
		],
	)
	assert_eq(replies[1], [] as Array[Dictionary])
	assert_true(harness.server.trades.is_trading(alice))


func test_decline_passes_not_accepting_and_busy_reasons() -> void:
	for reason: int in [TradePackets.REFUSED_NOT_ACCEPTING, TradePackets.REFUSED_BUSY]:
		harness = Harness.new()
		var joined: Array[ClientSession] = Social.join_all(harness, ["Alice", "Bob"])
		alice = joined[0]
		bob = joined[1]
		invite()
		var replies: Array = Social.exchange(
			harness,
			bob,
			TradePackets.trade(TradePackets.DECLINE, { "trade_id": 1, "reason": reason }),
			[alice, bob],
		)
		assert_eq(int(replies[0][0]["reason"]), reason)


func test_decline_with_an_unknown_reason_reads_as_declined() -> void:
	invite()
	var replies: Array = Social.exchange(
		harness,
		bob,
		TradePackets.trade(TradePackets.DECLINE, { "trade_id": 1, "reason": 99 }),
		[alice, bob],
	)
	assert_eq(int(replies[0][0]["reason"]), TradePackets.REFUSED_DECLINED)


func test_decline_after_accepting_does_nothing() -> void:
	open_trade()
	var replies: Array = Social.exchange(
		harness,
		bob,
		TradePackets.trade(TradePackets.DECLINE, { "trade_id": 1 }),
		[alice, bob],
	)
	assert_eq(replies, [[] as Array[Dictionary], [] as Array[Dictionary]])


func test_putting_an_item_takes_it_from_the_inventory_and_shows_both_sides() -> void:
	var slot: int = Social.give(alice, Social.SNAIL_SHELL, 10)
	open_trade()
	var replies: Array = put_item(alice, slot, Social.SNAIL_SHELL, 4)
	assert_eq(alice.character.inventory.count_item(Social.SNAIL_SHELL), 6)
	var own: Dictionary = trade_events(replies[0], TradePackets.EVENT_ITEM)[0]
	var theirs: Dictionary = trade_events(replies[1], TradePackets.EVENT_ITEM)[0]
	assert_true(bool(own["own"]))
	assert_false(bool(theirs["own"]))
	assert_eq(int(own["cell"]), 0)
	assert_eq(theirs["item"], [Social.SNAIL_SHELL, 4])
	assert_snapshot("social/trade_put_item", replies)


func test_put_quantity_is_clamped_to_the_stack() -> void:
	var slot: int = Social.give(alice, Social.SNAIL_SHELL, 3)
	open_trade()
	var replies: Array = put_item(alice, slot, Social.SNAIL_SHELL, 50)
	assert_eq(trade_events(replies[1], TradePackets.EVENT_ITEM)[0]["item"], [Social.SNAIL_SHELL, 3])
	assert_false(alice.character.inventory.has(Social.SNAIL_SHELL))
	# The emptied slot goes out as count 0.
	var operation: Dictionary = Harness.first_op(replies[0], Packet.INVENTORY_OPERATION)
	assert_eq(operation["slots"][slot], [Social.SNAIL_SHELL, 0])


func test_put_quantity_below_one_offers_one() -> void:
	var slot: int = Social.give(alice, Social.SNAIL_SHELL, 3)
	open_trade()
	var replies: Array = put_item(alice, slot, Social.SNAIL_SHELL, 0)
	assert_eq(trade_events(replies[1], TradePackets.EVENT_ITEM)[0]["item"], [Social.SNAIL_SHELL, 1])


func test_a_rechargeable_stack_goes_in_whole() -> void:
	var slot: int = Social.give(alice, Social.SUBI, 300)
	open_trade()
	var replies: Array = put_item(alice, slot, Social.SUBI, 1, USE)
	assert_eq(trade_events(replies[1], TradePackets.EVENT_ITEM)[0]["item"], [Social.SUBI, 300])
	assert_false(alice.character.inventory.has(Social.SUBI))


func test_items_fill_the_first_free_cell_unless_one_is_named() -> void:
	var slot: int = Social.give(alice, Social.SNAIL_SHELL, 10)
	open_trade()
	harness.send(
		alice,
		TradePackets.trade(
			TradePackets.PUT_ITEM,
			{ "tab": ETC, "slot": slot, "item_id": Social.SNAIL_SHELL, "quantity": 1, "cell": 4 },
		),
	)
	var first: Array[Dictionary] = harness.step(alice)
	# The same cell again is taken, so the first free one (0) is used.
	harness.send(
		alice,
		TradePackets.trade(
			TradePackets.PUT_ITEM,
			{ "tab": ETC, "slot": slot, "item_id": Social.SNAIL_SHELL, "quantity": 1, "cell": 4 },
		),
	)
	var second: Array[Dictionary] = harness.step(alice)
	assert_eq(int(trade_events(first, TradePackets.EVENT_ITEM)[0]["cell"]), 4)
	assert_eq(int(trade_events(second, TradePackets.EVENT_ITEM)[0]["cell"]), 0)


func test_the_tenth_item_finds_no_cell() -> void:
	var slot: int = Social.give(alice, Social.SNAIL_SHELL, 20)
	open_trade()
	for index: int in 9:
		put_item(alice, slot, Social.SNAIL_SHELL, 1)
	var replies: Array = put_item(alice, slot, Social.SNAIL_SHELL, 1)
	assert_eq(replies, [[] as Array[Dictionary], [] as Array[Dictionary]])
	assert_eq(alice.character.inventory.count_item(Social.SNAIL_SHELL), 11)


func test_untradable_or_mismatched_items_are_ignored() -> void:
	var quest_slot: int = Social.give(alice, Social.QUEST_SHELL, 1)
	var blocked_slot: int = Social.give(alice, Social.BLOCKED_USE, 1)
	var shell_slot: int = Social.give(alice, Social.SNAIL_SHELL, 1)
	open_trade()
	var quiet: Array = [[] as Array[Dictionary], [] as Array[Dictionary]]
	assert_eq(put_item(alice, quest_slot, Social.QUEST_SHELL, 1), quiet, "quest item")
	assert_eq(put_item(alice, blocked_slot, Social.BLOCKED_USE, 1, USE), quiet, "trade-blocked")
	assert_eq(put_item(alice, shell_slot, Social.BLUE_SHELL, 1), quiet, "wrong item id")
	assert_eq(put_item(alice, 0, Social.SNAIL_SHELL, 1), quiet, "slot 0")
	assert_eq(alice.character.inventory.count_item(Social.QUEST_SHELL), 1)


func test_is_tradable_checks_trade_block_quest_and_account_sharing() -> void:
	assert_true(ServerTrades.is_tradable(Assets.item(Social.SNAIL_SHELL)))
	assert_true(ServerTrades.is_tradable(Assets.item(Social.ZAKUM_HELMET)))
	assert_false(ServerTrades.is_tradable(Assets.item(Social.QUEST_SHELL)))
	assert_false(ServerTrades.is_tradable(Assets.item(Social.BLOCKED_USE)))


func test_items_cannot_be_offered_before_the_partner_joins() -> void:
	var slot: int = Social.give(alice, Social.SNAIL_SHELL, 5)
	invite()
	var replies: Array = put_item(alice, slot, Social.SNAIL_SHELL, 1)
	assert_eq(replies[0], [] as Array[Dictionary])
	assert_eq(alice.character.inventory.count_item(Social.SNAIL_SHELL), 5)


func test_putting_mesos_takes_them_and_shows_the_running_total() -> void:
	open_trade()
	put_mesos(alice, 300)
	var replies: Array = put_mesos(alice, 200)
	assert_eq(alice.character.stats.meso, 500)
	assert_eq(
		trade_events(replies[0], TradePackets.EVENT_MESOS),
		[TradePackets.trade_event(TradePackets.EVENT_MESOS, { "own": true, "amount": 500 })],
	)
	assert_eq(
		trade_events(replies[1], TradePackets.EVENT_MESOS),
		[TradePackets.trade_event(TradePackets.EVENT_MESOS, { "own": false, "amount": 500 })],
	)
	assert_eq(int(Harness.first_op(replies[0], Packet.STAT_CHANGED)["stats"]["meso"]), 500)


func test_meso_offers_beyond_what_is_held_or_not_positive_are_ignored() -> void:
	open_trade()
	var quiet: Array = [[] as Array[Dictionary], [] as Array[Dictionary]]
	assert_eq(put_mesos(alice, 1001), quiet)
	assert_eq(put_mesos(alice, 0), quiet)
	assert_eq(put_mesos(alice, -5), quiet)
	assert_eq(alice.character.stats.meso, 1000)


func test_offers_are_locked_after_pressing_trade() -> void:
	var slot: int = Social.give(alice, Social.SNAIL_SHELL, 5)
	open_trade()
	confirm(alice)
	var quiet: Array = [[] as Array[Dictionary], [] as Array[Dictionary]]
	assert_eq(put_item(alice, slot, Social.SNAIL_SHELL, 1), quiet)
	assert_eq(put_mesos(alice, 10), quiet)
	assert_eq(confirm(alice), quiet, "a second press does nothing")


func test_first_confirm_tells_only_the_partner() -> void:
	open_trade()
	var replies: Array = confirm(alice)
	assert_eq(replies[0], [] as Array[Dictionary])
	assert_eq(replies[1], [TradePackets.trade_event(TradePackets.EVENT_PARTNER_CONFIRMED)])


func test_completed_trade_swaps_items_and_mesos_minus_the_fee() -> void:
	var shell_slot: int = Social.give(alice, Social.SNAIL_SHELL, 10)
	var potion_slot: int = Social.give(bob, Social.RED_POTION, 20)
	open_trade()
	put_item(alice, shell_slot, Social.SNAIL_SHELL, 10)
	put_mesos(alice, 1000)
	put_item(bob, potion_slot, Social.RED_POTION, 5, USE)
	put_mesos(bob, 19)
	confirm(alice)
	var replies: Array = confirm(bob)
	assert_eq(alice.character.inventory.count_item(Social.RED_POTION), 5)
	assert_eq(alice.character.inventory.count_item(Social.SNAIL_SHELL), 0)
	assert_eq(bob.character.inventory.count_item(Social.SNAIL_SHELL), 10)
	assert_eq(bob.character.inventory.count_item(Social.RED_POTION), 15)
	# 5% of 1000 is 50; 5% of 19 rounds down to 0.
	assert_eq(alice.character.stats.meso, 19)
	assert_eq(bob.character.stats.meso, 1000 - 19 + 950)
	assert_eq(
		Social.event(replies[0], Packet.TRADE_EVENT, TradePackets.EVENT_RESULT),
		TradePackets.trade_event(
			TradePackets.EVENT_RESULT,
			{ "result": TradePackets.RESULT_SUCCESS, "offered": 19, "received": 19 },
		),
	)
	assert_eq(
		Social.event(replies[1], Packet.TRADE_EVENT, TradePackets.EVENT_RESULT),
		TradePackets.trade_event(
			TradePackets.EVENT_RESULT,
			{ "result": TradePackets.RESULT_SUCCESS, "offered": 1000, "received": 950 },
		),
	)
	assert_false(harness.server.trades.is_trading(alice))
	assert_false(harness.server.trades.is_trading(bob))
	assert_snapshot("social/trade_complete", replies)


func test_a_trade_with_nothing_offered_still_succeeds() -> void:
	open_trade()
	confirm(bob)
	var replies: Array = confirm(alice)
	assert_eq(result_of(replies[0]), TradePackets.RESULT_SUCCESS)
	assert_eq(result_of(replies[1]), TradePackets.RESULT_SUCCESS)
	assert_eq(Harness.ops(replies[0]), [Packet.TRADE_EVENT])


func test_equipment_keeps_its_own_stats_across_a_trade() -> void:
	var stats: Dictionary = { "incSTR": 3, "tuc": 7 }
	var changed: Dictionary = alice.character.inventory.add(Social.SWORD, 1, 1, stats)
	var slot: int = int(changed.keys()[0])
	open_trade()
	put_item(alice, slot, Social.SWORD, 1, EQUIP)
	confirm(alice)
	confirm(bob)
	var held: Array = bob.character.inventory.tabs[EQUIP].values()
	assert_eq(held.size(), 1)
	assert_eq(held[0], [Social.SWORD, 1, stats])


func test_fee_is_a_flat_five_percent_rounded_down() -> void:
	var table: Dictionary = { }
	for amount: int in [0, 1, 19, 20, 21, 39, 40, 100, 999, 1000, 123456, 499_999_999_999]:
		table[amount] = ServerTrades.get_fee(amount)
	assert_eq(ServerTrades.get_fee(19), 0)
	assert_eq(ServerTrades.get_fee(20), 1)
	assert_eq(ServerTrades.get_fee(1000), 50)
	assert_snapshot("social/trade_fee_table", table)


func test_cancel_gives_everything_back() -> void:
	var slot: int = Social.give(alice, Social.SNAIL_SHELL, 10)
	open_trade()
	put_item(alice, slot, Social.SNAIL_SHELL, 4)
	put_mesos(alice, 250)
	var replies: Array = Social.exchange(
		harness,
		alice,
		TradePackets.trade(TradePackets.CANCEL),
		[alice, bob],
	)
	assert_eq(alice.character.inventory.count_item(Social.SNAIL_SHELL), 10)
	assert_eq(alice.character.stats.meso, 1000)
	assert_eq(result_of(replies[0]), TradePackets.RESULT_LEFT)
	assert_eq(result_of(replies[1]), TradePackets.RESULT_PARTNER_CANCELED)
	assert_false(harness.server.trades.is_trading(alice))
	assert_false(harness.server.trades.is_trading(bob))
	assert_snapshot("social/trade_cancel", replies)


func test_cancel_before_the_invitee_joined_tells_only_the_inviter() -> void:
	invite()
	var replies: Array = Social.exchange(
		harness,
		alice,
		TradePackets.trade(TradePackets.CANCEL),
		[alice, bob],
	)
	assert_eq(result_of(replies[0]), TradePackets.RESULT_LEFT)
	assert_eq(replies[1], [] as Array[Dictionary])


func test_leaving_the_map_cancels_and_tells_the_partner_moved() -> void:
	var slot: int = Social.give(bob, Social.SNAIL_SHELL, 3)
	open_trade()
	put_item(bob, slot, Social.SNAIL_SHELL, 3)
	harness.server.set_field(bob, Social.OTHER_MAP)
	harness.send(bob, TransferPackets.enter_field(Social.OTHER_MAP))
	harness.tick()
	var to_alice: Array[Dictionary] = Harness.take(alice)
	assert_eq(result_of(to_alice), TradePackets.RESULT_MOVED)
	assert_eq(bob.character.inventory.count_item(Social.SNAIL_SHELL), 3)
	assert_false(harness.server.trades.is_trading(alice))


func test_disconnecting_cancels_the_trade() -> void:
	open_trade()
	put_mesos(alice, 100)
	harness.server.disconnect_client(bob)
	harness.tick()
	assert_eq(result_of(Harness.take(alice)), TradePackets.RESULT_MOVED)
	assert_eq(alice.character.stats.meso, 1000)


func test_dying_cancels_the_trade() -> void:
	open_trade()
	put_mesos(bob, 400)
	harness.send(bob, CombatPackets.user_hit(9999))
	harness.tick()
	assert_eq(result_of(Harness.take(alice)), TradePackets.RESULT_CANCELED)
	assert_eq(result_of(Harness.take(bob)), TradePackets.RESULT_LEFT)
	assert_eq(bob.character.stats.meso, 1000)


func test_a_full_inventory_fails_the_whole_trade() -> void:
	var slot: int = Social.give(alice, Social.SNAIL_SHELL, 5)
	Social.fill_tab(bob, ETC, Social.BLUE_SHELL)
	# Bob's own stacks of Blue Snail Shell are full singles of slotMax 200, so
	# one more Snail Shell has no slot.
	open_trade()
	put_item(alice, slot, Social.SNAIL_SHELL, 5)
	put_mesos(alice, 500)
	confirm(alice)
	var replies: Array = confirm(bob)
	assert_eq(result_of(replies[0]), TradePackets.RESULT_FAILED)
	assert_eq(result_of(replies[1]), TradePackets.RESULT_FAILED)
	assert_eq(alice.character.inventory.count_item(Social.SNAIL_SHELL), 5)
	assert_eq(alice.character.stats.meso, 1000)
	assert_eq(bob.character.stats.meso, 1000)
	assert_false(harness.server.trades.is_trading(bob))


func test_a_second_one_of_a_kind_item_fails_the_trade() -> void:
	var slot: int = Social.give(alice, Social.ZAKUM_HELMET, 1)
	Social.give(bob, Social.ZAKUM_HELMET, 1)
	open_trade()
	put_item(alice, slot, Social.ZAKUM_HELMET, 1, EQUIP)
	confirm(alice)
	var replies: Array = confirm(bob)
	assert_eq(result_of(replies[0]), TradePackets.RESULT_ONE_OF_A_KIND)
	assert_eq(result_of(replies[1]), TradePackets.RESULT_ONE_OF_A_KIND)
	assert_true(alice.character.inventory.has(Social.ZAKUM_HELMET))


func test_passing_the_meso_cap_fails_the_trade() -> void:
	bob.character.stats.meso = ServerCharacter.MESO_CAP - 100
	open_trade()
	put_mesos(alice, 1000)
	confirm(alice)
	var replies: Array = confirm(bob)
	assert_eq(result_of(replies[1]), TradePackets.RESULT_MESO_CAP)
	assert_eq(alice.character.stats.meso, 1000)


func test_room_chat_reaches_both_sides_trimmed_to_70() -> void:
	open_trade()
	var text: String = "x".repeat(80)
	var replies: Array = Social.exchange(
		harness,
		bob,
		TradePackets.trade(TradePackets.CHAT, { "text": text }),
		[alice, bob],
	)
	assert_eq(
		replies[0],
		[
			TradePackets.trade_event(
				TradePackets.EVENT_CHAT,
				{ "own": false, "name": "Bob", "text": "x".repeat(70) },
			),
		],
	)
	assert_true(bool(replies[1][0]["own"]))


func test_empty_room_chat_is_dropped() -> void:
	open_trade()
	var replies: Array = Social.exchange(
		harness,
		bob,
		TradePackets.trade(TradePackets.CHAT, { "text": "" }),
		[alice, bob],
	)
	assert_eq(replies, [[] as Array[Dictionary], [] as Array[Dictionary]])


func test_chat_while_waiting_alone_reaches_the_inviter() -> void:
	invite()
	var replies: Array = Social.exchange(
		harness,
		alice,
		TradePackets.trade(TradePackets.CHAT, { "text": "hi" }),
		[alice, bob],
	)
	assert_eq(replies[0].size(), 1)
	assert_eq(replies[1], [] as Array[Dictionary])


## Only a character in a room of its own is busy: a pending invite isn't one,
## so a second inviter's invite reaches it too.
func test_a_pending_invitee_can_be_invited_again() -> void:
	var carol: ClientSession = harness.join("Carol")
	Social.drain(harness, [alice, bob, carol])
	harness.send(carol, TradePackets.trade(TradePackets.INVITE, { "character_id": bob.character.id }))
	Social.drain(harness, [alice, bob, carol])
	var replies: Array = invite()
	assert_eq(trade_events(replies[0], TradePackets.EVENT_REFUSED), [] as Array[Dictionary])
	assert_eq(int(trade_events(replies[1], TradePackets.EVENT_INVITED)[0]["trade_id"]), 2)


## A returned offer goes straight back to its owner, past the meso cap if need
## be, so it is never lost (d3f83f5).
func test_a_returned_meso_offer_comes_back_in_full_past_the_cap() -> void:
	open_trade()
	put_mesos(alice, 250)
	alice.character.stats.meso = ServerCharacter.MESO_CAP
	Social.exchange(harness, alice, TradePackets.trade(TradePackets.CANCEL), [alice, bob])
	assert_eq(alice.character.stats.meso, ServerCharacter.MESO_CAP + 250)


## A session on account [param account_id] (not the local admin) trade-restricted until [param until].
func _restrict(session: ClientSession, until: int, account_id: int = 7) -> void:
	session.account_id = account_id
	session.account_data[TradeRestriction.ACCOUNT_KEY] = until


## The account's "restricted until" time (items.md "Dropping an item on the field", v2.0.0) decides alone: while
## it lies ahead a level-200 character can't start or join a trade; once it passed, or without one, a level-10
## character trades (the clone has no level + hours rule beside it).
func test_a_restricted_account_cannot_trade_until_its_time() -> void:
	GameServer.unix_time_override = 1000.0
	alice.character.stats.level = 200
	_restrict(alice, 1600)
	var replies: Array = invite()
	assert_eq(
		Harness.with_op(replies[0], Packet.TRADE_EVENT),
		[
			TradePackets.trade_event(TradePackets.EVENT_REFUSED, { "reason": TradePackets.REFUSED_RESTRICTED }),
		] as Array[Dictionary],
	)
	assert_eq(Harness.with_op(replies[1], Packet.TRADE_EVENT), [] as Array[Dictionary], "nobody is invited")
	assert_false(harness.server.trades.is_trading(alice))
	# The time passed: the same account trades.
	GameServer.unix_time_override = 1600.0
	assert_false(ServerTrades.is_restricted(alice))
	replies = invite()
	assert_eq(Social.events(replies[1], Packet.TRADE_EVENT, TradePackets.EVENT_INVITED).size(), 1)
	GameServer.unix_time_override = -1.0


func test_a_restricted_invitee_cannot_join() -> void:
	GameServer.unix_time_override = 1000.0
	_restrict(bob, 1001)
	invite()
	var replies: Array = Social.exchange(
		harness,
		bob,
		TradePackets.trade(TradePackets.ACCEPT, { "trade_id": 1 }),
		[alice, bob],
	)
	assert_eq(
		replies[1],
		[TradePackets.trade_event(TradePackets.EVENT_REFUSED, { "reason": TradePackets.REFUSED_RESTRICTED })],
	)
	assert_eq(
		replies[0],
		[
			TradePackets.trade_event(
				TradePackets.EVENT_REFUSED,
				{ "reason": TradePackets.REFUSED_NOT_ACCEPTING, "name": "Bob" },
			)
		],
	)
	assert_false(harness.server.trades.is_trading(bob))
	GameServer.unix_time_override = -1.0


## Admin accounts are never restricted (items.md: the restriction test is false for them), and an account without
## the time isn't either.
func test_admins_and_accounts_without_a_time_are_not_restricted() -> void:
	GameServer.unix_time_override = 1000.0
	assert_false(ServerTrades.is_restricted(alice), "no time set")
	_restrict(alice, 5000)
	assert_true(ServerTrades.is_restricted(alice))
	alice.account_data["gm"] = true
	assert_false(ServerTrades.is_restricted(alice), "an admin account")
	assert_eq(ServerTrades.get_restricted_until(alice), TradeRestriction.NONE)
	GameServer.unix_time_override = -1.0


## A restricted account drops only the Kerning party quest's Coupon and Pass; the refusal answers the request
## with no change.
func test_a_restricted_account_drops_only_the_excepted_items() -> void:
	GameServer.unix_time_override = 1000.0
	_restrict(alice, 2000)
	var shell_slot: int = Social.give(alice, Social.SNAIL_SHELL, 3)
	var coupon_slot: int = Social.give(alice, TradeRestriction.DROP_EXCEPTIONS[0], 2)
	var drops_before: int = alice.field.drops.size()
	harness.send(alice, InventoryPackets.item_move(ETC, shell_slot, 0, 3))
	var refused: Array[Dictionary] = harness.step(alice)
	assert_eq(refused, [InventoryPackets.inventory_operation(ETC, { }, true)] as Array[Dictionary])
	assert_eq(alice.character.inventory.count_item(Social.SNAIL_SHELL), 3)
	assert_eq(alice.field.drops.size(), drops_before)
	harness.send(alice, InventoryPackets.item_move(ETC, coupon_slot, 0, 2))
	harness.tick()
	assert_eq(alice.character.inventory.count_item(TradeRestriction.DROP_EXCEPTIONS[0]), 0)
	assert_eq(alice.field.drops.size(), drops_before + 1)
	# Once the time passed everything drops again.
	GameServer.unix_time_override = 2000.0
	harness.send(alice, InventoryPackets.item_move(ETC, shell_slot, 0, 3))
	harness.tick()
	assert_eq(alice.character.inventory.count_item(Social.SNAIL_SHELL), 0)
	GameServer.unix_time_override = -1.0


## The client hears of a running restriction with its first stage, and only then.
func test_the_restriction_is_sent_with_the_first_stage() -> void:
	GameServer.unix_time_override = 1000.0
	var stats: CharacterStats = Social.stats("Carol")
	var carol: ClientSession = harness.server.connect_client(stats, [], { })
	_restrict(carol, 4600, 8)
	harness.send(carol, TransferPackets.enter_field(Harness.HENESYS, { }))
	var entered: Array[Dictionary] = harness.step(carol)
	assert_eq(
		Harness.with_op(entered, Packet.TRADE_RESTRICTION),
		[TradePackets.trade_restriction(4600)] as Array[Dictionary],
	)
	var dave: ClientSession = harness.server.connect_client(Social.stats("Dave"), [], { })
	_restrict(dave, 900, 9)
	harness.send(dave, TransferPackets.enter_field(Harness.HENESYS, { }))
	assert_eq(Harness.with_op(harness.step(dave), Packet.TRADE_RESTRICTION), [] as Array[Dictionary], "passed")
	GameServer.unix_time_override = -1.0
