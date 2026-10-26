## One Match Cards game's rules (social.md "Mini games" 7; the server's half): board 0 / 1 / 2 holds 12 / 20 / 30
## cards in pairs of faces 0-14, shuffled. On a turn the player flips two cards that aren't taken; a pair is taken (+1)
## and the same player goes again, otherwise the turn passes. When every pair is taken, the most pairs wins (a tie is
## a draw).
class_name MatchCardsGame
extends RefCounted

enum Flip {
	FIRST,
	MATCH,
	NO_MATCH,
	INVALID,
	FINISHED,
}

const CARD_COUNTS: Array[int] = [12, 20, 30]
const FACES: int = 15

## The face of each card.
var faces: Array[int] = []
## Which cards are taken.
var taken: Array[bool] = []
## Whose turn: player 0 or 1.
var turn: int = 0
## Pairs taken per player.
var pairs: Array[int] = [0, 0]
## The card flipped first this turn, −1 for none.
var first_card: int = -1


## A shuffled board [param board] (0-2); [param first] moves first.
func _init(board: int = 0, first: int = 0, random: RandomNumberGenerator = null) -> void:
	var count: int = CARD_COUNTS[clampi(board, 0, CARD_COUNTS.size() - 1)]
	var face_pool: Array[int] = []
	for face: int in FACES:
		face_pool.append(face)
	_shuffle(face_pool, random)
	for pair: int in count >> 1:
		faces.append(face_pool[pair])
		faces.append(face_pool[pair])
	_shuffle(faces, random)
	taken.resize(count)
	taken.fill(false)
	turn = first


## [param player] flips card [param index].
func flip(player: int, index: int) -> Flip:
	if player != turn or index < 0 or index >= faces.size() or taken[index] or index == first_card:
		return Flip.INVALID
	if first_card < 0:
		first_card = index
		return Flip.FIRST
	var other: int = first_card
	first_card = -1
	if faces[other] != faces[index]:
		turn = 1 - turn
		return Flip.NO_MATCH
	taken[other] = true
	taken[index] = true
	pairs[player] += 1
	return (Flip.FINISHED
		if taken.all(
			func(done: bool) -> bool:
				return done,
		)
		else Flip.MATCH)


## The turn passes (time over); a half-flipped pair closes.
func pass_turn() -> void:
	first_card = -1
	turn = 1 - turn


## The winner (0 or 1), or −1 for a draw.
func get_winner() -> int:
	if pairs[0] == pairs[1]:
		return -1
	return 0 if pairs[0] > pairs[1] else 1


static func _shuffle(values: Array[int], random: RandomNumberGenerator) -> void:
	if random == null:
		values.shuffle()
		return
	for index: int in range(values.size() - 1, 0, -1):
		var other: int = random.randi_range(0, index)
		var held: int = values[index]
		values[index] = values[other]
		values[other] = held
