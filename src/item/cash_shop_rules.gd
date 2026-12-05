## The Cash Shop's shared rules and wire codes (decomp/spec/login-and-channels.md "Cash Shop"): the actions and
## events of [constant Packet.CASH_SHOP] / [constant Packet.CASH_SHOP_EVENT], the per-account limit, the cooldown
## commodities' record key and the data key an expiring item keeps its end in. The shop itself (points, locker,
## purchases) lives on the server ([ServerCashShop]); the catalog is [method CashShopData.get_catalog].
class_name CashShopRules
extends RefCounted

## Client → server actions ([constant Packet.CASH_SHOP]).
enum Action {
	ENTER = 0,
	LEAVE = 1,
	BALANCE = 2,
	BUY = 3,
	TO_INVENTORY = 4,
	TO_LOCKER = 5,
	DELETE = 6,
	## Opening Mystery Fashion Crates in the field ([ServerCrates]).
	OPEN_CRATE = 7,
	## Aurora Stamps ([ServerAurora]): a Deco item traded for a stamp; a stamp / coupon script item used.
	EXCHANGE_STAMP = 8,
	USE_STAMP_ITEM = 9,
	## A palette on a Deco item ([ServerPalettes]).
	USE_PALETTE = 10,
	## The account's bought count of a limited commodity ("sn").
	BOUGHT_COUNT = 11,
	## A picked color sent from the palette picker window ("palette_slot", "deco_slot", "mode", "dye").
	PICK_PALETTE_COLOR = 12,
}

## Server → client events ([constant Packet.CASH_SHOP_EVENT]).
enum Event {
	STAGE = 0,
	BALANCE = 1,
	LOCKER = 2,
	BOUGHT = 3,
	BUY_FAILED = 4,
	TO_INVENTORY = 5,
	TO_LOCKER = 6,
	DELETED = 7,
	REFUSED = 8,
	MOVE_FAILED = 9,
	EXPIRED = 10,
	CRATE_RESULT = 11,
	CRATE_FAILED = 12,
	PALETTE_RESULT = 13,
	PALETTE_FAILED = 14,
	## A limited commodity's bought count for the account ("sn", "bought").
	BOUGHT_COUNT = 15,
}
## Whose count a limited commodity keeps ([method get_limit_kind]).
enum LimitKind {
	NONE,
	ACCOUNT,
	WORLD,
	CHARACTER,
}
## A commodity "Limit" of 3: at most "LimitMax" per account.
const LIMIT_PER_ACCOUNT: int = 3
## A commodity "Limit" of 4 or 5 with a "LimitQuestID": at most "LimitMax", counted in that QuestEx record's
## [constant COUNT_KEY] (login-and-channels.md "Purchase limits"; the live packages since CW v2.0.0).
const LIMIT_BY_RECORD: Array[int] = [4, 5]
const COUNT_KEY: String = "count"
## QuestEx ids that are world records, shared by the account's characters in a world; the others are a character's.
const WORLD_RECORDS: Array[Vector2i] = [Vector2i(18000, 18999), Vector2i(500000, 519999)]
## The QuestEx key a cooldown commodity keeps its last purchase in (Unix seconds; the format is M).
const LAST_BUY_KEY: String = "lastBuy"
## The data key an expiring item keeps its end in (unix ms).
const EXPIRE_KEY: String = "expire"


## Whether QuestEx [param quest_id] is a world record.
static func is_world_record(quest_id: int) -> bool:
	for span: Vector2i in WORLD_RECORDS:
		if quest_id >= span.x and quest_id <= span.y:
			return true
	return false


## Which purchase limit [param commodity] has.
static func get_limit_kind(commodity: Dictionary) -> LimitKind:
	var limit: int = int(commodity.get("Limit", 0))
	if limit == LIMIT_PER_ACCOUNT:
		return LimitKind.ACCOUNT
	var quest_id: int = int(commodity.get("LimitQuestID", 0))
	if limit in LIMIT_BY_RECORD and quest_id > 0:
		return LimitKind.WORLD if is_world_record(quest_id) else LimitKind.CHARACTER
	return LimitKind.NONE


## How many of a record-limited [param commodity] were bought (QuestEx [param ex]'s count).
static func get_record_count(ex: Dictionary, commodity: Dictionary) -> int:
	var values: Dictionary = QuestRecords.parse_ex(str(ex.get(int(commodity.get("LimitQuestID", 0)), "")))
	return int(str(values.get(COUNT_KEY, "0")))


## How many more of a record-limited [param commodity] can be bought ("LimitMax" − the count, at least 0).
static func get_record_left(ex: Dictionary, commodity: Dictionary) -> int:
	return maxi(int(commodity.get("LimitMax", 1)) - get_record_count(ex, commodity), 0)


## When a cooldown commodity can be bought again (Unix seconds; QuestEx [param ex]'s lastBuy + its "cooldown" hours),
## 0 when it has no cooldown or was never bought.
static func get_available_at(ex: Dictionary, commodity: Dictionary) -> int:
	var hours: int = int(commodity.get("cooldown", 0))
	if hours <= 0:
		return 0
	var values: Dictionary = QuestRecords.parse_ex(str(ex.get(int(commodity.get("cooldownQuestID", 0)), "")))
	var last: String = str(values.get(LAST_BUY_KEY, ""))
	return int(last) + hours * 3600 if last.is_valid_int() else 0


## Whether a cooldown commodity was bought less than its "cooldown" hours ago (QuestEx [param ex]'s lastBuy).
static func is_cooling_down(ex: Dictionary, commodity: Dictionary, now: int) -> bool:
	var hours: int = int(commodity.get("cooldown", 0))
	if hours <= 0:
		return false
	var values: Dictionary = QuestRecords.parse_ex(str(ex.get(int(commodity.get("cooldownQuestID", 0)), "")))
	var last: String = str(values.get(LAST_BUY_KEY, ""))
	return not last.is_empty() and now - int(last) < hours * 3600
