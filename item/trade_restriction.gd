## The account's trade restriction (items.md "Dropping an item on the field", the v2.0.0 part): an optional
## per-account "restricted until" time (CW's account-info `WaitUntil`) that overrides the level + hours unlock rule.
## While it lies ahead the account can't trade, and drops only the items of [constant DROP_EXCEPTIONS]; once it has
## passed, or when the account has none, nothing is restricted (the clone leaves the level + hours rule out). What
## sets the time is the server's; the clone only reads the account data field.
class_name TradeRestriction
extends RefCounted

## The account data key holding the time (unix seconds, UTC); missing or [constant NONE] for no restriction.
const ACCOUNT_KEY: String = "trade_restricted_until"
const NONE: int = 0
## The items a restricted account may still drop (`Etc/CommodityTradeBlockBuyList.img/PossibleDropItemID`: the
## Kerning party quest's Coupon and Pass).
const DROP_EXCEPTIONS: Array[int] = [4001001, 4001002]
## The notice while the time lies ahead (SP 6406, build 2026-11-18), with the time left.
const EXTENDED_TEXT: String = (
	"The trade restriction period for your account has been extended. \r\nTime remaining: %s \r\n"
	+ "See our official notice for details on this policy."
)
## The time left as hours:minutes:seconds, days folded into the hours (the format of the level + hours text, SP 6263;
## assumed for SP 6406's %s).
const TIME_LEFT_FORMAT: String = "%02d:%02d:%02d"


## How many seconds of the restriction are left at [param now] (both unix seconds); 0 when [param until] has passed
## or is [constant NONE].
static func get_seconds_left(until: int, now: int) -> int:
	return maxi(until - now, 0) if until > NONE else 0


static func is_restricted(until: int, now: int) -> bool:
	return get_seconds_left(until, now) > 0


## Whether item [param item_id] may be dropped on the field at [param now].
static func can_drop(item_id: int, until: int, now: int) -> bool:
	return not is_restricted(until, now) or item_id in DROP_EXCEPTIONS


static func format_time_left(seconds: int) -> String:
	@warning_ignore("integer_division")
	return TIME_LEFT_FORMAT % [seconds / 3600, seconds / 60 % 60, seconds % 60]


## The notice for a refused trade or drop with [param seconds_left] of the restriction left.
static func get_notice(seconds_left: int) -> String:
	return EXTENDED_TEXT % format_time_left(seconds_left)
