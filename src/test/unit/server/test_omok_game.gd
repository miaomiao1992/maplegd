## OmokGame (server/omok_game.gd; social.md "Mini games" 6): 15 x 15, black first, five or more in a
## row wins, a move making two open threes is refused, a full board draws, undo takes back the
## mover's last stone and everything after it.
extends "res://test/fixtures/cw_test.gd"

const B: int = OmokGame.BLACK
const W: int = OmokGame.WHITE


## Plays [x, y] moves alternately from black; returns the last result.
func play(game: OmokGame, moves: Array) -> OmokGame.Move:
	var result: OmokGame.Move = OmokGame.Move.OK
	for move: Array in moves:
		result = game.place(move[0], move[1], game.turn)
	return result


func test_new_board() -> void:
	var game := OmokGame.new()
	assert_eq(game.cells.size(), 225)
	assert_eq(game.turn, B)
	assert_eq(game.get_cell(0, 0), OmokGame.EMPTY)
	assert_eq(game.get_cell(-1, 0), -1)
	assert_eq(game.get_cell(15, 3), -1)


func test_turns_alternate_and_only_the_mover_may_place() -> void:
	var game := OmokGame.new()
	assert_eq(game.place(7, 7, W), OmokGame.Move.NOT_YOUR_TURN)
	assert_eq(game.place(7, 7, B), OmokGame.Move.OK)
	assert_eq(game.turn, W)
	assert_eq(game.place(7, 7, W), OmokGame.Move.OCCUPIED)
	assert_eq(game.turn, W, "a refused move keeps the turn")
	assert_eq(game.place(8, 7, W), OmokGame.Move.OK)
	assert_eq(game.history, [[7, 7, B], [8, 7, W]])


func test_five_in_a_row_wins() -> void:
	var game := OmokGame.new()
	var result: OmokGame.Move = play(
		game,
		[[0, 0], [0, 5], [1, 0], [1, 5], [2, 0], [2, 5], [3, 0], [3, 5], [4, 0]],
	)
	assert_eq(result, OmokGame.Move.WIN)
	assert_eq(game.turn, B, "the turn doesn't pass on a win")


func test_vertical_and_diagonal_wins() -> void:
	var vertical := OmokGame.new()
	assert_eq(
		play(vertical, [[3, 3], [9, 0], [3, 4], [9, 2], [3, 5], [9, 4], [3, 6], [9, 6], [3, 7]]),
		OmokGame.Move.WIN,
	)
	var diagonal := OmokGame.new()
	assert_eq(
		play(
			diagonal,
			[[14, 0], [0, 0], [13, 1], [0, 2], [12, 2], [0, 4], [11, 3], [0, 6], [10, 4]],
		),
		OmokGame.Move.WIN,
	)


func test_white_can_win_too() -> void:
	var game := OmokGame.new()
	var moves: Array = [
		[0, 14],
		[5, 5],
		[2, 14],
		[5, 6],
		[4, 14],
		[5, 7],
		[6, 14],
		[5, 8],
		[8, 14],
		[5, 9],
	]
	assert_eq(play(game, moves), OmokGame.Move.WIN)
	assert_eq(game.get_cell(5, 9), W)


## Freestyle (assumed): six in a row also wins.
func test_six_in_a_row_wins() -> void:
	var game := OmokGame.new()
	var moves: Array = [
		[0, 0],
		[0, 9],
		[1, 0],
		[0, 11],
		[2, 0],
		[0, 13],
		[4, 0],
		[14, 9],
		[5, 0],
		[14, 11],
		[3, 0],
	]
	assert_eq(play(game, moves), OmokGame.Move.WIN)


func test_four_is_not_a_win() -> void:
	var game := OmokGame.new()
	assert_eq(
		play(game, [[0, 0], [0, 9], [1, 0], [0, 11], [2, 0], [0, 13], [3, 0]]),
		OmokGame.Move.OK,
	)


## "double-3's": a move making two open threes at once is refused and the stone removed.
func test_double_three_is_refused() -> void:
	var game := OmokGame.new()
	play(game, [[5, 7], [0, 0], [6, 7], [0, 14], [7, 5], [14, 0], [7, 6], [14, 14]])
	assert_eq(game.place(7, 7, B), OmokGame.Move.DOUBLE_THREE)
	assert_eq(game.get_cell(7, 7), OmokGame.EMPTY)
	assert_eq(game.turn, B)
	assert_eq(game.history.size(), 8)


func test_one_open_three_is_allowed() -> void:
	var game := OmokGame.new()
	play(game, [[5, 7], [0, 0], [6, 7], [0, 14]])
	assert_eq(game.place(7, 7, B), OmokGame.Move.OK)


func test_a_blocked_three_is_not_open() -> void:
	var game := OmokGame.new()
	# White closes the horizontal line at (4, 7): only the vertical three is open.
	play(game, [[5, 7], [4, 7], [6, 7], [0, 14], [7, 5], [14, 0], [7, 6], [14, 14]])
	assert_eq(game.place(7, 7, B), OmokGame.Move.OK)


## The board's last free cell: no five means a draw.
func test_full_board_draws() -> void:
	var game := OmokGame.new()
	for index: int in 224:
		game.history.append([0, 0, B])
	assert_eq(game.place(7, 7, B), OmokGame.Move.DRAW)


func test_undo_takes_back_the_movers_last_stone_and_later_ones() -> void:
	var game := OmokGame.new()
	play(game, [[7, 7], [8, 8], [6, 6], [9, 9]])
	assert_true(game.undo(B))
	assert_eq(game.history, [[7, 7, B], [8, 8, W]])
	assert_eq(game.get_cell(6, 6), OmokGame.EMPTY)
	assert_eq(game.get_cell(9, 9), OmokGame.EMPTY)
	assert_eq(game.turn, B)
	assert_true(game.undo(W))
	assert_eq(game.history, [[7, 7, B]])
	assert_eq(game.turn, W)


func test_undo_without_stones_fails() -> void:
	var game := OmokGame.new()
	assert_false(game.undo(B))
	game.place(7, 7, B)
	assert_false(game.undo(W))
	assert_eq(game.turn, W, "a failed undo keeps the turn")


func test_pass_turn() -> void:
	var game := OmokGame.new()
	game.pass_turn()
	assert_eq(game.turn, W)
	game.pass_turn()
	assert_eq(game.turn, B)
