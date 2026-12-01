## MatchCardsGame (server/match_cards_game.gd; social.md "Mini games" 7): 12 / 20 / 30 cards in
## pairs of faces 0-14, two flips a turn, a pair scores and plays again, a miss passes the turn,
## most pairs wins.
extends "res://test/fixtures/cw_test.gd"


func make_game(board: int, first: int = 0, seed_value: int = 5) -> MatchCardsGame:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	return MatchCardsGame.new(board, first, random)


## The index of the other card with [param index]'s face.
func find_pair(game: MatchCardsGame, index: int) -> int:
	for other: int in game.faces.size():
		if other != index and game.faces[other] == game.faces[index]:
			return other
	return -1


## A card whose face differs from [param index]'s and isn't taken.
func find_other(game: MatchCardsGame, index: int) -> int:
	for other: int in game.faces.size():
		if game.faces[other] != game.faces[index] and not game.taken[other]:
			return other
	return -1


func test_board_sizes_and_pairs() -> void:
	for board: int in 3:
		var game: MatchCardsGame = make_game(board)
		assert_eq(game.faces.size(), MatchCardsGame.CARD_COUNTS[board])
		assert_eq(game.taken.size(), game.faces.size())
		var counts: Dictionary = { }
		for face: int in game.faces:
			assert_between(face, 0, 14)
			counts[face] = int(counts.get(face, 0)) + 1
		assert_eq(counts.size(), game.faces.size() >> 1, "distinct faces")
		for face: int in counts:
			assert_eq(counts[face], 2, "face %d twice" % face)
	assert_eq(make_game(9).faces.size(), 30, "boards past 2 clamp")
	assert_eq(make_game(-1).faces.size(), 12)


func test_seeded_shuffle_snapshot() -> void:
	var table: Array = []
	for board: int in 3:
		table.append(make_game(board, 0, 77).faces)
	assert_eq(make_game(2, 0, 77).faces, table[2], "same seed, same board")
	assert_snapshot("server/match_cards_seed77", table)


func test_first_player_and_turn_checks() -> void:
	var game: MatchCardsGame = make_game(0, 1)
	assert_eq(game.turn, 1)
	assert_eq(game.flip(0, 0), MatchCardsGame.Flip.INVALID, "not your turn")
	assert_eq(game.flip(1, -1), MatchCardsGame.Flip.INVALID)
	assert_eq(game.flip(1, 12), MatchCardsGame.Flip.INVALID)
	assert_eq(game.flip(1, 0), MatchCardsGame.Flip.FIRST)
	assert_eq(game.first_card, 0)
	assert_eq(game.flip(1, 0), MatchCardsGame.Flip.INVALID, "the same card twice")


func test_a_miss_passes_the_turn() -> void:
	var game: MatchCardsGame = make_game(0)
	game.flip(0, 0)
	assert_eq(game.flip(0, find_other(game, 0)), MatchCardsGame.Flip.NO_MATCH)
	assert_eq(game.turn, 1)
	assert_eq(game.first_card, -1)
	assert_eq(game.pairs, [0, 0])


func test_a_pair_scores_and_plays_again() -> void:
	var game: MatchCardsGame = make_game(0)
	var pair: int = find_pair(game, 0)
	game.flip(0, 0)
	assert_eq(game.flip(0, pair), MatchCardsGame.Flip.MATCH)
	assert_eq(game.turn, 0)
	assert_eq(game.pairs, [1, 0])
	assert_true(game.taken[0] and game.taken[pair])
	assert_eq(game.flip(0, 0), MatchCardsGame.Flip.INVALID, "taken cards can't flip")


func test_last_pair_finishes_and_most_pairs_wins() -> void:
	var game: MatchCardsGame = make_game(0)
	var result: MatchCardsGame.Flip = MatchCardsGame.Flip.FIRST
	for index: int in game.faces.size():
		if game.taken[index]:
			continue
		game.flip(0, index)
		result = game.flip(0, find_pair(game, index))
	assert_eq(result, MatchCardsGame.Flip.FINISHED)
	assert_eq(game.pairs, [6, 0])
	assert_eq(game.get_winner(), 0)


func test_tie_is_a_draw() -> void:
	var game: MatchCardsGame = make_game(0)
	assert_eq(game.get_winner(), -1)
	game.pairs = [3, 4]
	assert_eq(game.get_winner(), 1)


func test_pass_turn_closes_a_half_flip() -> void:
	var game: MatchCardsGame = make_game(0)
	game.flip(0, 3)
	game.pass_turn()
	assert_eq(game.first_card, -1)
	assert_eq(game.turn, 1)
