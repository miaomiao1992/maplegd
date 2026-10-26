## Aurora Stamps' shared rules (decomp/spec/items.md 7, 10 "Aurora Stamps"): the stamp and the stamp shop's exchange
## coupons, and whether an inventory entry can still be traded for a stamp. The exchange itself is the server's
## ([ServerAurora]).
class_name Aurora
extends RefCounted

const STAMP: int = 2430044
const PALETTE_COUPON: int = 2430045
const CLEANSER_COUPON: int = 2430046


## Whether [param entry] (an inventory entry) can still be traded for a stamp.
static func is_exchangeable(entry: Array) -> bool:
	return entry.size() > 2 and bool((entry[2] as Dictionary).get(ServerCrates.EXCHANGEABLE_KEY, false))
