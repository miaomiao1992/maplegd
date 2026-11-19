## Player shops' messages (social.md "Player shops and hired merchants"; ops [constant Packet.PLAYER_SHOP],
## [constant Packet.PLAYER_SHOP_EVENT]): the request and event actions, refusals, buy results and builders.
class_name PlayerShopPackets
extends PacketBuilder

## A request's "action".
const CREATE: int = 0
const ENTER: int = 1
const LEAVE: int = 2
const CHAT: int = 3
const ADD: int = 4
const TAKE_BACK: int = 5
const OPEN: int = 6
const CLOSE: int = 7
const BUY: int = 8
const BAN: int = 9
## An event's "action".
const EVENT_ENTERED: int = 0
const EVENT_ENTER_FAILED: int = 1
const EVENT_SEAT: int = 2
const EVENT_CLOSED: int = 3
const EVENT_CHAT: int = 4
const EVENT_LISTINGS: int = 5
const EVENT_STATE: int = 6
const EVENT_SOLD: int = 7
const EVENT_RESULT: int = 8
## Enter refusals and close reasons.
const UNABLE: int = 0
const NOT_HERE: int = 1
const CLOSED: int = 2
const FULL: int = 3
const BANNED: int = 4
const LEFT: int = 5
const CLOSED_BY_OWNER: int = 6
## CW's leave reason 8 (social.md "Player shops" 10): the character was hit, so its shop closed (the owner) or it
## left the shop (a visitor).
const ATTACKED: int = 8
## A buy's "result".
const RESULT_BOUGHT: int = 0
const RESULT_SOLD_OUT: int = 1
const RESULT_NO_MESOS: int = 2
const RESULT_SELLER_CAP: int = 3
const RESULT_FULL: int = 4
const RESULT_STATE: int = 5
const RESULT_CANT_TRADE: int = 6


static func player_shop(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.PLAYER_SHOP, action, extra)


static func player_shop_event(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.PLAYER_SHOP_EVENT, action, extra)
