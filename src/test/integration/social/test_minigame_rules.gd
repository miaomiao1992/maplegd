## The mini games' server rules on their own (server/omok_game.gd,
## server/match_cards_game.gd; social.md "Mini games" 6-7): Omok's turns,
## five in a row, double threes, undo and the full-board draw; Match Cards'
## seeded deck, flips, pairs and the winner.
extends "res://test/fixtures/cw_test.gd"


func test_black_moves_first() -> void:
	var game := OmokGame.new()
	assert_eq(game.place(7, 7, OmokGame.WHITE), OmokGame.Move.NOT_YOUR_TURN)
	assert_eq(game.place(7, 7, OmokGame.BLACK), OmokGame.Move.OK)
	assert_eq(game.turn, OmokGame.WHITE)
	assert_eq(game.get_cell(7, 7), OmokGame.BLACK)


func test_occupied_and_off_board_cells_are_refused() -> void:
	var game := OmokGame.new()
	game.place(0, 0, OmokGame.BLACK)
	assert_eq(game.place(0, 0, OmokGame.WHITE), OmokGame.Move.OCCUPIED)
	assert_eq(game.place(15, 0, OmokGame.WHITE), OmokGame.Move.OCCUPIED)
	assert_eq(game.place(-1, 3, OmokGame.WHITE), OmokGame.Move.OCCUPIED)
	assert_eq(game.get_cell(15, 0), -1)


## Plays [param black] for black and [param white] for white, alternating;
## returns the last move's result.
func play(game: OmokGame, black: Array, white: Array) -> OmokGame.Move:
	var result: OmokGame.Move = OmokGame.Move.OK
	for index: int in black.size():
		result = game.place(black[index].x, black[index].y, OmokGame.BLACK)
		if index < white.size():
			result = game.place(white[index].x, white[index].y, OmokGame.WHITE)
	return result


func test_five_in_a_row_wins_in_every_direction() -> void:
	var lines: Dictionary = {
		"row": Vector2i(1, 0),
		"column": Vector2i(0, 1),
		"diagonal": Vector2i(1, 1),
		"anti-diagonal": Vector2i(1, -1),
	}
	for line: String in lines:
		var step: Vector2i = lines[line]
		var game := OmokGame.new()
		var black: Array = []
		var white: Array = []
		for index: int in 5:
			black.append(Vector2i(5, 7) + step * index)
			white.append(Vector2i(index * 3 % 15, 0 if step.y >= 0 else 14))
		assert_eq(play(game, black, white.slice(0, 4)), OmokGame.Move.WIN, line)


func test_six_in_a_row_also_wins() -> void:
	var game := OmokGame.new()
	# Black at x 0-2 and 4-5 on row 7, then 3 joins them into six.
	var black: Array = [
		Vector2i(0, 7),
		Vector2i(1, 7),
		Vector2i(2, 7),
		Vector2i(4, 7),
		Vector2i(5, 7),
	]
	var white: Array = [
		Vector2i(0, 0),
		Vector2i(2, 0),
		Vector2i(4, 0),
		Vector2i(6, 0),
		Vector2i(8, 0),
	]
	play(game, black, white)
	assert_eq(game.place(3, 7, OmokGame.BLACK), OmokGame.Move.WIN)


func test_two_open_threes_at_once_are_refused_for_both_colors() -> void:
	for color: int in [OmokGame.BLACK, OmokGame.WHITE]:
		var game := OmokGame.new()
		var mine: Array = [Vector2i(5, 7), Vector2i(7, 5), Vector2i(6, 7), Vector2i(7, 6)]
		var theirs: Array = [
			Vector2i(0, 0),
			Vector2i(0, 2),
			Vector2i(0, 4),
			Vector2i(0, 6),
			Vector2i(0, 8),
		]
		if color == OmokGame.BLACK:
			play(game, mine, theirs.slice(0, 4))
		else:
			play(game, theirs, mine)
		assert_eq(game.place(7, 7, color), OmokGame.Move.DOUBLE_THREE)
		assert_eq(game.get_cell(7, 7), OmokGame.EMPTY, "the stone is taken back")
		assert_eq(game.turn, color, "still that color's turn")


func test_a_blocked_three_is_no_open_three() -> void:
	var game := OmokGame.new()
	# The row three is capped by a white stone at (4,7).
	var black: Array = [Vector2i(5, 7), Vector2i(7, 5), Vector2i(6, 7), Vector2i(7, 6)]
	var white: Array = [Vector2i(4, 7), Vector2i(0, 2), Vector2i(0, 4), Vector2i(0, 6)]
	play(game, black, white)
	assert_eq(game.place(7, 7, OmokGame.BLACK), OmokGame.Move.OK)


## Five beats the double-three rule: (7,7) closes the row 3-7 while making
## open threes on its column and diagonal.
func test_a_double_three_that_makes_five_wins() -> void:
	var game := OmokGame.new()
	var black: Array = [
		Vector2i(3, 7),
		Vector2i(4, 7),
		Vector2i(5, 7),
		Vector2i(7, 5),
		Vector2i(5, 5),
		Vector2i(7, 6),
		Vector2i(6, 6),
		Vector2i(6, 7),
	]
	var white: Array = []
	for row: int in range(0, 16, 2):
		white.append(Vector2i(0, row))
	assert_eq(play(game, black, white), OmokGame.Move.OK)
	assert_eq(game.place(7, 7, OmokGame.BLACK), OmokGame.Move.WIN)


func test_undo_takes_back_the_colors_last_stone_and_everything_after() -> void:
	var game := OmokGame.new()
	game.place(1, 1, OmokGame.BLACK)
	game.place(2, 2, OmokGame.WHITE)
	game.place(3, 3, OmokGame.BLACK)
	game.place(4, 4, OmokGame.WHITE)
	assert_true(game.undo(OmokGame.BLACK))
	assert_eq(game.history, [[1, 1, OmokGame.BLACK], [2, 2, OmokGame.WHITE]] as Array[Array])
	assert_eq(game.get_cell(3, 3), OmokGame.EMPTY)
	assert_eq(game.get_cell(4, 4), OmokGame.EMPTY)
	assert_eq(game.turn, OmokGame.BLACK)


func test_undo_without_a_stone_fails() -> void:
	var game := OmokGame.new()
	game.place(1, 1, OmokGame.BLACK)
	assert_false(game.undo(OmokGame.WHITE))
	assert_eq(game.history.size(), 1)


func test_time_over_passes_the_turn() -> void:
	var game := OmokGame.new()
	game.pass_turn()
	assert_eq(game.turn, OmokGame.WHITE)
	game.pass_turn()
	assert_eq(game.turn, OmokGame.BLACK)


func test_the_last_free_cell_without_five_is_a_draw() -> void:
	var game := OmokGame.new()
	game.cells.fill(OmokGame.WHITE)
	game.cells[0] = OmokGame.EMPTY
	for index: int in OmokGame.SIZE * OmokGame.SIZE - 1:
		game.history.append([index % 15, floori(index / 15.0), OmokGame.WHITE])
	assert_eq(game.place(0, 0, OmokGame.BLACK), OmokGame.Move.DRAW)


func test_decks_hold_pairs_for_each_board() -> void:
	for board: int in 3:
		var random := RandomNumberGenerator.new()
		random.seed = 7
		var game := MatchCardsGame.new(board, 0, random)
		assert_eq(game.faces.size(), MatchCardsGame.CARD_COUNTS[board])
		var counts: Dictionary = { }
		for face: int in game.faces:
			counts[face] = int(counts.get(face, 0)) + 1
			assert_between(face, 0, MatchCardsGame.FACES - 1)
		for face: int in counts:
			assert_eq(counts[face], 2, "face %d comes in a pair" % face)
	assert_eq(MatchCardsGame.new(9, 0, null).faces.size(), 30, "boards past 2 use the largest")


func test_a_seeded_deck_is_repeatable() -> void:
	var decks: Array = []
	for run: int in 2:
		var random := RandomNumberGenerator.new()
		random.seed = 12345
		decks.append(MatchCardsGame.new(1, 0, random).faces)
	assert_eq(decks[0], decks[1])
	assert_snapshot("social/match_cards_seed_12345_board_1", decks[0])


func make_cards(first: int = 0) -> MatchCardsGame:
	var game := MatchCardsGame.new(0, first, null)
	game.faces.assign([0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5])
	return game


func test_flips_match_keep_the_turn_and_mismatches_pass_it() -> void:
	var game := make_cards()
	assert_eq(game.flip(1, 0), MatchCardsGame.Flip.INVALID, "not your turn")
	assert_eq(game.flip(0, 0), MatchCardsGame.Flip.FIRST)
	assert_eq(game.flip(0, 0), MatchCardsGame.Flip.INVALID, "the same card")
	assert_eq(game.flip(0, 1), MatchCardsGame.Flip.MATCH)
	assert_eq(game.pairs, [1, 0] as Array[int])
	assert_eq(game.turn, 0)
	assert_eq(game.flip(0, 1), MatchCardsGame.Flip.INVALID, "taken")
	assert_eq(game.flip(0, 12), MatchCardsGame.Flip.INVALID, "past the deck")
	game.flip(0, 2)
	assert_eq(game.flip(0, 4), MatchCardsGame.Flip.NO_MATCH)
	assert_eq(game.turn, 1)
	assert_eq(game.first_card, -1)


func test_the_last_pair_finishes_and_most_pairs_wins() -> void:
	var game := make_cards(1)
	for pair: int in 6:
		game.flip(1, pair * 2)
		var result: MatchCardsGame.Flip = game.flip(1, pair * 2 + 1)
		assert_eq(result, MatchCardsGame.Flip.FINISHED if pair == 5 else MatchCardsGame.Flip.MATCH)
	assert_eq(game.get_winner(), 1)


func test_equal_pairs_are_a_draw() -> void:
	var game := make_cards()
	game.pairs.assign([3, 3])
	assert_eq(game.get_winner(), -1)
	game.pairs.assign([4, 2])
	assert_eq(game.get_winner(), 0)


func test_time_over_closes_a_half_flip_and_passes() -> void:
	var game := make_cards()
	game.flip(0, 0)
	game.pass_turn()
	assert_eq(game.first_card, -1)
	assert_eq(game.turn, 1)
