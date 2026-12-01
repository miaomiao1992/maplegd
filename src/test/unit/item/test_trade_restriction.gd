## TradeRestriction (item/trade_restriction.gd; items.md "Dropping an item on the field", v2.0.0): the account's
## optional "restricted until" time, the items it still lets drop, and the notice with the time left.
extends GutTest

const NOW: int = 1795000000
const SNAIL_SHELL: int = 4000000


func test_no_time_means_no_restriction() -> void:
	assert_false(TradeRestriction.is_restricted(TradeRestriction.NONE, NOW))
	assert_eq(TradeRestriction.get_seconds_left(TradeRestriction.NONE, NOW), 0)
	assert_true(TradeRestriction.can_drop(SNAIL_SHELL, TradeRestriction.NONE, NOW))


func test_the_time_decides_alone() -> void:
	assert_true(TradeRestriction.is_restricted(NOW + 1, NOW), "still ahead")
	assert_eq(TradeRestriction.get_seconds_left(NOW + 90, NOW), 90)
	assert_false(TradeRestriction.is_restricted(NOW, NOW), "reached")
	assert_false(TradeRestriction.is_restricted(NOW - 5, NOW), "passed")


func test_only_the_party_quest_items_drop_while_restricted() -> void:
	assert_eq(TradeRestriction.DROP_EXCEPTIONS, [4001001, 4001002] as Array[int])
	assert_false(TradeRestriction.can_drop(SNAIL_SHELL, NOW + 60, NOW))
	assert_true(TradeRestriction.can_drop(4001001, NOW + 60, NOW))
	assert_true(TradeRestriction.can_drop(4001002, NOW + 60, NOW))
	assert_true(TradeRestriction.can_drop(SNAIL_SHELL, NOW - 60, NOW), "after the time")


func test_time_left_folds_days_into_hours() -> void:
	assert_eq(TradeRestriction.format_time_left(0), "00:00:00")
	assert_eq(TradeRestriction.format_time_left(59), "00:00:59")
	assert_eq(TradeRestriction.format_time_left(3723), "01:02:03")
	assert_eq(TradeRestriction.format_time_left(2 * 86400 + 5 * 3600 + 61), "53:01:01")


func test_the_notice_carries_the_time_left() -> void:
	assert_eq(
		TradeRestriction.get_notice(3723),
		(
			"The trade restriction period for your account has been extended. \r\nTime remaining: 01:02:03 \r\n"
			+ "See our official notice for details on this policy."
		),
	)
