## Trade's messages (social.md "Trade"; ops [constant Packet.TRADE], [constant Packet.TRADE_EVENT]): the request
## actions, the event actions, the invite refusals and the close results, and their builders.
class_name TradePackets
extends PacketBuilder

## A request's "action".
const INVITE: int = 0
const ACCEPT: int = 1
const DECLINE: int = 2
const PUT_ITEM: int = 3
const PUT_MESOS: int = 4
const CHAT: int = 5
const CONFIRM: int = 6
const CANCEL: int = 7
## An event's "action".
const EVENT_OPENED: int = 0
const EVENT_INVITED: int = 1
const EVENT_JOINED: int = 2
const EVENT_ITEM: int = 3
const EVENT_MESOS: int = 4
const EVENT_CHAT: int = 5
const EVENT_PARTNER_CONFIRMED: int = 6
const EVENT_REFUSED: int = 7
const EVENT_RESULT: int = 8
## Invite results for the inviter (chat lines, social.md "Trade" 2): not found, busy, declined, later.
const REFUSED_NOT_FOUND: int = 1
const REFUSED_BUSY: int = 2
const REFUSED_DECLINED: int = 3
const REFUSED_LATER: int = 5
## The invitee's Trade Requests option is off, or it blacklisted the inviter (SP 457).
const REFUSED_NOT_ACCEPTING: int = 4
## Your own account is trade-restricted ([TradeRestriction]; the clone's own code).
const REFUSED_RESTRICTED: int = 6
## Why a side's room closed (social.md "Trade" 10): left by itself (no notice), canceled, canceled by the other
## side, the other side on another map, unsuccessful, one-of-a-kind, the meso limit, success.
const RESULT_LEFT: int = 2
const RESULT_CANCELED: int = 1
const RESULT_PARTNER_CANCELED: int = 3
const RESULT_MOVED: int = 11
const RESULT_FAILED: int = 13
const RESULT_ONE_OF_A_KIND: int = 14
const RESULT_MESO_CAP: int = 15
const RESULT_SUCCESS: int = 9


static func trade(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.TRADE, action, extra)


static func trade_event(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.TRADE_EVENT, action, extra)


## The account is trade-restricted until [param until] (unix seconds; [TradeRestriction]).
static func trade_restriction(until: int) -> Dictionary:
	return { "op": Packet.TRADE_RESTRICTION, "until": until }
