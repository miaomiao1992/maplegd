## The buddy list's and blacklist's messages (social.md "Buddy list"; [ServerBuddies]): the request actions, the
## result lines and their builders.
## The ops stay in [Packet], the op registry.
class_name BuddyPackets
extends PacketBuilder

## A request's "action" (buddies, then the blacklist).
const ADD: int = 0
const REPLY: int = 1
const DELETE: int = 2
const MEMO: int = 3
const MOVE: int = 4
const RENAME_GROUP: int = 5
const DELETE_GROUP: int = 6
const ORDER: int = 7
const INVISIBLE: int = 8
const FIND: int = 9
const BLACKLIST_ADD: int = 10
const BLACKLIST_DELETE: int = 11
const BLACKLIST_MEMO: int = 12
## A result line's "result".
const RESULT_SENT: int = 0
const RESULT_DECLINED: int = 1
const RESULT_LIST_FULL: int = 2
const RESULT_THEIR_LIST_FULL: int = 3
const RESULT_ALREADY_BUDDY: int = 4
const RESULT_ALREADY_WAITING: int = 5
const RESULT_SELF: int = 6
const RESULT_GM: int = 7
const RESULT_NOT_REGISTERED: int = 8
const RESULT_BLACKLISTED: int = 9
## The target's Friend Requests option is off: its client declined on its own (SP 4675).
const RESULT_NOT_ACCEPTING: int = 10


static func buddy_request(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.BUDDY_REQUEST, action, extra)


static func buddy_list(capacity: int, groups: Array, entries: Array, invisible: bool, blacklist: Array) -> Dictionary:
	return {
		"op": Packet.BUDDY_LIST,
		"capacity": capacity,
		"groups": groups.duplicate(),
		"entries": entries,
		"invisible": invisible,
		"blacklist": blacklist.duplicate(true),
	}


static func buddy_result(result: int, buddy_name: String = "") -> Dictionary:
	return { "op": Packet.BUDDY_RESULT, "result": result, "name": buddy_name }


static func buddy_invite(character_id: int, requester_name: String) -> Dictionary:
	return { "op": Packet.BUDDY_INVITE, "character_id": character_id, "name": requester_name }


static func buddy_login(buddy_name: String) -> Dictionary:
	return { "op": Packet.BUDDY_LOGIN, "name": buddy_name }


static func buddy_location(character_id: int, kind: int, map_id: int = 0, channel_name: String = "") -> Dictionary:
	return {
		"op": Packet.BUDDY_LOCATION,
		"character_id": character_id,
		"kind": kind,
		"map_id": map_id,
		"channel_name": channel_name,
	}
