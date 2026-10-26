## The client's side of Omok and Match Cards rooms (social.md "Mini games" 2-8): creating a room from the game item
## (the popup), entering from a balloon (the password prompt for a private room), the window, the moves and flips on
## your turn, the turn timer (30 s Omok, 10 s cards; the Timer sound from 9 s; at 0 the mover's client reports it), the
## questions (draw, undo, forfeit, expel, leaving), the result and the sounds. Match Cards first shows every card in
## turn (card i from 200·i ms to 200·(i + 5) ms) and clicks wait until that's over; an unmatched pair stays up 1.6 s.
class_name MiniRoomClient
extends RefCounted

## The room's claim: the Report window on [param records], the room's chat (social.md "Report" 5).
signal report_wanted(records: Array[Dictionary])

const ENTER_PASSWORD: String = "Please enter the password."
const ERRORS: Dictionary[int, String] = {
	Packet.MINI_ROOM_WRONG_PASSWORD: "The password is incorrect.",
	Packet.MINI_ROOM_FULL: "You can't enter the room due to full capacity.",
	Packet.MINI_ROOM_CLOSED: "The room is already closed.",
	Packet.MINI_ROOM_DEAD: "You cannot do that right now.",
	Packet.MINI_ROOM_NOT_HERE: "You can't start the game here.",
	Packet.MINI_ROOM_UNABLE: "You cannot do that right now.",
}
const CLOSED_TEXTS: Dictionary[int, String] = {
	Packet.MINI_ROOM_LEFT: "You have left the room.",
	Packet.MINI_ROOM_EXPELLED: "You have been expelled.",
	Packet.MINI_ROOM_CLOSED_BY_OWNER: "The room is closed.",
}
const LINES: Dictionary[int, String] = {
	Packet.MINI_ROOM_LINE_STARTED: "The game has started.",
	Packet.MINI_ROOM_LINE_TURN: "[%s]'s turn.",
	Packet.MINI_ROOM_LINE_FORFEITED: "[%s] has forfeited.",
	Packet.MINI_ROOM_LINE_HANDICAP: "[%s] has requested a handicap.",
	Packet.MINI_ROOM_LINE_EXPELLED: "[%s] has been expelled.",
	Packet.MINI_ROOM_LINE_LEAVE_AFTER: "[%s] has called to leave after this game.",
	Packet.MINI_ROOM_LINE_LEAVE_AFTER_CANCELLED: "[%s] has cancelled the request to leave after this game.",
	Packet.MINI_ROOM_LINE_MATCHED: "[%s] has matched cards. Please continue.",
}
const ENTERED_LINE: String = "[%s] has entered."
const LEFT_LINE: String = "[%s] has left."
const ASK_FORFEIT: String = "Are you sure you want to give up?"
const ASK_EXPEL: String = "Will you expel the user?"
const ASK_DRAW: String = "Will you request a tie?"
const ASK_UNDO: String = "Request to withdraw your last move?"
const ASK_LEAVE_AFTER: String = "Will you call to leave after this game?"
const ASK_CANCEL_LEAVE_AFTER: String = "Will you cancel the request\r\nto leave after this game?"
const ASK_LEAVE: String = "Are you sure you want to leave?"
const INCOMING_DRAW: String = "Your opponent requests a tie.\r\nWill you accept it?"
## CW's own typo.
const INCOMING_UNDO: String = "Your oppentent has requested to \r\nwithdraw his/her last move.\r\nDo you accept?"
const DRAW_DENIED: String = "Your opponent denied your request for a tie."
const UNDO_DENIED: String = "Your opponent denied your request."
const UNDO_ONCE: String = "You can only request a handicap once per game."
const DOUBLE_THREE: String = "You have double-3's."
const CANT_PUT: String = "You can't put it there."
const OMOK_TURN_SECONDS: int = 30
const CARDS_TURN_SECONDS: int = 10
const TIMER_SOUND_FROM: int = 9
const REVEAL_STEP_MS: int = 200
const REVEAL_SPAN: int = 5
const NO_MATCH_MS: int = 1600
const SOUND: String = "MiniGame/"

## The room's chat lines for a report ({"sender", "text", "kind"}), oldest first; a new room starts empty.
var chat_records: Array[Dictionary] = []
var is_blacklisted: Callable = func(_name_text: String) -> bool:
	return false
var _hud: Hud
## The room chat's throttle (ChatThrottle; social.md Trade 8, MapleChat 5c): refused lines show its notice.
var _throttle := ChatThrottle.new()
var _send: Callable
var _window: MinigameWindow
var _kind: int = 0
var _undo_used: bool = false
var _leave_after: bool = false
## The stones in order (for an undo): [x, y].
var _stone_order: Array[Vector2i] = []
var _turn_ends_ms: int = 0
var _last_shown_seconds: int = -1
## Clicks wait until this time (the opening reveal, an unmatched pair showing).
var _busy_until_ms: int = 0
## Pending card closes: [time, index].
var _closes: Array[Array] = []
## The opening reveal: [open time, close time, index, face].
var _reveal: Array[Array] = []


func _init(hud: Hud, send: Callable) -> void:
	_hud = hud
	_send = send


func is_open() -> bool:
	return is_instance_valid(_window)


## A game item double-clicked: the create popup, then the request.
func create_from_item(item_id: int) -> void:
	if is_open():
		return
	var kind: int = Packet.MINI_ROOM_MATCH_CARDS if item_id == ServerMiniRooms.CARDS_ITEM else Packet.MINI_ROOM_OMOK
	var dialog := MinigameCreateDialog.ask(kind)
	dialog.confirmed.connect(
		func(title: String, is_private: bool, password: String, board: int) -> void:
			_send.call(
				Packet.mini_room(
					Packet.MINI_ROOM_CREATE,
					{
						"kind": kind,
						"title": title,
						"private": is_private,
						"password": password,
						"item_id": item_id,
						"board": board,
					},
				)
			),
	)
	_hud.show_dialog(dialog)


## A click on a game balloon: a private room asks for the password first.
func enter(balloon: Dictionary) -> void:
	if is_open():
		return
	var room_id: int = int(balloon.get("room_id", 0))
	if bool(balloon.get("private", false)):
		_hud.ask_text(
			ENTER_PASSWORD,
			ServerMiniRooms.PASSWORD_LIMIT,
			func(password: String) -> void:
				_send.call(Packet.mini_room(Packet.MINI_ROOM_ENTER, { "room_id": room_id, "password": password })),
		)
	else:
		_send.call(Packet.mini_room(Packet.MINI_ROOM_ENTER, { "room_id": room_id }))


## A mini-room event; false for other messages.
func handle(message: Dictionary) -> bool:
	if int(message.get("op", -1)) != Packet.MINI_ROOM_EVENT:
		return false
	var action: int = int(message.get("action", -1))
	if action == Packet.MINI_ROOM_EVENT_ENTERED:
		_open(message)
		return true
	if action == Packet.MINI_ROOM_EVENT_ENTER_FAILED:
		_hud.show_notice(ERRORS.get(int(message.get("reason", 0)), ERRORS[Packet.MINI_ROOM_UNABLE]))
		return true
	if not is_open():
		return true
	match action:
		Packet.MINI_ROOM_EVENT_SEAT:
			_on_seat(message)
		Packet.MINI_ROOM_EVENT_CLOSED:
			_close()
			var text: String = CLOSED_TEXTS.get(int(message.get("reason", 0)), "")
			if not text.is_empty():
				_hud.show_notice(text)
		Packet.MINI_ROOM_EVENT_CHAT:
			var sender: String = str(message.get("name", ""))
			if not is_blacklisted.call(sender):
				chat_records.append({ "sender": sender, "text": str(message.get("text", "")), "kind": 0 })
				_window.add_chat_line(int(message.get("slot", 0)), sender, str(message.get("text", "")))
		Packet.MINI_ROOM_EVENT_LINE:
			var line: String = LINES.get(int(message.get("line", -1)), "")
			if not line.is_empty():
				_window.add_system_line(line % message["name"] if line.contains("%s") else line)
		Packet.MINI_ROOM_EVENT_READY:
			_window.visitor_ready = bool(message.get("ready", false))
			_play("Ready")
			_window.refresh()
		Packet.MINI_ROOM_EVENT_STARTED:
			_start(message)
		Packet.MINI_ROOM_EVENT_STONE:
			var cell := Vector2i(int(message["x"]), int(message["y"]))
			var color: int = int(message["color"])
			_window.stones[cell] = color
			_stone_order.append(cell)
			_play("Mushroom" if color == OmokGame.BLACK else "Slime")
			_set_turn(1 - _window.turn_seat)
		Packet.MINI_ROOM_EVENT_MOVE_REFUSED:
			_hud.show_notice(DOUBLE_THREE if bool(message.get("double_three", false)) else CANT_PUT)
		Packet.MINI_ROOM_EVENT_FLIPPED:
			_on_flip(message)
		Packet.MINI_ROOM_EVENT_TURN:
			_set_turn(int(message.get("slot", 0)))
		Packet.MINI_ROOM_EVENT_ASKED:
			var undo: bool = int(message.get("kind", 0)) == Packet.MINI_ROOM_ASK_UNDO
			_hud.ask_yes_no(
				INCOMING_UNDO if undo else INCOMING_DRAW,
				func() -> void:
					_answer(int(message["kind"]), true),
				func() -> void:
					_answer(int(message["kind"]), false),
			)
		Packet.MINI_ROOM_EVENT_ANSWERED:
			if not bool(message.get("accept", false)):
				_hud.show_notice(
					UNDO_DENIED if int(message.get("kind", 0)) == Packet.MINI_ROOM_ASK_UNDO else DRAW_DENIED
				)
		Packet.MINI_ROOM_EVENT_UNDONE:
			for removed: int in int(message.get("count", 0)):
				if not _stone_order.is_empty():
					_window.stones.erase(_stone_order.pop_back())
			_set_turn(int(message.get("turn", 0)))
		Packet.MINI_ROOM_EVENT_GAME_OVER:
			_on_game_over(message)
	return true


## Advances the turn timer and the card reveals (the field calls it every frame).
func tick() -> void:
	if not is_open():
		return
	var now: int = Time.get_ticks_msec()
	_run_card_timers(now)
	if not _window.in_game:
		return
	var limit: int = OMOK_TURN_SECONDS if _kind == Packet.MINI_ROOM_OMOK else CARDS_TURN_SECONDS
	# The clock never shows more than a turn (it runs from the end of the cards' opening reveal).
	var seconds: int = clampi(ceili((_turn_ends_ms - now) / 1000.0), 0, limit)
	if seconds != _last_shown_seconds:
		_last_shown_seconds = seconds
		_window.time_left = seconds
		_window.refresh()
		if seconds > 0 and seconds <= TIMER_SOUND_FROM:
			_play("Timer")
		if seconds == 0 and _window.turn_seat == _window.own_seat:
			_send.call(Packet.mini_room(Packet.MINI_ROOM_TIME_OVER))


func _open(message: Dictionary) -> void:
	_kind = int(message.get("kind", Packet.MINI_ROOM_OMOK))
	_window = MinigameWindow.create()
	chat_records = []
	_window.kind = _kind
	_window.title = str(message.get("title", ""))
	_window.piece = int(message.get("piece", 0))
	_window.board = int(message.get("board", 0))
	_window.own_seat = int(message.get("slot", 0))
	_window.visitor_ready = bool(message.get("ready", false))
	_window.chat_requested.connect(_send_chat)
	_window.button_pressed.connect(_on_button)
	_window.cell_clicked.connect(
		func(x: int, y: int) -> void:
			if _window.turn_seat == _window.own_seat and not _window.stones.has(Vector2i(x, y)):
				_send.call(Packet.mini_room(Packet.MINI_ROOM_MOVE, { "x": x, "y": y })),
	)
	_window.card_clicked.connect(
		func(index: int) -> void:
			if (
				_window.turn_seat == _window.own_seat
				and Time.get_ticks_msec() >= _busy_until_ms and _window.shown_faces[index] < 0
			):
				_send.call(Packet.mini_room(Packet.MINI_ROOM_FLIP, { "index": index })),
	)
	_hud.show_room_window(
		_window,
		func() -> void:
			_on_button("leave"),
	)
	_window.set_users(message.get("users", [{ }, { }]))
	_play("Enter")


func _close() -> void:
	if is_instance_valid(_window):
		_window.queue_free()
	_window = null
	_closes.clear()
	_reveal.clear()


func _on_seat(message: Dictionary) -> void:
	var slot: int = int(message.get("slot", 0))
	var user: Dictionary = message.get("user", { })
	var users: Array = _window.users.duplicate()
	var before: Dictionary = users[slot]
	users[slot] = user
	if user.is_empty():
		_window.visitor_ready = false
		_window.add_system_line(LEFT_LINE % str(message.get("name", before.get("name", ""))))
	else:
		_window.add_system_line(ENTERED_LINE % str(user.get("name", "")))
		_play("Enter")
	_window.set_users(users)


func _start(message: Dictionary) -> void:
	_undo_used = false
	_stone_order.clear()
	_window.start_game(int(message.get("first", 0)))
	_set_turn(int(message.get("first", 0)))
	if _kind == Packet.MINI_ROOM_MATCH_CARDS:
		var faces: Array = message.get("faces", [])
		var now: int = Time.get_ticks_msec()
		for index: int in faces.size():
			_reveal.append(
				[now + REVEAL_STEP_MS * index, now + REVEAL_STEP_MS * (index + REVEAL_SPAN), index, int(faces[index])]
			)
		_busy_until_ms = now + REVEAL_STEP_MS * (faces.size() + REVEAL_SPAN)
		# The turn clock starts after the reveal.
		_turn_ends_ms = _busy_until_ms + CARDS_TURN_SECONDS * 1000


func _set_turn(seat: int) -> void:
	_window.turn_seat = seat
	var seconds: int = OMOK_TURN_SECONDS if _kind == Packet.MINI_ROOM_OMOK else CARDS_TURN_SECONDS
	_turn_ends_ms = maxi(Time.get_ticks_msec(), _busy_until_ms) + seconds * 1000
	_last_shown_seconds = -1
	_window.refresh()


func _on_flip(message: Dictionary) -> void:
	var index: int = int(message["index"])
	_window.shown_faces[index] = int(message["face"])
	_play("Open")
	var result: int = int(message.get("result", 0))
	var now: int = Time.get_ticks_msec()
	match result:
		MatchCardsGame.Flip.NO_MATCH:
			_play("NoMatch")
			for card: int in _window.shown_faces.size():
				if _window.shown_faces[card] >= 0 and not _window.taken[card]:
					_closes.append([now + NO_MATCH_MS, card, false])
			_busy_until_ms = now + NO_MATCH_MS
			_set_turn(1 - int(message["slot"]))
		MatchCardsGame.Flip.MATCH, MatchCardsGame.Flip.FINISHED:
			for card: int in _window.shown_faces.size():
				if _window.shown_faces[card] >= 0 and not _window.taken[card]:
					_closes.append([now + REVEAL_STEP_MS * 2, card, true])
			_set_turn(int(message["slot"]))
	_window.refresh()


func _run_card_timers(now: int) -> void:
	var changed: bool = false
	for entry: Array in _reveal.duplicate():
		if now >= int(entry[1]):
			_window.shown_faces[int(entry[2])] = -1
			_reveal.erase(entry)
			changed = true
		elif now >= int(entry[0]) and _window.shown_faces[int(entry[2])] != int(entry[3]):
			_window.shown_faces[int(entry[2])] = int(entry[3])
			changed = true
	for entry: Array in _closes.duplicate():
		if now >= int(entry[0]):
			var card: int = int(entry[1])
			if bool(entry[2]):
				_window.taken[card] = true
			_window.shown_faces[card] = -1
			_closes.erase(entry)
			changed = true
	if changed:
		_window.refresh()


func _on_game_over(message: Dictionary) -> void:
	var winner: int = int(message.get("winner", -1))
	_window.in_game = false
	_leave_after = false
	var art: String = "draw" if winner < 0 else ("win" if winner == _window.own_seat else "lose")
	_window.result_art = art
	_play({ "draw": "Draw", "win": "Win", "lose": "Loose" }[art])
	var records: Array = message.get("records", [])
	var users: Array = _window.users.duplicate(true)
	for seat: int in mini(records.size(), users.size()):
		if not (users[seat] as Dictionary).is_empty():
			users[seat]["record"] = records[seat]
	_window.set_users(users)


func _answer(kind: int, accept: bool) -> void:
	_send.call(Packet.mini_room(Packet.MINI_ROOM_ANSWER, { "kind": kind, "accept": accept }))


func _on_button(button_name: String) -> void:
	if not is_open():
		return
	match button_name:
		"claim":
			report_wanted.emit(chat_records)
		"start":
			_send.call(Packet.mini_room(Packet.MINI_ROOM_START))
		"ready":
			_send.call(Packet.mini_room(Packet.MINI_ROOM_READY))
		"draw":
			_hud.ask_yes_no(
				ASK_DRAW,
				func() -> void:
					_send.call(Packet.mini_room(Packet.MINI_ROOM_REQUEST, { "kind": Packet.MINI_ROOM_ASK_DRAW })),
			)
		"undo":
			if _undo_used:
				_hud.show_notice(UNDO_ONCE)
				return
			_hud.ask_yes_no(
				ASK_UNDO,
				func() -> void:
					_undo_used = true
					_send.call(Packet.mini_room(Packet.MINI_ROOM_REQUEST, { "kind": Packet.MINI_ROOM_ASK_UNDO })),
			)
		"forfeit":
			_hud.ask_yes_no(
				ASK_FORFEIT,
				func() -> void:
					_send.call(Packet.mini_room(Packet.MINI_ROOM_FORFEIT)),
			)
		"expel":
			_hud.ask_yes_no(
				ASK_EXPEL,
				func() -> void:
					_send.call(Packet.mini_room(Packet.MINI_ROOM_EXPEL)),
			)
		"leave":
			if _window.in_game:
				_hud.ask_yes_no(
					ASK_CANCEL_LEAVE_AFTER if _leave_after else ASK_LEAVE_AFTER,
					func() -> void:
						_leave_after = not _leave_after
						_send.call(Packet.mini_room(Packet.MINI_ROOM_LEAVE_AFTER)),
				)
			else:
				_hud.ask_yes_no(
					ASK_LEAVE,
					func() -> void:
						_send.call(Packet.mini_room(Packet.MINI_ROOM_LEAVE)),
				)


func _play(sound: String) -> void:
	if is_open():
		Sfx.play(_window, SOUND + sound)


## Sends a room chat line through the throttle (a refusal shows its notice, a line in the lockout is dropped).
func _send_chat(text: String) -> void:
	match _throttle.check(text, Time.get_ticks_msec()):
		ChatThrottle.Verdict.REFUSED:
			_hud.show_notice(ChatThrottle.TOO_MUCH_CHATTING)
		ChatThrottle.Verdict.SEND:
			_send.call(Packet.mini_room(Packet.MINI_ROOM_CHAT, { "text": text }))
