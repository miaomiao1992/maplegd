## The mini-game window (social.md "Mini games" 5-8; UI/Minigame.img, 598 × 419, both games): the board on the left,
## the players on the right (the owner, seat 0, at the left card). The room title at (397, 9); the turn frame
## "Common/turn" at (381, 32) / (495, 32) for the seat to move; the owner's mark at (456, 40); name tags nameTag0 at
## (385, 124) and nameTag1 (or emptyTag) at (499, 124) with the names (Arial 12 white, cut to 83 px) centered on
## x 429 / 543 at y 126; the avatars standing with their feet at (423, 120) / (538, 120); the score panels at
## (383, 149) / (497, 149) (the visitor's only with two users) with the points right-aligned at x 449 / 563, y 151, and
## W / L / D at x 455 / 569, y 169 / 186 / 203 (Arial 12 black). In a game the bottom bar shows "It's %s's turn." at
## (17, 393) and "Time left : %d sec." at (270, 393) (Arial 12 white). The chat log is (385, 258) 207 × 105 (16 px
## lines, wrapped at 189). Omok cells are clicked in [12 + 24x, 26 + 24x) × [33 + 24y, 47 + 24y) and drawn at
## (24x + 8, 24y + 29); Match Cards boards 0 / 1 / 2 have 4 / 5 / 6 columns from (80, 119) / (51, 85) / (23, 40), 56 × 69
## apart. The result art "Common/win|lose|draw" shows at (65, 151) after a game.
class_name MinigameWindow
extends Control

signal chat_requested(text: String)
## A button: "start", "ready", "draw", "forfeit", "expel", "undo", "leave".
signal button_pressed(button_name: String)
signal cell_clicked(x: int, y: int)
signal card_clicked(index: int)

const UI_NAME: String = "Minigame"
const FONT_SIZE: int = 12
const TITLE_AT := Vector2(397, 9)
const TURN_AT: Array[Vector2] = [Vector2(381, 32), Vector2(495, 32)]
const MARK_AT := Vector2(456, 40)
const READY_AT := Vector2(501, 39)
const TAG_AT: Array[Vector2] = [Vector2(385, 124), Vector2(499, 124)]
const NAME_CENTER_X: Array[float] = [429.0, 543.0]
const NAME_TOP: float = 126.0
const NAME_WIDTH: float = 83.0
const AVATAR_AT: Array[Vector2] = [Vector2(423, 120), Vector2(538, 120)]
const SCORE_AT: Array[Vector2] = [Vector2(383, 149), Vector2(497, 149)]
const POINTS_RIGHT: Array[float] = [449.0, 563.0]
const POINTS_TOP: float = 151.0
const RECORD_RIGHT: Array[float] = [455.0, 569.0]
const RECORD_TOPS: Array[float] = [169.0, 186.0, 203.0]
const TURN_TEXT_AT := Vector2(17, 393)
const TIME_TEXT_AT := Vector2(270, 393)
const TURN_TEXT: String = "It's %s's turn."
const TIME_TEXT: String = "Time left : %d sec."
const CHAT_AT := Vector2(385, 258)
const CHAT_SIZE := Vector2(189, 105)
const CHAT_PITCH: float = 16.0
const CHAT_SCROLL_AT := Vector2(578, 258)
const EDIT_AT := Vector2(385, 372)
const EDIT_SIZE := Vector2(141, 15)
const RESULT_AT := Vector2(65, 151)
const BUTTONS: Dictionary[String, Vector2] = {"btEnter": Vector2(531, 370), "btClaim": Vector2(572, 369),
	"btStart": Vector2(454, 226), "btReady": Vector2(454, 226), "btDraw": Vector2(433, 396),
	"btForfeit": Vector2(381, 396), "btBan": Vector2(575, 39), "btUndo": Vector2(489, 396), "btLeave": Vector2(552, 396)}
const OMOK_SIZE: int = 15
const OMOK_PITCH: float = 24.0
const CARD_COLUMNS: Array[int] = [4, 5, 6]
const CARD_ORIGINS: Array[Vector2] = [Vector2(80, 119), Vector2(51, 85), Vector2(23, 40)]
const CARD_PITCH := Vector2(56, 69)
const OWN_COLOR := Color8(0x21, 0x37, 0x54)
const OTHER_COLOR := Color8(0x00, 0x66, 0x99)
const INPUT_LIMIT: int = 70
const DRAG_HEIGHT: float = 20.0

var kind: int = Packet.MINI_ROOM_OMOK
var title: String = ""
var piece: int = 0
var board: int = 0
## Your seat.
var own_seat: int = 0
## Per seat: {"name", "look", "record"} or {}.
var users: Array = [{}, {}]
var in_game: bool = false
var visitor_ready: bool = false:
	set(value):
		visitor_ready = value
		# The R mark follows the ready toggles, not the game start's clearing (social.md "Mini games" 5).
		if not _starting:
			_ready_mark_on = value
var _ready_mark_on: bool = false
var _starting: bool = false
## The seat to move, the seat that plays black / moves first, and the turn's seconds left.
var turn_seat: int = 0
var first_seat: int = 0
var time_left: int = 0
## Omok: (x, y) → color.
var stones: Dictionary[Vector2i, int] = {}
## Match Cards: per card, the face shown (−1 face down) and whether it is taken.
var shown_faces: Array[int] = []
var taken: Array[bool] = []
## The last game's result art ("win", "lose", "draw"), "" for none.
var result_art: String = ""
var _layout: UiLayoutData
var _board_layer: Control
var _text_layer: Control
var _avatars: Array[Avatar] = [null, null]
var _log: RoomChatLog
var _input: LineEdit
var _grab: Variant = null


static func create() -> MinigameWindow:
	return MinigameWindow.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout = Assets.ui_layout(UI_NAME)
	if _layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(_layout,
			"Omok/backgrnd" if kind == Packet.MINI_ROOM_OMOK else "MatchCards/backgrnd")
	add_child(background)
	size = background.size
	_board_layer = Control.new()
	_board_layer.size = size
	_board_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board_layer.draw.connect(_draw_board)
	add_child(_board_layer)
	for seat: int in 2:
		var avatar := Avatar.new()
		avatar.position = AVATAR_AT[seat]
		avatar.visible = false
		add_child(avatar)
		_avatars[seat] = avatar
	_text_layer = Control.new()
	_text_layer.size = size
	_text_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_layer.draw.connect(_draw_texts)
	add_child(_text_layer)
	_log = RoomChatLog.new()
	_log.line_pitch = CHAT_PITCH
	_log.wrap_prefix = "  "
	_log.position = CHAT_AT
	add_child(_log)
	_log.resize_to(CHAT_SIZE)
	var scroll := UiScrollBar.new()
	scroll.pieces = "VScr4"
	scroll.position = CHAT_SCROLL_AT
	scroll.size = Vector2(15, CHAT_SIZE.y)
	add_child(scroll)
	_log.attach_scroll(scroll)
	_input = RoomChatLog.make_input(INPUT_LIMIT)
	_input.position = EDIT_AT
	_input.custom_minimum_size = Vector2.ZERO
	add_child(_input)
	_input.size = EDIT_SIZE
	_input.text_submitted.connect(_on_submitted)
	for button_name: String in BUTTONS:
		var button: TextureButton = UiSceneBuilder.make_state_button(_layout, button_name)
		button.name = button_name
		button.position = BUTTONS[button_name]
		Hud.add_button_sounds(button)
		button.pressed.connect(_on_button.bind(button_name))
		add_child(button)
	refresh()


## Shows the users (after the enter result or a seat change).
func set_users(new_users: Array) -> void:
	users = new_users
	for seat: int in 2:
		var user: Dictionary = users[seat] if seat < users.size() else {}
		_avatars[seat].visible = not user.is_empty()
		if not user.is_empty():
			_avatars[seat].wear(user.get("look", []))
			_avatars[seat].show_action(_avatars[seat].stand_action, false)
	refresh()


func add_chat_line(seat: int, sender: String, text: String) -> void:
	_log.add_line("%s : %s" % [sender, text], OWN_COLOR if seat == own_seat else OTHER_COLOR)


func add_system_line(text: String) -> void:
	_log.add_line(text, Color.BLACK)


## A new game: the board clears; Match Cards gets its faces (shown briefly by the client).
func start_game(first: int) -> void:
	in_game = true
	_starting = true
	visitor_ready = false
	_starting = false
	first_seat = first
	turn_seat = first
	result_art = ""
	stones.clear()
	var count: int = MatchCardsGame.CARD_COUNTS[clampi(board, 0, 2)]
	shown_faces.resize(count)
	shown_faces.fill(-1)
	taken.resize(count)
	taken.fill(false)
	refresh()


func refresh() -> void:
	if _layout == null:
		return
	var is_owner: bool = own_seat == 0
	var two: bool = users.size() > 1 and not (users[1] as Dictionary).is_empty()
	(get_node(^"btStart") as Control).visible = is_owner
	(get_node(^"btReady") as Control).visible = not is_owner
	(get_node(^"btStart") as TextureButton).disabled = in_game or not visitor_ready or not two
	(get_node(^"btReady") as TextureButton).disabled = in_game
	(get_node(^"btUndo") as Control).visible = kind == Packet.MINI_ROOM_OMOK
	for button_name: NodePath in [^"btDraw", ^"btForfeit", ^"btUndo"]:
		(get_node(button_name) as TextureButton).disabled = not in_game
	(get_node(^"btBan") as Control).visible = is_owner and two
	(get_node(^"btBan") as TextureButton).disabled = in_game
	(get_node(^"btClaim") as TextureButton).disabled = true
	_board_layer.queue_redraw()
	_text_layer.queue_redraw()


## The Omok cell under [param point] (window coordinates), (−1, −1) for none.
func get_cell_at(point: Vector2) -> Vector2i:
	var x: int = floori((point.x - 12.0) / OMOK_PITCH)
	var y: int = floori((point.y - 33.0) / OMOK_PITCH)
	if x < 0 or y < 0 or x >= OMOK_SIZE or y >= OMOK_SIZE:
		return Vector2i(-1, -1)
	if point.x >= 26.0 + OMOK_PITCH * x or point.y >= 47.0 + OMOK_PITCH * y:
		return Vector2i(-1, -1)
	return Vector2i(x, y)


## The card under [param point], −1 for none.
func get_card_at(point: Vector2) -> int:
	var layout_board: int = clampi(board, 0, 2)
	var back: SpriteData = _layout.get_canvas("MatchCards/card/back%d" % layout_board)
	var card_size: Vector2 = back.texture.get_size() if back != null else Vector2(49, 62)
	for index: int in shown_faces.size():
		var at: Vector2 = _get_card_position(index)
		if Rect2(at, card_size).has_point(point):
			return index
	return -1


func _get_card_position(index: int) -> Vector2:
	var columns: int = CARD_COLUMNS[clampi(board, 0, 2)]
	return CARD_ORIGINS[clampi(board, 0, 2)] + Vector2(CARD_PITCH.x * (index % columns),
			CARD_PITCH.y * floorf(float(index) / columns))


func _draw_board() -> void:
	# The turn frame sits under the avatars.
	if in_game:
		var turn: SpriteData = _get_frame("Common/turn")
		if turn != null:
			_board_layer.draw_texture(turn.texture, TURN_AT[turn_seat] - Vector2(turn.origin))
	if kind == Packet.MINI_ROOM_OMOK:
		for cell: Vector2i in stones:
			var color: String = "black" if stones[cell] == OmokGame.BLACK else "white"
			var stone: SpriteData = _get_frame("Omok/stone/%d/%s" % [piece, color])
			if stone != null:
				_board_layer.draw_texture(stone.texture, Vector2(OMOK_PITCH * cell.x + 8, OMOK_PITCH * cell.y + 29)
						- Vector2(stone.origin))
	elif in_game or shown_faces.any(func(face: int) -> bool: return face >= 0):
		for index: int in shown_faces.size():
			if taken[index]:
				continue
			var path: String = "MatchCards/card/%d" % shown_faces[index] if shown_faces[index] >= 0 \
					else "MatchCards/card/back%d" % clampi(board, 0, 2)
			var card: SpriteData = _layout.get_canvas(path)
			if card == null:
				card = _get_frame(path)
			if card != null:
				_board_layer.draw_texture(card.texture, _get_card_position(index) - Vector2(card.origin))
	if not result_art.is_empty():
		var art: SpriteData = _get_frame("Common/" + result_art)
		if art != null:
			_board_layer.draw_texture(art.texture, RESULT_AT - Vector2(art.origin))


## A canvas, or an animation's first frame.
func _get_frame(path: String) -> SpriteData:
	var canvas: SpriteData = _layout.get_canvas(path)
	if canvas != null:
		return canvas
	var animation: SpriteAnimationData = _layout.get_animation(path)
	return animation.frames[0] if animation != null and not animation.frames.is_empty() else null


func _draw_texts() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null:
		return
	var ascent: float = font.get_ascent(FONT_SIZE)
	_text_layer.draw_string(font, TITLE_AT + Vector2(0, ascent), title, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
			Color.BLACK)
	_draw_piece("Common/mark", MARK_AT)
	var two: bool = users.size() > 1 and not (users[1] as Dictionary).is_empty()
	# The visitor's R mark (H, 0x141F2A650): with two users, gray until the visitor readies, blue while ready.
	if two:
		_draw_piece("Common/readyOn" if _ready_mark_on else "Common/readyOff", READY_AT)
	else:
		_ready_mark_on = false
	for seat: int in 2:
		var user: Dictionary = users[seat] if seat < users.size() else {}
		_draw_piece("Common/nameTag%d" % seat if not user.is_empty() else "Common/emptyTag", TAG_AT[seat])
		if user.is_empty():
			continue
		var shown: String = str(user.get("name", ""))
		while shown.length() > 1 and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > NAME_WIDTH:
			shown = shown.left(-1)
		var width: float = font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		_text_layer.draw_string(font, Vector2(floorf(NAME_CENTER_X[seat] - width / 2.0), NAME_TOP + ascent), shown,
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)
		if seat == 1 and not two:
			continue
		_draw_piece("Common/score", SCORE_AT[seat])
		var record: Dictionary = user.get("record", {})
		_draw_right(font, str(int(record.get("points", 0))), POINTS_RIGHT[seat], POINTS_TOP)
		var values: Array[int] = [int(record.get("wins", 0)), int(record.get("losses", 0)), int(record.get("draws", 0))]
		for row: int in 3:
			_draw_right(font, str(values[row]), RECORD_RIGHT[seat], RECORD_TOPS[row])
	if in_game:
		var mover: Dictionary = users[turn_seat] if turn_seat < users.size() else {}
		_text_layer.draw_string(font, TURN_TEXT_AT + Vector2(0, ascent), TURN_TEXT % str(mover.get("name", "")),
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)
		_text_layer.draw_string(font, TIME_TEXT_AT + Vector2(0, ascent), TIME_TEXT % time_left,
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)


func _draw_right(font: Font, text: String, right: float, top: float) -> void:
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	_text_layer.draw_string(font, Vector2(right - width, top + font.get_ascent(FONT_SIZE)), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.BLACK)


func _draw_piece(path: String, at: Vector2) -> void:
	var sprite: SpriteData = _get_frame(path)
	if sprite != null:
		_text_layer.draw_texture(sprite.texture, at - Vector2(sprite.origin))


func _on_button(button_name: String) -> void:
	match button_name:
		"btEnter":
			_on_submitted(_input.text)
		"btStart":
			button_pressed.emit("start")
		"btReady":
			button_pressed.emit("ready")
		"btDraw":
			button_pressed.emit("draw")
		"btForfeit":
			button_pressed.emit("forfeit")
		"btBan":
			button_pressed.emit("expel")
		"btUndo":
			button_pressed.emit("undo")
		"btLeave":
			button_pressed.emit("leave")


func _on_submitted(text: String) -> void:
	if text.strip_edges().is_empty():
		_input.release_focus()
		return
	chat_requested.emit(text)
	_input.clear()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_grab = null
		if click.position.y < DRAG_HEIGHT:
			_grab = click.position
		elif in_game and kind == Packet.MINI_ROOM_OMOK:
			var cell: Vector2i = get_cell_at(click.position)
			if cell.x >= 0:
				cell_clicked.emit(cell.x, cell.y)
		elif in_game:
			var index: int = get_card_at(click.position)
			if index >= 0:
				card_clicked.emit(index)
	elif click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_grab = null
	if click != null:
		accept_event()
	var motion := event as InputEventMouseMotion
	if motion != null and _grab != null:
		position = WindowPlacement.drag(self, motion, _grab)
		accept_event()
