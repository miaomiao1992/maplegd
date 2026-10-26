## Mini rooms' messages (social.md "Mini games"; ops [constant Packet.MINI_ROOM], [constant Packet.MINI_ROOM_EVENT],
## [constant Packet.MINI_ROOM_BALLOON]): the room kinds, request and event actions, refusals, system lines and builders.
class_name MiniRoomPackets
extends PacketBuilder

## The room kinds ("kind").
const OMOK: int = 1
const MATCH_CARDS: int = 2
## A player shop's balloon (the same balloon message).
const PLAYER_SHOP: int = 3
## A request's "action".
const CREATE: int = 0
const ENTER: int = 1
const LEAVE: int = 2
const CHAT: int = 3
const READY: int = 4
const START: int = 5
const MOVE: int = 6
const FLIP: int = 7
const TIME_OVER: int = 8
const FORFEIT: int = 9
const REQUEST: int = 10
const ANSWER: int = 11
const EXPEL: int = 12
const LEAVE_AFTER: int = 13
## REQUEST / ANSWER "kind": a draw or an undo.
const ASK_DRAW: int = 1
const ASK_UNDO: int = 2
## Events: ENTERED (the room), ENTER_FAILED "reason", SEAT "slot" "user" ({} = left; "name"), CLOSED "reason", CHAT
## "slot" "name" "text", LINE "line" "name", READY "ready", STARTED "first" ("faces"), STONE "x" "y" "color",
## MOVE_REFUSED "double_three", FLIPPED "slot" "index" "face" "result" "pairs", TURN "slot", ASKED "kind", ANSWERED
## "kind" "accept", UNDONE "count" "turn", GAME_OVER "winner" "records".
const EVENT_ENTERED: int = 0
const EVENT_ENTER_FAILED: int = 1
const EVENT_SEAT: int = 2
const EVENT_CLOSED: int = 3
const EVENT_CHAT: int = 4
const EVENT_LINE: int = 5
const EVENT_READY: int = 6
const EVENT_STARTED: int = 7
const EVENT_STONE: int = 8
const EVENT_MOVE_REFUSED: int = 9
const EVENT_FLIPPED: int = 10
const EVENT_TURN: int = 11
const EVENT_ASKED: int = 12
const EVENT_ANSWERED: int = 13
const EVENT_UNDONE: int = 14
const EVENT_GAME_OVER: int = 15
## Enter / create refusals (social.md "Mini games" 4) and close reasons.
const UNABLE: int = 0
const WRONG_PASSWORD: int = 1
const FULL: int = 2
const CLOSED: int = 3
const DEAD: int = 4
const NOT_HERE: int = 5
const LEFT: int = 10
const EXPELLED: int = 11
const CLOSED_BY_OWNER: int = 12
## The room's system lines (SP 482-496).
const LINE_STARTED: int = 0
const LINE_TURN: int = 1
const LINE_FORFEITED: int = 2
const LINE_HANDICAP: int = 3
const LINE_EXPELLED: int = 4
const LINE_LEAVE_AFTER: int = 5
const LINE_LEAVE_AFTER_CANCELED: int = 6
const LINE_MATCHED: int = 7


static func mini_room(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.MINI_ROOM, action, extra)


static func mini_room_event(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.MINI_ROOM_EVENT, action, extra)


static func mini_room_balloon(character_id: int, balloon: Dictionary) -> Dictionary:
	return { "op": Packet.MINI_ROOM_BALLOON, "character_id": character_id, "balloon": balloon.duplicate() }
