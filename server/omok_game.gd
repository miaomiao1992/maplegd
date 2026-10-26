## One Omok game's rules (social.md "Mini games" 6; the server's half, which CW keeps to itself): a 15 × 15 board,
## black moves first, five or more in a row wins (assumed: freestyle, six counts), a move that makes two open threes
## at once is refused ("double-3's", assumed for both colors as in classic Omok), and a full board is a draw. A move
## can be taken back once per player per game (the handicap, the server takes the mover's last stone).
class_name OmokGame
extends RefCounted

enum Move {
	OK,
	OCCUPIED,
	DOUBLE_THREE,
	NOT_YOUR_TURN,
	WIN,
	DRAW,
}

const SIZE: int = 15
const EMPTY: int = 0
const BLACK: int = 1
const WHITE: int = 2
const DIRECTIONS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]

## The cells, row by row: EMPTY, BLACK or WHITE.
var cells: PackedByteArray
## Whose turn: BLACK or WHITE.
var turn: int = BLACK
## The stones placed, oldest first: [x, y, color].
var history: Array[Array] = []


func _init() -> void:
	cells.resize(SIZE * SIZE)
	cells.fill(EMPTY)


func get_cell(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= SIZE or y >= SIZE:
		return -1
	return cells[y * SIZE + x]


## Places a [param color] stone at ([param x], [param y]) when it is that color's turn.
func place(x: int, y: int, color: int) -> Move:
	if color != turn:
		return Move.NOT_YOUR_TURN
	if get_cell(x, y) != EMPTY:
		return Move.OCCUPIED
	cells[y * SIZE + x] = color
	if _count_open_threes(x, y, color) >= 2 and not _makes_five(x, y, color):
		cells[y * SIZE + x] = EMPTY
		return Move.DOUBLE_THREE
	history.append([x, y, color])
	if _makes_five(x, y, color):
		return Move.WIN
	if history.size() == SIZE * SIZE:
		return Move.DRAW
	turn = WHITE if color == BLACK else BLACK
	return Move.OK


## Takes back [param color]'s last stone and any stone played after it; the turn returns to [param color]. False
## when it has none.
func undo(color: int) -> bool:
	var index: int = -1
	for at: int in range(history.size() - 1, -1, -1):
		if int(history[at][2]) == color:
			index = at
			break
	if index < 0:
		return false
	while history.size() > index:
		var stone: Array = history.pop_back()
		cells[int(stone[1]) * SIZE + int(stone[0])] = EMPTY
	turn = color
	return true


## The turn passes (time over).
func pass_turn() -> void:
	turn = WHITE if turn == BLACK else BLACK


func _makes_five(x: int, y: int, color: int) -> bool:
	for direction: Vector2i in DIRECTIONS:
		if _run_length(x, y, direction, color) >= 5:
			return true
	return false


## The stones of [param color] in a line through (x, y) along [param direction], counting (x, y).
func _run_length(x: int, y: int, direction: Vector2i, color: int) -> int:
	var count: int = 1
	for sign_: int in [1, -1]:
		var step: Vector2i = direction * sign_
		var at := Vector2i(x, y) + step
		while get_cell(at.x, at.y) == color:
			count += 1
			at += step
	return count


## How many of the four lines through the new stone at (x, y) form an open three with it.
func _count_open_threes(x: int, y: int, color: int) -> int:
	var threes: int = 0
	for direction: Vector2i in DIRECTIONS:
		if _is_open_three(x, y, direction, color):
			threes += 1
	return threes


## Whether the line through (x, y) along [param direction] holds an open three with that stone: some window of 6
## cells (edges EMPTY) whose inner 4 hold exactly 3 stones of [param color], one EMPTY and nothing else.
func _is_open_three(x: int, y: int, direction: Vector2i, color: int) -> bool:
	for start: int in range(-4, 1):
		var origin := Vector2i(x, y) + direction * start
		var contains: bool = false
		var stones: int = 0
		var blanks: int = 0
		var ok: bool = true
		for offset: int in 6:
			var at: Vector2i = origin + direction * offset
			var value: int = get_cell(at.x, at.y)
			if offset == 0 or offset == 5:
				if value != EMPTY:
					ok = false
					break
				continue
			if at == Vector2i(x, y):
				contains = true
			if value == color:
				stones += 1
			elif value == EMPTY:
				blanks += 1
			else:
				ok = false
				break
		if ok and contains and stones == 3 and blanks == 1:
			return true
	return false
