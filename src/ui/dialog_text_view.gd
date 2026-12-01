## Draws [DialogText] pieces (decomp/spec/ui-drawing.md "The NPC dialog"): text in Arial 12 (bold for "#e"), item /
## skill icons and the menu items. A menu item's text pieces are underlined from their left to their right + 8, 1 px
## black while the mouse is over it, dashed #919191 (3 px every 6) while it is the keyboard selection; its bullet is
## UtilDlgEx "dot1" while hovered or selected, else "dot0", at the 18-px marker's x + 10, y − 1 + (16 − 7) / 2. An
## item is hit by any of its pieces: x strictly between the piece's left and its right + 8, y strictly inside the
## 16-px text cell (the last hit wins); a press and a release on the same item picks it.
## The typewriter reveal: [member revealed] counts ticks; a text piece takes its length + 1, icons and markers none.
## Only the text before the first menu item, list header or "#w" types out: the rest shows at once.
## Live (Heena's quest item): the underline row is the text cell's top + 14, 10 px below the bullet's top.
## [member scroll] moves the text up (the NPC dialog's scroll bar, 8 px a step); a change resets the hover.
## The look is child nodes on an internal "Canvas" ([UiNodeCanvas]), made again after a change (deferred, once a
## frame).
class_name DialogTextView
extends Control

## A menu item was picked with the mouse.
signal menu_chosen(item: int)
## The mouse went over an item or skill piece ([param piece]), or off one (null).
signal tip_piece_changed(piece: DialogText.Piece)

const UNDERLINE_COLOR := Color8(0x91, 0x91, 0x91)
const HOVER_UNDERLINE_COLOR := Color.BLACK
## Glyphs sit 1 px below the text cell's top (live, as in the number dialog).
const GLYPH_DROP: int = 1
const DASH: int = 3
const DASH_PERIOD: int = 6
const UNDERLINE_EXTRA: int = 8
const BULLET_X: int = 10
## The underline's row below the text cell's top (live: 14; the RE: cell 77 → 91).
const UNDERLINE_ROW: int = 14
const CULL_SLACK: int = 5

## The pieces to draw, in order.
var pieces: Array[DialogText.Piece] = []:
	set(value):
		pieces = value
		_total = 0
		menu_items.clear()
		_typed_count = pieces.size()
		for index: int in pieces.size():
			if pieces[index].menu >= 0 or pieces[index].header or pieces[index].instant:
				_typed_count = index
				break
		for piece: DialogText.Piece in pieces.slice(0, _typed_count):
			_total += _cost(piece)
		for piece: DialogText.Piece in pieces:
			if piece.menu >= 0 and not piece.menu in menu_items:
				menu_items.append(piece.menu)
		revealed = _total
		selected = menu_items[0] if not menu_items.is_empty() else -1
## The menu items, in reading order.
var menu_items: Array[int] = []
## Reveal ticks shown (all by default).
var revealed: int = 0:
	set(value):
		revealed = clampi(value, 0, _total)
		_queue_rebuild()
## The keyboard-selected menu item (the first at the start), −1 for none.
var selected: int = -1:
	set(value):
		selected = value
		_queue_rebuild()
## How far glyphs sit below their cell's top (the NPC dialog's 15-px cells: 0, its ink 3 px below the cell, live
## 09-43-38; the 16-px layouts: [constant GLYPH_DROP]).
var glyph_drop: int = GLYPH_DROP
## The bold font (the NPC dialog sets the antialiased one, its "#e" text's live look).
var bold_font: Font:
	set(value):
		_bold_font = value
		_queue_rebuild()
	get:
		return _bold_font
## Where the layout's origin sits in this control (the NPC dialog: (−1, −1), its clip rect starting 1 px in).
var origin := Vector2.ZERO
## The NPC dialog's culling (0: off): a piece is drawn only when its top, less the scroll, is in
## [0, cull_height − CULL_SLACK); an image crossing the top edge is drawn too (clipped). Text is never cut at the
## top and a line starting too low is skipped whole (ui-drawing.md "Rich-text layout").
var cull_height: int = 0
## How far the text is scrolled up, in px.
var scroll: int = 0:
	set(value):
		if value != scroll:
			scroll = value
			_set_hovered(-1)
			_set_tip_piece(null)
			_queue_rebuild()
@export var bullet: Texture2D
@export var hovered_bullet: Texture2D

var _total: int = 0
## How many leading pieces type out; the rest (from the first menu item or header) show at once.
var _typed_count: int = 0
var _hovered: int = -1
var _tip_piece: DialogText.Piece
var _pressed: int = -1
var _font: Font
var _bold_font: Font
var _canvas: Control
var _rebuild_queued: bool = false


func _init() -> void:
	_canvas = Control.new()
	_canvas.name = "Canvas"
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas, false, Node.INTERNAL_MODE_FRONT)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_font = Assets.ui_font(DialogText.FONT_SIZE)
	if _bold_font == null:
		_bold_font = Assets.ui_font(DialogText.FONT_SIZE, true)
	_queue_rebuild()


## Makes the nodes again at the end of the frame (once, however many changes).
func _queue_rebuild() -> void:
	if not _rebuild_queued:
		_rebuild_queued = true
		_rebuild.call_deferred()


static func _cost(piece: DialogText.Piece) -> int:
	return piece.text.length() + 1 if piece.kind == DialogText.Kind.TEXT else 0


func is_fully_revealed() -> bool:
	return revealed >= _total


func reveal_all() -> void:
	revealed = _total


## Moves the keyboard selection [param step] items, stopping at the ends.
func move_selection(step: int) -> void:
	if menu_items.is_empty():
		return
	selected = menu_items[clampi(menu_items.find(selected) + step, 0, menu_items.size() - 1)]


## The scroll (a multiple of [param step]) that brings menu [param item] fully into a view [param height] tall, or
## the current one when it shows already.
func get_scroll_to(item: int, height: int, step: int) -> int:
	var top: int = -1
	var bottom: int = -1
	for piece: DialogText.Piece in pieces:
		if piece.menu == item:
			top = piece.rect.position.y if top < 0 else mini(top, piece.rect.position.y)
			bottom = maxi(bottom, piece.rect.end.y)
	if top < 0:
		return scroll
	if top < scroll:
		@warning_ignore("integer_division")
		return top / step * step
	if bottom > scroll + height:
		return ceili(float(bottom - height) / step) * step
	return scroll


## The menu item under [param at] (local), −1 for none.
func get_menu_at(at: Vector2) -> int:
	at -= origin
	at.y += scroll
	var hit: int = -1
	for piece: DialogText.Piece in pieces:
		if piece.menu < 0:
			continue
		var top: int = _cell_top(piece)
		if (
			at.x > piece.rect.position.x and at.x < piece.rect.end.x + UNDERLINE_EXTRA
			and at.y > top and at.y < top + piece.rect.size.y
		):
			hit = piece.menu
	return hit


## The item or skill piece under [param at] (local), or null: revealed pieces only, but any in a menu row
## (ui-drawing.md "NPC dialog scrolling, icon names, codes").
func get_tip_piece_at(at: Vector2) -> DialogText.Piece:
	at -= origin
	at.y += scroll
	var left: int = revealed
	for index: int in pieces.size():
		var piece: DialogText.Piece = pieces[index]
		var shown: bool = index >= _typed_count or left > 0 or piece.menu >= 0
		if piece.kind == DialogText.Kind.TEXT and index < _typed_count:
			left -= _cost(piece)
		if not shown or (piece.item_id == 0 and piece.skill_id == 0):
			continue
		if Rect2(piece.rect).has_point(at):
			return piece
	return null


func _set_tip_piece(piece: DialogText.Piece) -> void:
	if piece != _tip_piece:
		_tip_piece = piece
		tip_piece_changed.emit(piece)


## A piece's text cell top.
static func _cell_top(piece: DialogText.Piece) -> int:
	return piece.rect.position.y


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		_set_hovered(get_menu_at(motion.position))
		_set_tip_piece(get_tip_piece_at(motion.position))
		return
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	var item: int = get_menu_at(button.position)
	if button.pressed:
		_pressed = item
	elif item >= 0 and item == _pressed:
		_pressed = -1
		accept_event()
		menu_chosen.emit(item)
	else:
		_pressed = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_set_hovered(-1)
		_set_tip_piece(null)


func _set_hovered(item: int) -> void:
	if item != _hovered:
		_hovered = item
		_queue_rebuild()


## The pieces as nodes: the revealed text, the icons, the bullets and the hovered / selected underlines.
func _rebuild() -> void:
	_rebuild_queued = false
	UiNodeCanvas.clear(_canvas)
	_canvas.position = origin + Vector2(0, -scroll)
	var left: int = revealed
	for index: int in pieces.size():
		var piece: DialogText.Piece = pieces[index]
		if index >= _typed_count:
			left = maxi(left, piece.text.length() + 1)
		var at := Vector2(piece.rect.position)
		match piece.kind:
			DialogText.Kind.TEXT:
				if left <= 0:
					continue
				var font: Font = _bold_font if piece.bold else _font
				var shown: String = piece.text.left(left)
				left -= _cost(piece)
				if not _in_view(piece, false):
					continue
				if font != null:
					UiNodeCanvas.text(
						_canvas,
						font,
						at + Vector2(0, glyph_drop + font.get_ascent(DialogText.FONT_SIZE)),
						shown,
						DialogText.FONT_SIZE,
						piece.color,
					)
				if piece.menu >= 0 and (piece.menu == _hovered or piece.menu == selected):
					_add_underline(piece)
			DialogText.Kind.IMAGE:
				if left <= 0 and revealed < _total or not _in_view(piece, true):
					continue
				UiNodeCanvas.texture(_canvas, piece.texture, at)
			DialogText.Kind.BULLET:
				if left <= 0 and revealed < _total:
					continue
				if not _in_view(piece, false):
					continue
				var lit: bool = piece.menu == _hovered or piece.menu == selected
				var dot: Texture2D = hovered_bullet if lit and hovered_bullet != null else bullet
				if dot != null:
					@warning_ignore("integer_division")
					var y: int = _cell_top(piece) - 1 + (DialogText.FONT_HEIGHT - int(dot.get_size().y)) / 2
					UiNodeCanvas.texture(_canvas, dot, Vector2(piece.rect.position.x + BULLET_X, y))


## Whether [param piece] passes the culling ([member cull_height]); an [param image] may cross the top edge.
func _in_view(piece: DialogText.Piece, image: bool) -> bool:
	if cull_height <= 0:
		return true
	var top: int = piece.rect.position.y - scroll
	if top >= 0:
		return top < cull_height - CULL_SLACK
	return image and piece.rect.end.y > scroll


## The item's underline under text [param piece]: solid black when hovered, else dashed gray (selected).
func _add_underline(piece: DialogText.Piece) -> void:
	var y: float = piece.rect.position.y + UNDERLINE_ROW
	var start: int = piece.rect.position.x
	var end: int = piece.rect.end.x + UNDERLINE_EXTRA
	if piece.menu == _hovered:
		UiNodeCanvas.rect(_canvas, Rect2(start, y, end - start, 1), HOVER_UNDERLINE_COLOR)
		return
	var x: int = start
	while x < end:
		UiNodeCanvas.rect(_canvas, Rect2(x, y, mini(x + DASH, end) - x, 1), UNDERLINE_COLOR)
		x += DASH_PERIOD
