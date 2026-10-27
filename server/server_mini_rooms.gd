## A channel's mini rooms (social.md "Mini rooms…", "Mini games"): Omok and Match Cards rooms opened on a map with
## a title, an optional password and the game set, the balloon over the owner that the map sees, two seats (the owner
## and one visitor), the room chat, ready / start, the moves, draw / undo requests, forfeits, expelling, "leave after
## this game", the results and each player's record. The server owns the rules ([OmokGame], [MatchCardsGame]); the
## turn timer's "time over" is accepted only from the player to move.
class_name ServerMiniRooms
extends RefCounted


## One room.
class Room:
	var id: int = 0
	var kind: int = 0
	var title: String = ""
	var password: String = ""
	## The Omok set (its piece type = id % 100) or the deck's board (0-2).
	var piece: int = 0
	var board: int = 0
	var field: ServerField
	## The seated sessions (seat 0 the owner), null for empty.
	var seats: Array[ClientSession] = []
	var visitor_ready: bool = false
	var in_game: bool = false
	var omok: OmokGame
	var cards: MatchCardsGame
	## The seat that moves first (black) in the next game: the loser of the last one (the owner at first, assumed).
	var first_seat: int = 0
	## Per seat: the undo (handicap) used this game, leave after this game, the draw asked since the last move.
	var undo_used: Array[bool] = [false, false]
	var leave_after: Array[bool] = [false, false]
	var draw_asked: Array[bool] = [false, false]
	## The request waiting for the other seat's answer: [kind, asking seat], or [].
	var pending: Array = []


	func get_seat(session: ClientSession) -> int:
		return seats.find(session)


	func count_users() -> int:
		return seats.filter(
			func(seat: ClientSession) -> bool:
				return seat != null,
		).size()


const SEATS: int = 2
const TITLE_LIMIT: int = 50
const TEXT_LIMIT: int = 70
## The records' starting points and the change per game (assumed; CW keeps the rule on its server).
const START_POINTS: int = 2000
const WIN_POINTS: int = 10
## Field limit bit 7: no mini games (social.md "Mini games" 2).
const NO_MINIGAME_LIMIT: int = 0x80

var _server: GameServer
var _rooms: Dictionary[int, Room] = { }
## character id → its room.
var _room_of: Dictionary[int, Room] = { }
var _next_id: int = 1


func _init(server: GameServer) -> void:
	_server = server


func is_in_room(session: ClientSession) -> bool:
	return session.character != null and _room_of.has(session.character.id)


## A request from [param session] ([constant Packet.MINI_ROOM]).
func handle(session: ClientSession, message: Dictionary) -> void:
	match int(message.get("action", -1)):
		MiniRoomPackets.CREATE:
			_create(session, message)
		MiniRoomPackets.ENTER:
			_enter(session, int(message.get("room_id", 0)), str(message.get("password", "")))
		MiniRoomPackets.LEAVE:
			leave(session)
		MiniRoomPackets.CHAT:
			_chat(session, str(message.get("text", "")))
		_:
			var room: Room = _room_of.get(session.character.id)
			if room != null:
				_handle_game(room, room.get_seat(session), message)


## The balloons of the rooms on [param session]'s map, for a character entering it.
func send_balloons(session: ClientSession) -> void:
	for room: Room in _rooms.values():
		if room.field == session.field and room.seats[0] != null:
			session.send_to_client(
				MiniRoomPackets.mini_room_balloon(room.seats[0].character.id, _describe_balloon(room))
			)


## [param session] leaves its room (also on leaving the map or the game): a visitor frees its seat, the owner closes
## the room; leaving in a game loses it.
func leave(session: ClientSession) -> void:
	if session.character == null:
		return
	var room: Room = _room_of.get(session.character.id)
	if room == null:
		return
	var seat: int = room.get_seat(session)
	if room.in_game:
		_finish(room, 1 - seat, false)
	if seat == 0:
		_close(room)
		return
	room.seats[seat] = null
	room.visitor_ready = false
	room.leave_after[seat] = false
	_room_of.erase(session.character.id)
	session.send_to_client(
		MiniRoomPackets.mini_room_event(MiniRoomPackets.EVENT_CLOSED, { "reason": MiniRoomPackets.LEFT })
	)
	_send_all(
		room,
		MiniRoomPackets.mini_room_event(
			MiniRoomPackets.EVENT_SEAT,
			{ "slot": seat, "user": { }, "name": session.character.stats.character_name },
		),
	)
	_send_balloon(room)


func _create(session: ClientSession, message: Dictionary) -> void:
	var kind: int = int(message.get("kind", 0))
	var item_id: int = int(message.get("item_id", 0))
	var title: String = TextFilter.keep_typable(str(message.get("title", ""))).strip_edges(false, true).left(
		TITLE_LIMIT
	)
	var valid_item: bool = (
		(kind == MiniRoomPackets.OMOK and item_id >= MiniRooms.OMOK_FIRST and item_id <= MiniRooms.OMOK_LAST)
		or (kind == MiniRoomPackets.MATCH_CARDS and item_id == MiniRooms.CARDS_ITEM)
	)
	var info: MapInfoData = session.field.data.info if session.field != null else null
	if (
		is_in_room(session) or _server.trades.is_trading(session)
		or _server.player_shops.is_in_shop(session) or title.is_empty() or not valid_item
		or not session.character.inventory.has(item_id) or session.character.stats.hp <= 0
	):
		_refuse(session, MiniRoomPackets.UNABLE)
		return
	if info != null and info.field_limit & NO_MINIGAME_LIMIT != 0:
		_refuse(session, MiniRoomPackets.NOT_HERE)
		return
	var room := Room.new()
	room.id = _next_id
	_next_id += 1
	room.kind = kind
	room.title = title
	room.password = str(message.get("password", "")) if bool(message.get("private", false)) else ""
	room.piece = item_id % 100
	room.board = clampi(int(message.get("board", 0)), 0, 2)
	room.field = session.field
	room.seats.resize(SEATS)
	room.seats[0] = session
	_rooms[room.id] = room
	_room_of[session.character.id] = room
	session.send_to_client(MiniRoomPackets.mini_room_event(MiniRoomPackets.EVENT_ENTERED, _describe_room(room, 0)))
	_send_balloon(room)


func _enter(session: ClientSession, room_id: int, password: String) -> void:
	var room: Room = _rooms.get(room_id)
	if is_in_room(session) or _server.trades.is_trading(session) or _server.player_shops.is_in_shop(session):
		_refuse(session, MiniRoomPackets.UNABLE)
		return
	if room == null or room.field != session.field:
		_refuse(session, MiniRoomPackets.CLOSED)
		return
	if session.character.stats.hp <= 0:
		_refuse(session, MiniRoomPackets.DEAD)
		return
	if not room.password.is_empty() and password != room.password:
		_refuse(session, MiniRoomPackets.WRONG_PASSWORD)
		return
	# Rooms hold 2 players (social.md mini games 4) and a game needs both seats, so a room in game is always full;
	# the spec names no in-game enter error or spectators, so there's no separate in-game check.
	var seat: int = room.seats.find(null)
	if seat < 0:
		_refuse(session, MiniRoomPackets.FULL)
		return
	room.seats[seat] = session
	_room_of[session.character.id] = room
	session.send_to_client(MiniRoomPackets.mini_room_event(MiniRoomPackets.EVENT_ENTERED, _describe_room(room, seat)))
	for other: int in SEATS:
		if other != seat and room.seats[other] != null:
			room.seats[other].send_to_client(
				MiniRoomPackets.mini_room_event(
					MiniRoomPackets.EVENT_SEAT,
					{ "slot": seat, "user": _describe_user(room, seat) },
				)
			)
	_send_balloon(room)


func _chat(session: ClientSession, raw_text: String) -> void:
	var room: Room = _room_of.get(session.character.id)
	var text: String = TextFilter.keep_typable(raw_text).left(TEXT_LIMIT)
	if room == null or text.is_empty():
		return
	_send_all(
		room,
		MiniRoomPackets.mini_room_event(
			MiniRoomPackets.EVENT_CHAT,
			{ "slot": room.get_seat(session), "name": session.character.stats.character_name, "text": text },
		),
	)


func _handle_game(room: Room, seat: int, message: Dictionary) -> void:
	var other: int = 1 - seat
	match int(message.get("action", -1)):
		MiniRoomPackets.READY:
			if seat == 1 and not room.in_game:
				room.visitor_ready = not room.visitor_ready
				_send_all(
					room,
					MiniRoomPackets.mini_room_event(MiniRoomPackets.EVENT_READY, { "ready": room.visitor_ready }),
				)
		MiniRoomPackets.START:
			if seat == 0 and not room.in_game and room.visitor_ready and room.seats[1] != null:
				_start(room)
		MiniRoomPackets.MOVE:
			_move(room, seat, int(message.get("x", -1)), int(message.get("y", -1)))
		MiniRoomPackets.FLIP:
			_flip(room, seat, int(message.get("index", -1)))
		MiniRoomPackets.TIME_OVER:
			if room.in_game and _get_turn_seat(room) == seat:
				_pass_turn(room)
		MiniRoomPackets.FORFEIT:
			if room.in_game:
				_send_line(room, MiniRoomPackets.LINE_FORFEITED, _name_of(room, seat))
				_finish(room, other, false)
		MiniRoomPackets.REQUEST:
			_request(room, seat, int(message.get("kind", 0)))
		MiniRoomPackets.ANSWER:
			_answer(room, seat, bool(message.get("accept", false)))
		MiniRoomPackets.EXPEL:
			if seat == 0 and not room.in_game and room.seats[1] != null:
				var visitor: ClientSession = room.seats[1]
				_send_line(room, MiniRoomPackets.LINE_EXPELLED, _name_of(room, 1))
				room.seats[1] = null
				room.visitor_ready = false
				_room_of.erase(visitor.character.id)
				visitor.send_to_client(
					MiniRoomPackets.mini_room_event(
						MiniRoomPackets.EVENT_CLOSED,
						{ "reason": MiniRoomPackets.EXPELLED },
					)
				)
				_send_all(room, MiniRoomPackets.mini_room_event(MiniRoomPackets.EVENT_SEAT, { "slot": 1, "user": { } }))
				_send_balloon(room)
		MiniRoomPackets.LEAVE_AFTER:
			if room.in_game:
				room.leave_after[seat] = not room.leave_after[seat]
				_send_line(
					room,
					(
						MiniRoomPackets.LINE_LEAVE_AFTER
						if room.leave_after[seat]
						else MiniRoomPackets.LINE_LEAVE_AFTER_CANCELED
					),
					_name_of(room, seat),
				)


func _start(room: Room) -> void:
	room.in_game = true
	room.visitor_ready = false
	room.undo_used = [false, false]
	room.draw_asked = [false, false]
	room.pending = []
	var extra: Dictionary = { "first": room.first_seat }
	if room.kind == MiniRoomPackets.OMOK:
		room.omok = OmokGame.new()
	else:
		room.cards = MatchCardsGame.new(room.board, room.first_seat, _server.random)
		extra["faces"] = room.cards.faces.duplicate()
	_send_all(room, MiniRoomPackets.mini_room_event(MiniRoomPackets.EVENT_STARTED, extra))
	_send_line(room, MiniRoomPackets.LINE_STARTED)
	_send_balloon(room)


## The seat whose turn it is.
func _get_turn_seat(room: Room) -> int:
	if room.kind == MiniRoomPackets.OMOK:
		return room.first_seat if room.omok.turn == OmokGame.BLACK else 1 - room.first_seat
	return room.cards.turn


func _move(room: Room, seat: int, x: int, y: int) -> void:
	if not room.in_game or room.kind != MiniRoomPackets.OMOK or _get_turn_seat(room) != seat:
		return
	var color: int = OmokGame.BLACK if seat == room.first_seat else OmokGame.WHITE
	var result: OmokGame.Move = room.omok.place(x, y, color)
	match result:
		OmokGame.Move.DOUBLE_THREE, OmokGame.Move.OCCUPIED:
			room.seats[seat].send_to_client(
				MiniRoomPackets.mini_room_event(
					MiniRoomPackets.EVENT_MOVE_REFUSED,
					{ "double_three": result == OmokGame.Move.DOUBLE_THREE },
				)
			)
			return
		OmokGame.Move.NOT_YOUR_TURN:
			return
	room.draw_asked = [false, false]
	_send_all(room, MiniRoomPackets.mini_room_event(MiniRoomPackets.EVENT_STONE, { "x": x, "y": y, "color": color }))
	if result == OmokGame.Move.WIN:
		_finish(room, seat, false)
	elif result == OmokGame.Move.DRAW:
		_finish(room, -1, true)


func _flip(room: Room, seat: int, index: int) -> void:
	if not room.in_game or room.kind != MiniRoomPackets.MATCH_CARDS:
		return
	var result: MatchCardsGame.Flip = room.cards.flip(seat, index)
	if result == MatchCardsGame.Flip.INVALID:
		return
	_send_all(
		room,
		MiniRoomPackets.mini_room_event(
			MiniRoomPackets.EVENT_FLIPPED,
			{
				"slot": seat,
				"index": index,
				"face": room.cards.faces[index],
				"result": result,
				"pairs": room.cards.pairs.duplicate(),
			},
		),
	)
	if result == MatchCardsGame.Flip.MATCH:
		_send_line(room, MiniRoomPackets.LINE_MATCHED, _name_of(room, seat))
	elif result == MatchCardsGame.Flip.FINISHED:
		var winner: int = room.cards.get_winner()
		_finish(room, winner, winner < 0)


func _pass_turn(room: Room) -> void:
	if room.kind == MiniRoomPackets.OMOK:
		room.omok.pass_turn()
	else:
		room.cards.pass_turn()
	var turn: int = _get_turn_seat(room)
	_send_all(room, MiniRoomPackets.mini_room_event(MiniRoomPackets.EVENT_TURN, { "slot": turn }))
	_send_line(room, MiniRoomPackets.LINE_TURN, _name_of(room, turn))


## A draw or undo request goes to the other seat: a draw once until the next stone, an undo once per game and only
## with a stone of the asker's on the board.
func _request(room: Room, seat: int, kind: int) -> void:
	if not room.in_game or not room.pending.is_empty():
		return
	if kind == MiniRoomPackets.ASK_DRAW:
		if room.draw_asked[seat]:
			return
		room.draw_asked[seat] = true
	elif kind == MiniRoomPackets.ASK_UNDO:
		var color: int = OmokGame.BLACK if seat == room.first_seat else OmokGame.WHITE
		var has_stone: bool = room.kind == MiniRoomPackets.OMOK and room.omok.history.any(
				func(stone: Array) -> bool:
					return int(stone[2]) == color,
			)
		if room.undo_used[seat] or not has_stone:
			return
		room.undo_used[seat] = true
		_send_line(room, MiniRoomPackets.LINE_HANDICAP, _name_of(room, seat))
	else:
		return
	room.pending = [kind, seat]
	room.seats[1 - seat].send_to_client(MiniRoomPackets.mini_room_event(MiniRoomPackets.EVENT_ASKED, { "kind": kind }))


func _answer(room: Room, seat: int, accept: bool) -> void:
	if room.pending.is_empty() or int(room.pending[1]) == seat:
		return
	var kind: int = int(room.pending[0])
	var asker: int = int(room.pending[1])
	room.pending = []
	room.seats[asker].send_to_client(
		MiniRoomPackets.mini_room_event(MiniRoomPackets.EVENT_ANSWERED, { "kind": kind, "accept": accept })
	)
	if not accept:
		return
	if kind == MiniRoomPackets.ASK_DRAW:
		_finish(room, -1, true)
	elif room.omok != null:
		var color: int = OmokGame.BLACK if asker == room.first_seat else OmokGame.WHITE
		var before: int = room.omok.history.size()
		room.omok.undo(color)
		_send_all(
			room,
			MiniRoomPackets.mini_room_event(
				MiniRoomPackets.EVENT_UNDONE,
				{ "count": before - room.omok.history.size(), "turn": _get_turn_seat(room) },
			),
		)


## Ends the game: [param winner] (a seat, −1 for a draw) gets the win, the records change and everyone hears it; the
## loser moves first next game, and players who asked to leave after it leave.
func _finish(room: Room, winner: int, draw: bool) -> void:
	room.in_game = false
	room.pending = []
	var key: String = "omok" if room.kind == MiniRoomPackets.OMOK else "cards"
	for seat: int in SEATS:
		var session: ClientSession = room.seats[seat]
		if session == null:
			continue
		var record: Dictionary = get_record(session.character, key)
		if draw:
			record["draws"] = int(record["draws"]) + 1
		elif seat == winner:
			record["wins"] = int(record["wins"]) + 1
			record["points"] = int(record["points"]) + WIN_POINTS
		else:
			record["losses"] = int(record["losses"]) + 1
			record["points"] = maxi(int(record["points"]) - WIN_POINTS, 0)
	if not draw and winner >= 0:
		room.first_seat = 1 - winner
	var records: Array = []
	for seat: int in SEATS:
		records.append(get_record(room.seats[seat].character, key) if room.seats[seat] != null else { })
	_send_all(
		room,
		MiniRoomPackets.mini_room_event(
			MiniRoomPackets.EVENT_GAME_OVER,
			{ "winner": winner if not draw else -1, "records": records },
		),
	)
	_send_balloon(room)
	for seat: int in range(SEATS - 1, -1, -1):
		if room.leave_after[seat] and room.seats[seat] != null:
			room.leave_after[seat] = false
			leave(room.seats[seat])


## [param character]'s record for [param key] ("omok" / "cards"): wins, losses, draws, points.
static func get_record(character: ServerCharacter, key: String) -> Dictionary:
	var games: Dictionary = character.social.get_or_add("minigame", { })
	return games.get_or_add(key, { "wins": 0, "losses": 0, "draws": 0, "points": START_POINTS })


func _close(room: Room) -> void:
	_rooms.erase(room.id)
	for seat: int in SEATS:
		var session: ClientSession = room.seats[seat]
		if session == null or session.character == null:
			continue
		_room_of.erase(session.character.id)
		session.send_to_client(
			MiniRoomPackets.mini_room_event(
				MiniRoomPackets.EVENT_CLOSED,
				{ "reason": MiniRoomPackets.LEFT if seat == 0 else MiniRoomPackets.CLOSED_BY_OWNER },
			)
		)
	if room.seats[0] != null and room.field != null:
		room.field.broadcast(MiniRoomPackets.mini_room_balloon(room.seats[0].character.id, { }))


func _refuse(session: ClientSession, reason: int) -> void:
	session.send_to_client(MiniRoomPackets.mini_room_event(MiniRoomPackets.EVENT_ENTER_FAILED, { "reason": reason }))


func _send_all(room: Room, message: Dictionary) -> void:
	for session: ClientSession in room.seats:
		if session != null:
			session.send_to_client(message)


func _send_line(room: Room, line: int, name_text: String = "") -> void:
	_send_all(room, MiniRoomPackets.mini_room_event(MiniRoomPackets.EVENT_LINE, { "line": line, "name": name_text }))


func _send_balloon(room: Room) -> void:
	if room.field != null and room.seats[0] != null:
		room.field.broadcast(MiniRoomPackets.mini_room_balloon(room.seats[0].character.id, _describe_balloon(room)))


func _name_of(room: Room, seat: int) -> String:
	var session: ClientSession = room.seats[seat]
	return session.character.stats.character_name if session != null else ""


## The balloon the map sees over the owner: kind, room id, title, private, piece / board, users, in game.
func _describe_balloon(room: Room) -> Dictionary:
	return {
		"kind": room.kind,
		"room_id": room.id,
		"title": room.title,
		"private": not room.password.is_empty(),
		"piece": room.piece,
		"board": room.board,
		"users": room.count_users(),
		"max": SEATS,
		"in_game": room.in_game,
	}


func _describe_user(room: Room, seat: int) -> Dictionary:
	var session: ClientSession = room.seats[seat]
	if session == null:
		return { }
	var key: String = "omok" if room.kind == MiniRoomPackets.OMOK else "cards"
	return {
		"character_id": session.character.id,
		"name": session.character.stats.character_name,
		"job": session.character.stats.job,
		"look": session.character.get_look(),
		"record": get_record(session.character, key),
	}


## The room for a new seat [param seat]: kind, title, piece / board, your seat, the users and whether the visitor is
## ready.
func _describe_room(room: Room, seat: int) -> Dictionary:
	var users: Array = []
	for index: int in SEATS:
		users.append(_describe_user(room, index))
	return {
		"room_id": room.id,
		"kind": room.kind,
		"title": room.title,
		"piece": room.piece,
		"board": room.board,
		"slot": seat,
		"users": users,
		"ready": room.visitor_ready,
	}
