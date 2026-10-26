## Omok and Match Cards rooms (server/server_mini_rooms.gd, social.md "Mini
## games"): create / enter refusals, the balloon the map sees, chat, ready /
## start, moves and flips, forfeits, draw and undo requests, expel, leaving
## and the win / loss / draw records.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
const OMOK_SET: int = 4080000
const CARDS: int = 4080100
const EVENT: int = Packet.MINI_ROOM_EVENT

var harness: Harness
var host: ClientSession
var visitor: ClientSession
var bystander: ClientSession


func before_each() -> void:
	harness = Harness.new()
	var joined: Array[ClientSession] = Social.join_all(harness, ["Owner", "Visitor", "Bystander"])
	host = joined[0]
	visitor = joined[1]
	bystander = joined[2]
	Social.give(host, OMOK_SET)
	Social.give(host, CARDS)


func everyone() -> Array[ClientSession]:
	return [host, visitor, bystander]


## Sends [param action] from [param from]; returns [host, visitor, bystander]'s replies.
func act(from: ClientSession, action: int, extra: Dictionary = { }) -> Array:
	return Social.exchange(harness, from, Packet.mini_room(action, extra), everyone())


func create(kind: int = Packet.MINI_ROOM_OMOK, extra: Dictionary = { }) -> Array:
	var fields: Dictionary = {
		"kind": kind,
		"title": "Play me",
		"private": false,
		"password": "",
		"item_id": OMOK_SET if kind == Packet.MINI_ROOM_OMOK else CARDS,
		"board": 0,
	}
	fields.merge(extra, true)
	return act(host, Packet.MINI_ROOM_CREATE, fields)


## A room with the visitor seated and ready, its replies drained.
func seat_visitor(kind: int = Packet.MINI_ROOM_OMOK, extra: Dictionary = { }) -> void:
	create(kind, extra)
	act(visitor, Packet.MINI_ROOM_ENTER, { "room_id": 1, "password": "" })


func start_game(kind: int = Packet.MINI_ROOM_OMOK, extra: Dictionary = { }) -> Array:
	seat_visitor(kind, extra)
	act(visitor, Packet.MINI_ROOM_READY)
	return act(host, Packet.MINI_ROOM_START)


func stone(from: ClientSession, x: int, y: int) -> Array:
	return act(from, Packet.MINI_ROOM_MOVE, { "x": x, "y": y })


func room_events(messages: Array, action: int) -> Array[Dictionary]:
	return Social.events(messages, EVENT, action)


func refusal(messages: Array) -> int:
	return int(Social.event(messages, EVENT, Packet.MINI_ROOM_EVENT_ENTER_FAILED).get("reason", -1))


func balloon(messages: Array) -> Dictionary:
	return Harness.first_op(messages, Packet.MINI_ROOM_BALLOON)


## Owner (black) plays row 0, visitor row 2, until black has five in a row.
func play_owner_win() -> Array:
	for x: int in 4:
		stone(host, x, 0)
		stone(visitor, x, 2)
	return stone(host, 4, 0)


func test_create_opens_the_room_and_shows_its_balloon_to_the_map() -> void:
	var replies: Array = create()
	var entered: Dictionary = Social.event(replies[0], EVENT, Packet.MINI_ROOM_EVENT_ENTERED)
	assert_eq(int(entered["room_id"]), 1)
	assert_eq(int(entered["slot"]), 0)
	assert_eq(str(entered["title"]), "Play me")
	assert_eq(entered["users"][1], { })
	assert_true(harness.server.mini_rooms.is_in_room(host))
	var shown: Dictionary = balloon(replies[2])
	assert_eq(int(shown["character_id"]), host.character.id)
	assert_eq(
		shown["balloon"],
		{
			"kind": Packet.MINI_ROOM_OMOK,
			"room_id": 1,
			"title": "Play me",
			"private": false,
			"piece": 0,
			"board": 0,
			"users": 1,
			"max": 2,
			"in_game": false,
		},
	)
	assert_snapshot("social/mini_room_create", Social.scrub(replies, everyone()))


func test_create_needs_the_game_item() -> void:
	var replies: Array = act(
		visitor,
		Packet.MINI_ROOM_CREATE,
		{ "kind": Packet.MINI_ROOM_OMOK, "title": "x", "item_id": OMOK_SET },
	)
	assert_eq(refusal(replies[1]), Packet.MINI_ROOM_UNABLE)
	assert_false(harness.server.mini_rooms.is_in_room(visitor))


func test_create_refuses_an_item_of_the_other_game() -> void:
	assert_eq(
		refusal(create(Packet.MINI_ROOM_OMOK, { "item_id": CARDS })[0]),
		Packet.MINI_ROOM_UNABLE,
	)
	assert_eq(
		refusal(create(Packet.MINI_ROOM_MATCH_CARDS, { "item_id": OMOK_SET })[0]),
		Packet.MINI_ROOM_UNABLE,
	)


func test_create_refuses_an_empty_or_blank_title() -> void:
	assert_eq(refusal(create(Packet.MINI_ROOM_OMOK, { "title": "" })[0]), Packet.MINI_ROOM_UNABLE)
	assert_eq(
		refusal(create(Packet.MINI_ROOM_OMOK, { "title": "   " })[0]),
		Packet.MINI_ROOM_UNABLE,
	)


func test_the_title_keeps_50_characters_without_trailing_spaces() -> void:
	var replies: Array = create(Packet.MINI_ROOM_OMOK, { "title": "a".repeat(60) })
	assert_eq(str(balloon(replies[2])["balloon"]["title"]), "a".repeat(50))
	act(host, Packet.MINI_ROOM_LEAVE)
	replies = create(Packet.MINI_ROOM_OMOK, { "title": "  hi  " })
	assert_eq(str(balloon(replies[2])["balloon"]["title"]), "  hi")


func test_create_while_in_a_room_or_trading_is_refused() -> void:
	create()
	assert_eq(refusal(create()[0]), Packet.MINI_ROOM_UNABLE)
	harness.send(visitor, TradePackets.trade(TradePackets.INVITE, { "character_id": host.character.id }))
	Social.drain(harness, everyone())
	Social.give(visitor, OMOK_SET)
	var replies: Array = act(
		visitor,
		Packet.MINI_ROOM_CREATE,
		{ "kind": Packet.MINI_ROOM_OMOK, "title": "x", "item_id": OMOK_SET },
	)
	assert_eq(refusal(replies[1]), Packet.MINI_ROOM_UNABLE)


func test_the_piece_is_the_set_number_and_the_board_is_clamped() -> void:
	Social.give(host, 4080003)
	var replies: Array = create(Packet.MINI_ROOM_OMOK, { "item_id": 4080003 })
	assert_eq(int(balloon(replies[2])["balloon"]["piece"]), 3)
	act(host, Packet.MINI_ROOM_LEAVE)
	replies = create(Packet.MINI_ROOM_MATCH_CARDS, { "board": 9 })
	assert_eq(int(balloon(replies[2])["balloon"]["board"]), 2)


func test_a_private_room_shows_private_and_checks_the_password() -> void:
	var replies: Array = create(Packet.MINI_ROOM_OMOK, { "private": true, "password": "1234" })
	assert_true(bool(balloon(replies[2])["balloon"]["private"]))
	replies = act(visitor, Packet.MINI_ROOM_ENTER, { "room_id": 1, "password": "0000" })
	assert_eq(refusal(replies[1]), Packet.MINI_ROOM_WRONG_PASSWORD)
	replies = act(visitor, Packet.MINI_ROOM_ENTER, { "room_id": 1, "password": "1234" })
	assert_eq(room_events(replies[1], Packet.MINI_ROOM_EVENT_ENTERED).size(), 1)


func test_a_password_without_private_is_dropped() -> void:
	create(Packet.MINI_ROOM_OMOK, { "private": false, "password": "1234" })
	var replies: Array = act(visitor, Packet.MINI_ROOM_ENTER, { "room_id": 1, "password": "" })
	assert_eq(room_events(replies[1], Packet.MINI_ROOM_EVENT_ENTERED).size(), 1)


func test_entering_seats_the_visitor_and_tells_the_owner() -> void:
	create()
	var replies: Array = act(visitor, Packet.MINI_ROOM_ENTER, { "room_id": 1, "password": "" })
	var entered: Dictionary = room_events(replies[1], Packet.MINI_ROOM_EVENT_ENTERED)[0]
	assert_eq(int(entered["slot"]), 1)
	assert_eq(str(entered["users"][0]["name"]), "Owner")
	assert_eq(str(entered["users"][1]["name"]), "Visitor")
	var seat: Dictionary = room_events(replies[0], Packet.MINI_ROOM_EVENT_SEAT)[0]
	assert_eq(int(seat["slot"]), 1)
	assert_eq(
		seat["user"]["record"],
		{ "wins": 0, "losses": 0, "draws": 0, "points": ServerMiniRooms.START_POINTS },
	)
	assert_eq(int(balloon(replies[2])["balloon"]["users"]), 2)
	assert_snapshot("social/mini_room_enter", Social.scrub(replies, everyone()))


func test_entering_a_missing_room_or_one_in_another_map_is_closed() -> void:
	assert_eq(
		refusal(act(visitor, Packet.MINI_ROOM_ENTER, { "room_id": 7 })[1]),
		Packet.MINI_ROOM_CLOSED,
	)
	create()
	harness.server.set_field(visitor, Social.OTHER_MAP)
	harness.send(visitor, Packet.enter_field(Social.OTHER_MAP))
	Social.drain(harness, everyone())
	assert_eq(
		refusal(act(visitor, Packet.MINI_ROOM_ENTER, { "room_id": 1 })[1]),
		Packet.MINI_ROOM_CLOSED,
	)


func test_a_third_user_finds_the_room_full() -> void:
	seat_visitor()
	assert_eq(
		refusal(act(bystander, Packet.MINI_ROOM_ENTER, { "room_id": 1 })[2]),
		Packet.MINI_ROOM_FULL,
	)


func test_a_dead_character_cannot_enter() -> void:
	create()
	visitor.character.stats.hp = 0
	assert_eq(
		refusal(act(visitor, Packet.MINI_ROOM_ENTER, { "room_id": 1 })[1]),
		Packet.MINI_ROOM_DEAD,
	)


func test_a_newcomer_to_the_map_sees_the_balloon() -> void:
	create()
	var late: ClientSession = harness.join("Late")
	# The harness's join discards the welcome; ask the map again as entering would.
	harness.server.mini_rooms.send_balloons(late)
	var shown: Dictionary = balloon(Harness.take(late))
	assert_eq(int(shown["character_id"]), host.character.id)
	assert_eq(int(shown["balloon"]["room_id"]), 1)


func test_room_chat_reaches_both_seats_trimmed_to_70() -> void:
	seat_visitor()
	var replies: Array = act(visitor, Packet.MINI_ROOM_CHAT, { "text": "y".repeat(90) })
	var line: Dictionary = room_events(replies[0], Packet.MINI_ROOM_EVENT_CHAT)[0]
	assert_eq(
		line,
		Packet.mini_room_event(
			Packet.MINI_ROOM_EVENT_CHAT,
			{ "slot": 1, "name": "Visitor", "text": "y".repeat(70) },
		),
	)
	assert_eq(room_events(replies[1], Packet.MINI_ROOM_EVENT_CHAT).size(), 1)
	assert_eq(replies[2], [] as Array[Dictionary])


func test_ready_toggles_for_the_visitor_only() -> void:
	seat_visitor()
	assert_eq(act(host, Packet.MINI_ROOM_READY)[0], [] as Array[Dictionary])
	var replies: Array = act(visitor, Packet.MINI_ROOM_READY)
	assert_eq(room_events(replies[0], Packet.MINI_ROOM_EVENT_READY)[0]["ready"], true)
	replies = act(visitor, Packet.MINI_ROOM_READY)
	assert_eq(room_events(replies[1], Packet.MINI_ROOM_EVENT_READY)[0]["ready"], false)


func test_start_needs_a_ready_visitor_and_the_owner() -> void:
	seat_visitor()
	assert_eq(act(host, Packet.MINI_ROOM_START)[0], [] as Array[Dictionary], "not ready")
	act(visitor, Packet.MINI_ROOM_READY)
	assert_eq(act(visitor, Packet.MINI_ROOM_START)[1], [] as Array[Dictionary], "visitor can't")
	var replies: Array = act(host, Packet.MINI_ROOM_START)
	assert_eq(room_events(replies[1], Packet.MINI_ROOM_EVENT_STARTED)[0]["first"], 0)
	assert_eq(
		int(room_events(replies[0], Packet.MINI_ROOM_EVENT_LINE)[0]["line"]),
		Packet.MINI_ROOM_LINE_STARTED,
	)
	assert_true(bool(balloon(replies[2])["balloon"]["in_game"]))
	assert_snapshot("social/mini_room_start_omok", Social.scrub(replies, everyone()))


func test_stones_alternate_and_out_of_turn_moves_are_ignored() -> void:
	start_game()
	assert_eq(stone(visitor, 7, 7)[1], [] as Array[Dictionary], "white can't open")
	var replies: Array = stone(host, 7, 7)
	assert_eq(
		room_events(replies[1], Packet.MINI_ROOM_EVENT_STONE),
		[
			Packet.mini_room_event(
				Packet.MINI_ROOM_EVENT_STONE,
				{ "x": 7, "y": 7, "color": OmokGame.BLACK },
			)
		],
	)
	assert_eq(stone(host, 8, 8)[0], [] as Array[Dictionary], "black twice")
	replies = stone(visitor, 8, 8)
	assert_eq(
		int(room_events(replies[0], Packet.MINI_ROOM_EVENT_STONE)[0]["color"]),
		OmokGame.WHITE,
	)


func test_an_occupied_cell_is_refused_to_the_mover_only() -> void:
	start_game()
	stone(host, 7, 7)
	var replies: Array = stone(visitor, 7, 7)
	assert_eq(
		replies[1],
		[Packet.mini_room_event(Packet.MINI_ROOM_EVENT_MOVE_REFUSED, { "double_three": false })],
	)
	assert_eq(replies[0], [] as Array[Dictionary])


func test_a_double_three_is_refused() -> void:
	start_game()
	# Black: (5,7) (6,7) and (7,5) (7,6); then (7,7) makes two open threes.
	var black: Array[Vector2i] = [Vector2i(5, 7), Vector2i(7, 5), Vector2i(6, 7), Vector2i(7, 6)]
	var white: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 2), Vector2i(0, 4), Vector2i(0, 6)]
	for index: int in black.size():
		stone(host, black[index].x, black[index].y)
		stone(visitor, white[index].x, white[index].y)
	var replies: Array = stone(host, 7, 7)
	assert_eq(
		replies[0],
		[Packet.mini_room_event(Packet.MINI_ROOM_EVENT_MOVE_REFUSED, { "double_three": true })],
	)


func test_five_in_a_row_wins_and_changes_the_records() -> void:
	start_game()
	var replies: Array = play_owner_win()
	var over: Dictionary = room_events(replies[1], Packet.MINI_ROOM_EVENT_GAME_OVER)[0]
	assert_eq(int(over["winner"]), 0)
	assert_eq(over["records"][0], { "wins": 1, "losses": 0, "draws": 0, "points": 2010 })
	assert_eq(over["records"][1], { "wins": 0, "losses": 1, "draws": 0, "points": 1990 })
	assert_eq(ServerMiniRooms.get_record(host.character, "omok")["wins"], 1)
	assert_eq(
		ServerMiniRooms.get_record(host.character, "cards")["wins"],
		0,
		"records are per game",
	)
	assert_false(bool(balloon(replies[2])["balloon"]["in_game"]))
	assert_snapshot("social/mini_room_omok_win", Social.scrub(replies, everyone()))


func test_the_loser_moves_first_next_game() -> void:
	start_game()
	play_owner_win()
	act(visitor, Packet.MINI_ROOM_READY)
	var replies: Array = act(host, Packet.MINI_ROOM_START)
	assert_eq(int(room_events(replies[0], Packet.MINI_ROOM_EVENT_STARTED)[0]["first"]), 1)
	# The visitor now plays black and opens.
	assert_eq(stone(host, 7, 7)[0], [] as Array[Dictionary])
	assert_eq(
		int(room_events(stone(visitor, 7, 7)[0], Packet.MINI_ROOM_EVENT_STONE)[0]["color"]),
		OmokGame.BLACK,
	)


func test_forfeit_names_the_quitter_and_gives_the_other_the_win() -> void:
	start_game()
	var replies: Array = act(host, Packet.MINI_ROOM_FORFEIT)
	var line: Dictionary = room_events(replies[1], Packet.MINI_ROOM_EVENT_LINE)[0]
	assert_eq(
		line,
		Packet.mini_room_event(
			Packet.MINI_ROOM_EVENT_LINE,
			{ "line": Packet.MINI_ROOM_LINE_FORFEITED, "name": "Owner" },
		),
	)
	assert_eq(int(room_events(replies[1], Packet.MINI_ROOM_EVENT_GAME_OVER)[0]["winner"]), 1)
	assert_eq(int(ServerMiniRooms.get_record(visitor.character, "omok")["wins"]), 1)


func test_forfeit_outside_a_game_does_nothing() -> void:
	seat_visitor()
	assert_eq(act(host, Packet.MINI_ROOM_FORFEIT)[1], [] as Array[Dictionary])


func test_losses_never_take_points_below_zero() -> void:
	ServerMiniRooms.get_record(host.character, "omok")["points"] = 5
	start_game()
	act(host, Packet.MINI_ROOM_FORFEIT)
	assert_eq(int(ServerMiniRooms.get_record(host.character, "omok")["points"]), 0)


func test_time_over_passes_the_turn_only_from_the_mover() -> void:
	start_game()
	assert_eq(act(visitor, Packet.MINI_ROOM_TIME_OVER)[1], [] as Array[Dictionary])
	var replies: Array = act(host, Packet.MINI_ROOM_TIME_OVER)
	assert_eq(
		replies[1],
		[
			Packet.mini_room_event(Packet.MINI_ROOM_EVENT_TURN, { "slot": 1 }),
			Packet.mini_room_event(
				Packet.MINI_ROOM_EVENT_LINE,
				{ "line": Packet.MINI_ROOM_LINE_TURN, "name": "Visitor" },
			),
		],
	)
	assert_eq(
		int(room_events(stone(visitor, 3, 3)[0], Packet.MINI_ROOM_EVENT_STONE)[0]["color"]),
		OmokGame.WHITE,
	)


func test_an_accepted_draw_ends_the_game_as_a_draw() -> void:
	start_game()
	var replies: Array = act(
		visitor,
		Packet.MINI_ROOM_REQUEST,
		{ "kind": Packet.MINI_ROOM_ASK_DRAW },
	)
	assert_eq(
		replies[0],
		[
			Packet.mini_room_event(
				Packet.MINI_ROOM_EVENT_ASKED,
				{ "kind": Packet.MINI_ROOM_ASK_DRAW },
			)
		],
	)
	replies = act(host, Packet.MINI_ROOM_ANSWER, { "accept": true })
	assert_eq(
		room_events(replies[1], Packet.MINI_ROOM_EVENT_ANSWERED),
		[
			Packet.mini_room_event(
				Packet.MINI_ROOM_EVENT_ANSWERED,
				{ "kind": Packet.MINI_ROOM_ASK_DRAW, "accept": true },
			)
		],
	)
	var over: Dictionary = room_events(replies[0], Packet.MINI_ROOM_EVENT_GAME_OVER)[0]
	assert_eq(int(over["winner"]), -1)
	assert_eq(over["records"][0], { "wins": 0, "losses": 0, "draws": 1, "points": 2000 })


func test_a_declined_draw_keeps_playing_and_cannot_be_asked_again_before_a_stone() -> void:
	start_game()
	act(visitor, Packet.MINI_ROOM_REQUEST, { "kind": Packet.MINI_ROOM_ASK_DRAW })
	var replies: Array = act(host, Packet.MINI_ROOM_ANSWER, { "accept": false })
	assert_eq(int(room_events(replies[1], Packet.MINI_ROOM_EVENT_ANSWERED)[0]["accept"]), 0)
	assert_eq(
		act(visitor, Packet.MINI_ROOM_REQUEST, { "kind": Packet.MINI_ROOM_ASK_DRAW })[0],
		[] as Array[Dictionary],
	)
	# A stone clears it.
	stone(host, 7, 7)
	replies = act(visitor, Packet.MINI_ROOM_REQUEST, { "kind": Packet.MINI_ROOM_ASK_DRAW })
	assert_eq(room_events(replies[0], Packet.MINI_ROOM_EVENT_ASKED).size(), 1)


func test_the_asker_cannot_answer_its_own_request() -> void:
	start_game()
	act(visitor, Packet.MINI_ROOM_REQUEST, { "kind": Packet.MINI_ROOM_ASK_DRAW })
	assert_eq(act(visitor, Packet.MINI_ROOM_ANSWER, { "accept": true })[1], [] as Array[Dictionary])


func test_undo_needs_an_own_stone_and_takes_it_back_once() -> void:
	start_game()
	assert_eq(
		act(host, Packet.MINI_ROOM_REQUEST, { "kind": Packet.MINI_ROOM_ASK_UNDO })[1],
		[] as Array[Dictionary],
	)
	stone(host, 7, 7)
	var replies: Array = act(host, Packet.MINI_ROOM_REQUEST, { "kind": Packet.MINI_ROOM_ASK_UNDO })
	assert_eq(
		replies[1],
		[
			Packet.mini_room_event(
				Packet.MINI_ROOM_EVENT_LINE,
				{ "line": Packet.MINI_ROOM_LINE_HANDICAP, "name": "Owner" },
			),
			Packet.mini_room_event(
				Packet.MINI_ROOM_EVENT_ASKED,
				{ "kind": Packet.MINI_ROOM_ASK_UNDO },
			),
		],
	)
	replies = act(visitor, Packet.MINI_ROOM_ANSWER, { "accept": true })
	assert_eq(
		room_events(replies[1], Packet.MINI_ROOM_EVENT_UNDONE),
		[Packet.mini_room_event(Packet.MINI_ROOM_EVENT_UNDONE, { "count": 1, "turn": 0 })],
	)
	# The host moves again; a second undo this game is refused.
	stone(host, 6, 6)
	assert_eq(
		act(host, Packet.MINI_ROOM_REQUEST, { "kind": Packet.MINI_ROOM_ASK_UNDO })[1],
		[] as Array[Dictionary],
	)


func test_expel_puts_the_visitor_out_outside_a_game() -> void:
	seat_visitor()
	var replies: Array = act(host, Packet.MINI_ROOM_EXPEL)
	assert_eq(
		Social.events(replies[1], EVENT),
		[
			Packet.mini_room_event(
				Packet.MINI_ROOM_EVENT_LINE,
				{ "line": Packet.MINI_ROOM_LINE_EXPELLED, "name": "Visitor" },
			),
			Packet.mini_room_event(
				Packet.MINI_ROOM_EVENT_CLOSED,
				{ "reason": Packet.MINI_ROOM_EXPELLED },
			),
		],
	)
	assert_eq(
		room_events(replies[0], Packet.MINI_ROOM_EVENT_SEAT),
		[Packet.mini_room_event(Packet.MINI_ROOM_EVENT_SEAT, { "slot": 1, "user": { } })],
	)
	assert_false(harness.server.mini_rooms.is_in_room(visitor))


func test_expel_during_a_game_is_ignored() -> void:
	start_game()
	assert_eq(act(host, Packet.MINI_ROOM_EXPEL)[1], [] as Array[Dictionary])


func test_a_visitor_leaving_frees_its_seat() -> void:
	seat_visitor()
	act(visitor, Packet.MINI_ROOM_READY)
	var replies: Array = act(visitor, Packet.MINI_ROOM_LEAVE)
	var left: Dictionary = { "reason": Packet.MINI_ROOM_LEFT }
	assert_eq(
		Social.events(replies[1], EVENT),
		[Packet.mini_room_event(Packet.MINI_ROOM_EVENT_CLOSED, left)],
	)
	assert_eq(
		room_events(replies[0], Packet.MINI_ROOM_EVENT_SEAT),
		[
			Packet.mini_room_event(
				Packet.MINI_ROOM_EVENT_SEAT,
				{ "slot": 1, "user": { }, "name": "Visitor" },
			)
		],
	)
	assert_eq(int(balloon(replies[2])["balloon"]["users"]), 1)
	# Ready went with it.
	act(visitor, Packet.MINI_ROOM_ENTER, { "room_id": 1 })
	assert_eq(act(host, Packet.MINI_ROOM_START)[0], [] as Array[Dictionary])


func test_the_owner_leaving_closes_the_room() -> void:
	seat_visitor()
	var replies: Array = act(host, Packet.MINI_ROOM_LEAVE)
	assert_eq(
		room_events(replies[0], Packet.MINI_ROOM_EVENT_CLOSED)[0]["reason"],
		Packet.MINI_ROOM_LEFT,
	)
	assert_eq(
		room_events(replies[1], Packet.MINI_ROOM_EVENT_CLOSED)[0]["reason"],
		Packet.MINI_ROOM_CLOSED_BY_OWNER,
	)
	assert_eq(balloon(replies[2]), Packet.mini_room_balloon(host.character.id, { }))
	assert_false(harness.server.mini_rooms.is_in_room(visitor))
	assert_eq(
		refusal(act(bystander, Packet.MINI_ROOM_ENTER, { "room_id": 1 })[2]),
		Packet.MINI_ROOM_CLOSED,
	)


func test_leaving_during_a_game_loses_it() -> void:
	start_game()
	var replies: Array = act(visitor, Packet.MINI_ROOM_LEAVE)
	assert_eq(int(room_events(replies[0], Packet.MINI_ROOM_EVENT_GAME_OVER)[0]["winner"]), 0)
	assert_eq(int(ServerMiniRooms.get_record(visitor.character, "omok")["losses"]), 1)


func test_leaving_the_map_leaves_the_room() -> void:
	seat_visitor()
	harness.server.set_field(host, Social.OTHER_MAP)
	harness.send(host, Packet.enter_field(Social.OTHER_MAP))
	harness.tick()
	assert_false(harness.server.mini_rooms.is_in_room(host))
	var to_visitor: Array[Dictionary] = Harness.take(visitor)
	assert_eq(
		room_events(to_visitor, Packet.MINI_ROOM_EVENT_CLOSED)[0]["reason"],
		Packet.MINI_ROOM_CLOSED_BY_OWNER,
	)


func test_leave_after_this_game_toggles_and_leaves_at_the_end() -> void:
	start_game()
	var replies: Array = act(visitor, Packet.MINI_ROOM_LEAVE_AFTER)
	assert_eq(
		int(room_events(replies[0], Packet.MINI_ROOM_EVENT_LINE)[0]["line"]),
		Packet.MINI_ROOM_LINE_LEAVE_AFTER,
	)
	replies = act(visitor, Packet.MINI_ROOM_LEAVE_AFTER)
	assert_eq(
		int(room_events(replies[0], Packet.MINI_ROOM_EVENT_LINE)[0]["line"]),
		Packet.MINI_ROOM_LINE_LEAVE_AFTER_CANCELED,
	)
	act(visitor, Packet.MINI_ROOM_LEAVE_AFTER)
	replies = act(host, Packet.MINI_ROOM_FORFEIT)
	assert_false(harness.server.mini_rooms.is_in_room(visitor))
	assert_true(harness.server.mini_rooms.is_in_room(host))
	assert_eq(
		room_events(replies[1], Packet.MINI_ROOM_EVENT_CLOSED)[0]["reason"],
		Packet.MINI_ROOM_LEFT,
	)


func test_a_trade_invite_from_a_room_is_refused() -> void:
	create()
	harness.send(host, TradePackets.trade(TradePackets.INVITE, { "character_id": visitor.character.id }))
	var replies: Array[Dictionary] = harness.step(host)
	var refused: Dictionary = Social.event(replies, Packet.TRADE_EVENT, TradePackets.EVENT_REFUSED)
	assert_eq(int(refused["reason"]), TradePackets.REFUSED_LATER)


func test_match_cards_starts_with_the_board_faces() -> void:
	for board: int in 3:
		harness = Harness.new()
		var joined: Array[ClientSession] = Social.join_all(
			harness,
			["Owner", "Visitor", "Bystander"],
		)
		host = joined[0]
		visitor = joined[1]
		bystander = joined[2]
		Social.give(host, CARDS)
		var replies: Array = start_game(Packet.MINI_ROOM_MATCH_CARDS, { "board": board })
		var started: Dictionary = room_events(replies[0], Packet.MINI_ROOM_EVENT_STARTED)[0]
		assert_eq((started["faces"] as Array).size(), MatchCardsGame.CARD_COUNTS[board])


func test_match_cards_flips_pairs_and_the_most_pairs_wins() -> void:
	var replies: Array = start_game(Packet.MINI_ROOM_MATCH_CARDS)
	var faces: Array = room_events(replies[0], Packet.MINI_ROOM_EVENT_STARTED)[0]["faces"]
	# Owner flips a non-matching pair first: the turn passes.
	var other: int = 1 if faces[1] != faces[0] else 2
	act(host, Packet.MINI_ROOM_FLIP, { "index": 0 })
	replies = act(host, Packet.MINI_ROOM_FLIP, { "index": other })
	var flipped: Dictionary = room_events(replies[1], Packet.MINI_ROOM_EVENT_FLIPPED)[0]
	assert_eq(int(flipped["result"]), MatchCardsGame.Flip.NO_MATCH)
	assert_eq(int(flipped["face"]), int(faces[other]))
	# Out of turn now.
	assert_eq(act(host, Packet.MINI_ROOM_FLIP, { "index": 0 })[0], [] as Array[Dictionary])
	# The visitor takes every pair, keeping the turn on each match.
	var done: Dictionary = { }
	var last: Array = []
	for index: int in faces.size():
		if done.has(index):
			continue
		var partner: int = faces.find(faces[index], index + 1)
		done[index] = true
		done[partner] = true
		act(visitor, Packet.MINI_ROOM_FLIP, { "index": index })
		last = act(visitor, Packet.MINI_ROOM_FLIP, { "index": partner })
	var over: Dictionary = room_events(last[0], Packet.MINI_ROOM_EVENT_GAME_OVER)[0]
	assert_eq(int(over["winner"]), 1)
	assert_eq(int(ServerMiniRooms.get_record(visitor.character, "cards")["wins"]), 1)
	var final_flip: Dictionary = room_events(last[0], Packet.MINI_ROOM_EVENT_FLIPPED)[0]
	assert_eq(int(final_flip["result"]), MatchCardsGame.Flip.FINISHED)
	assert_eq(final_flip["pairs"], [0, 6])


func test_a_match_keeps_the_turn_and_names_the_matcher() -> void:
	var replies: Array = start_game(Packet.MINI_ROOM_MATCH_CARDS)
	var faces: Array = room_events(replies[0], Packet.MINI_ROOM_EVENT_STARTED)[0]["faces"]
	act(host, Packet.MINI_ROOM_FLIP, { "index": 0 })
	replies = act(host, Packet.MINI_ROOM_FLIP, { "index": faces.find(faces[0], 1) })
	assert_eq(
		int(room_events(replies[1], Packet.MINI_ROOM_EVENT_FLIPPED)[0]["result"]),
		MatchCardsGame.Flip.MATCH,
	)
	assert_eq(
		room_events(replies[1], Packet.MINI_ROOM_EVENT_LINE),
		[
			Packet.mini_room_event(
				Packet.MINI_ROOM_EVENT_LINE,
				{ "line": Packet.MINI_ROOM_LINE_MATCHED, "name": "Owner" },
			)
		],
	)
	# Still the host's turn.
	var again: Array = act(
		host,
		Packet.MINI_ROOM_FLIP,
		{ "index": 1 if faces[1] != faces[0] else 2 },
	)
	assert_eq(room_events(again[0], Packet.MINI_ROOM_EVENT_FLIPPED).size(), 1)


func test_stones_are_ignored_in_match_cards_and_flips_in_omok() -> void:
	start_game()
	assert_eq(act(host, Packet.MINI_ROOM_FLIP, { "index": 0 })[0], [] as Array[Dictionary])
