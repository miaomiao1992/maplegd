## MapleChat's messages (social.md "MapleChat" 5-5a; ops [constant Packet.MAPLE_CHAT],
## [constant Packet.MAPLE_CHAT_EVENT]): the request and event actions, the results, and their builders.
class_name MapleChatPackets
extends PacketBuilder

const CREATE: int = 0
const LEAVE: int = 1
const CHAT: int = 3
const INVITE: int = 5
const ACCEPT: int = 7
const DECLINE: int = 8
## Events: the open result ("result"), the room closed for you, a line ("name", "text"), the six member records
## ("members": {"slot", "character_id", "name", "look"}), an invite ("name"), the join result ("result") and a
## declined invite ("name").
const EVENT_OPENED: int = 0
const EVENT_CLOSED: int = 1
const EVENT_LINE: int = 3
const EVENT_MEMBERS: int = 4
const EVENT_INVITE: int = 6
const EVENT_JOIN_RESULT: int = 7
const EVENT_DECLINED: int = 8
## The open and join results.
const OK: int = 0
const ALREADY_IN: int = 2
const NOT_FOUND: int = 4
const FULL: int = 5
const NO_USER: int = 7


static func maple_chat(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.MAPLE_CHAT, action, extra)


static func maple_chat_event(room_id: int, action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": Packet.MAPLE_CHAT_EVENT, "room_id": room_id, "action": action }
	message.merge(extra)
	return message
