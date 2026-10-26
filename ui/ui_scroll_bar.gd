## A vertical scroll bar from a "VScr" set of UI/Basic.img (e.g. "VScr4"), or with [member horizontal] an "HScr" one
## (the Cash Shop beauty preview's ratio slider): the prev and next arrows at its ends, the base tiled between them
## and the thumb over it. While everything fits it shows the disabled pieces and no thumb.
## Piece states: 0 normal, 1 pressed, 2 mouse over. Arrows step one row and a click on the base jumps a page
## (assumed, as are the thumb's proportional travel and the disabled look).
class_name UiScrollBar
extends Control

signal scrolled(first: int)

## The image and set its pieces come from (e.g. "Basic", "VScr4"), used when the bar is loaded from a scene.
@export var pieces_ui: String = "Basic"
@export var pieces: String = ""
## Lies along x (an "HScr" set).
@export var horizontal: bool = false

const ENABLED: String = "enabled"
const DISABLED: String = "disabled"
## The thumb's button sounds: over on hover, click on press and release (audio.md 10).
const OVER_SOUND: String = "UI/BtMouseOver"
const CLICK_SOUND: String = "UI/BtMouseClick"

## A track click's jump in rows (0: a page), and the hold repeat of the arrows and the track (0 ms: none).
var page_step: int = 0
var repeat_ms: int = 0
var _repeat_left_ms: float = 0.0

## The rows there are, how many show at once and the first one shown.
var total: int = 0
var page: int = 1
var first: int = 0

var _enabled: Dictionary = { }
var _disabled: Dictionary = { }
## The piece under the mouse ("prev", "next", "thumb") and the one held down.
var _hovered: String = ""
var _held: String = ""
var _drag_from_y: float = 0.0
var _drag_from_first: int = 0


## The internal holder of the look's nodes ([UiNodeCanvas]); the first look is made at the end of the frame.
var _canvas: Control = _make_canvas()
var _repaint_queued: bool = false


func _make_canvas() -> Control:
	var canvas: Control = UiNodeCanvas.make_canvas(self)
	_queue_repaint()
	# The look follows the size (a drawn control redrew on a resize).
	resized.connect(_queue_repaint)
	return canvas


## Makes the nodes again at the end of the frame (once, however many changes).
func _queue_repaint() -> void:
	if not _repaint_queued:
		_repaint_queued = true
		_repaint.call_deferred()


func _ready() -> void:
	if _enabled.is_empty() and not pieces.is_empty():
		var layout: UiLayoutData = Assets.ui_layout(pieces_ui)
		if layout != null:
			set_pieces(layout, pieces)


## Uses the pieces of [param path] (e.g. "VScr4") in [param layout].
func set_pieces(layout: UiLayoutData, path: String) -> void:
	pieces = path
	_enabled = layout.get_set("%s/%s" % [path, ENABLED])
	_disabled = layout.get_set("%s/%s" % [path, DISABLED])
	var base: SpriteData = _enabled.get("base")
	if base != null:
		if horizontal:
			size.y = base.texture.get_height()
		else:
			size.x = base.texture.get_width()
	_queue_repaint()


## [param texture]'s length along the bar.
func _along(texture: Texture2D) -> float:
	return texture.get_width() if horizontal else texture.get_height()


func _length() -> float:
	return size.x if horizontal else size.y


## The point [param at] px along the bar.
func _at(at: float) -> Vector2:
	return Vector2(at, 0.0) if horizontal else Vector2(0.0, at)


## Shows [param new_total] rows, [param new_page] at a time, from [param new_first].
func set_range(new_total: int, new_page: int, new_first: int) -> void:
	total = new_total
	page = maxi(new_page, 1)
	first = clampi(new_first, 0, get_last_first())
	_queue_repaint()


## The first row shown when scrolled to the end.
func get_last_first() -> int:
	return maxi(total - page, 0)


func is_scrollable() -> bool:
	return total > page


## The look as nodes on the internal canvas (made again after a change).
func _repaint() -> void:
	_repaint_queued = false
	UiNodeCanvas.clear(_canvas)
	var look: Dictionary = _enabled if is_scrollable() else _disabled
	var prev: Texture2D = _get_texture(look, "prev")
	var next: Texture2D = _get_texture(look, "next")
	var base: Texture2D = _get_texture(look, "base")
	if prev == null or next == null or base == null:
		return
	var y: float = _along(prev)
	var bottom: float = _length() - _along(next)
	while y < bottom:
		var length: float = minf(_along(base), bottom - y)
		var piece := Vector2(length, base.get_height()) if horizontal else Vector2(base.get_width(), length)
		UiNodeCanvas.region(_canvas, base, Rect2(_at(y), piece), Rect2(Vector2.ZERO, piece))
		y += length
	UiNodeCanvas.texture(_canvas, prev, Vector2.ZERO)
	UiNodeCanvas.texture(_canvas, next, _at(bottom))
	if is_scrollable():
		var thumb: Texture2D = _get_texture(look, "thumb")
		if thumb != null:
			UiNodeCanvas.texture(_canvas, thumb, _at(_get_thumb_top(thumb)))


## Piece [param piece] in its current state ("prev0", "thumb2" …; the disabled set has stateless pieces).
func _get_texture(look: Dictionary, piece: String) -> Texture2D:
	var sprite: SpriteData = look.get(piece)
	if sprite == null:
		var state: int = 1 if _held == piece else (2 if _hovered == piece else 0)
		sprite = look.get("%s%d" % [piece, state])
	return sprite.texture if sprite != null else null


func _get_track() -> Vector2:
	var prev: Texture2D = _get_texture(_enabled, "prev")
	var next: Texture2D = _get_texture(_enabled, "next")
	if prev == null or next == null:
		return Vector2.ZERO
	return Vector2(_along(prev), _length() - _along(next))


func _get_thumb_top(thumb: Texture2D) -> float:
	var track: Vector2 = _get_track()
	var travel: float = maxf(track.y - track.x - _along(thumb), 0.0)
	var last: int = get_last_first()
	return track.x + (floorf(travel * first / last) if last > 0 else 0.0)


func _get_piece_at(y: float) -> String:
	var track: Vector2 = _get_track()
	if y < track.x:
		return "prev"
	if y >= track.y:
		return "next"
	var thumb: Texture2D = _get_texture(_enabled, "thumb")
	if thumb != null and is_scrollable():
		var top: float = _get_thumb_top(thumb)
		if y >= top and y < top + _along(thumb):
			return "thumb"
		return "above" if y < top else "below"
	return ""


## Over a bar that can scroll the cursor shows the up / down arrows (state 7; left / right, 8, on a horizontal bar),
## over the whole control (CCtrlScrollBar, live 2026-10-25_16-36-08).
func get_cursor_state(_point: Vector2) -> int:
	if not is_scrollable():
		return GameCursor.NORMAL
	return GameCursor.SLIDER if horizontal else GameCursor.RESIZE_BAND


func _gui_input(event: InputEvent) -> void:
	if not is_scrollable():
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		var along: float = motion.position.x if horizontal else motion.position.y
		if _held == "thumb":
			_drag(along)
		else:
			_set_hovered(_get_piece_at(along))
		return
	var button := event as InputEventMouseButton
	# A wheel notch steps one line (the right stick's wheel mode sends these too).
	if button != null and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll_to(first + (1 if button.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1))
		accept_event()
		return
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if not button.pressed:
		if _held == "thumb":
			Sfx.play(self, CLICK_SOUND)
		_held = ""
		_queue_repaint()
		return
	var piece: String = _get_piece_at(button.position.x if horizontal else button.position.y)
	match piece:
		"prev":
			_scroll_to(first - 1)
		"next":
			_scroll_to(first + 1)
		"above", "below":
			_step_held(piece)
		"thumb":
			_drag_from_y = button.position.x if horizontal else button.position.y
			_drag_from_first = first
			Sfx.play(self, CLICK_SOUND)
	_held = piece
	_repeat_left_ms = repeat_ms
	set_process(repeat_ms > 0)
	_queue_repaint()
	accept_event()


## One step of held piece [param piece]: an arrow a row, the track a jump.
func _step_held(piece: String) -> void:
	var jump: int = page_step if page_step > 0 else page
	match piece:
		"prev":
			_scroll_to(first - 1)
		"next":
			_scroll_to(first + 1)
		"above":
			_scroll_to(first - jump)
		"below":
			_scroll_to(first + jump)


func _process(delta: float) -> void:
	if repeat_ms <= 0 or _held.is_empty() or _held == "thumb":
		set_process(false)
		return
	_repeat_left_ms -= delta * 1000.0
	if _repeat_left_ms <= 0.0:
		_repeat_left_ms += repeat_ms
		_step_held(_held)


func _drag(y: float) -> void:
	var thumb: Texture2D = _get_texture(_enabled, "thumb")
	var track: Vector2 = _get_track()
	var travel: float = track.y - track.x - (_along(thumb) if thumb != null else 0.0)
	if travel <= 0.0:
		return
	_scroll_to(_drag_from_first + roundi((y - _drag_from_y) / travel * get_last_first()))


func _scroll_to(row: int) -> void:
	var clamped: int = clampi(row, 0, get_last_first())
	if clamped == first:
		return
	first = clamped
	_queue_repaint()
	scrolled.emit(first)


func _set_hovered(piece: String) -> void:
	if piece != _hovered:
		# The thumb sounds like a button: over on entering it (audio.md 10; Phase 3 audit AUD-04).
		if piece == "thumb":
			Sfx.play(self, OVER_SOUND)
		_hovered = piece
		_queue_repaint()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_set_hovered("")
