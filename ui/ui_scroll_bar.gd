## A vertical scroll bar from a "VScr" set of UI/Basic.img (e.g. "VScr4"): the prev and next arrows at its ends, the
## base tiled between them and the thumb over it. While everything fits it shows the disabled pieces and no thumb.
## Piece states: 0 normal, 1 pressed, 2 mouse over. Arrows step one row and a click on the base jumps a page
## (assumed, as are the thumb's proportional travel and the disabled look).
class_name UiScrollBar
extends Control

signal scrolled(first: int)

## The image and set its pieces come from (e.g. "Basic", "VScr4"), used when the bar is loaded from a scene.
@export var pieces_ui: String = "Basic"
@export var pieces: String = ""

const ENABLED: String = "enabled"
const DISABLED: String = "disabled"
## The thumb's button sounds: over on hover, click on press and release (audio.md 10).
const OVER_SOUND: String = "UI/BtMouseOver"
const CLICK_SOUND: String = "UI/BtMouseClick"

## The rows there are, how many show at once and the first one shown.
var total: int = 0
var page: int = 1
var first: int = 0

var _enabled: Dictionary = {}
var _disabled: Dictionary = {}
## The piece under the mouse ("prev", "next", "thumb") and the one held down.
var _hovered: String = ""
var _held: String = ""
var _drag_from_y: float = 0.0
var _drag_from_first: int = 0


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
		size.x = base.texture.get_width()
	queue_redraw()


## Shows [param new_total] rows, [param new_page] at a time, from [param new_first].
func set_range(new_total: int, new_page: int, new_first: int) -> void:
	total = new_total
	page = maxi(new_page, 1)
	first = clampi(new_first, 0, get_last_first())
	queue_redraw()


## The first row shown when scrolled to the end.
func get_last_first() -> int:
	return maxi(total - page, 0)


func is_scrollable() -> bool:
	return total > page


func _draw() -> void:
	var look: Dictionary = _enabled if is_scrollable() else _disabled
	var prev: Texture2D = _get_texture(look, "prev")
	var next: Texture2D = _get_texture(look, "next")
	var base: Texture2D = _get_texture(look, "base")
	if prev == null or next == null or base == null:
		return
	var y: float = prev.get_height()
	var bottom: float = size.y - next.get_height()
	while y < bottom:
		var height: float = minf(base.get_height(), bottom - y)
		draw_texture_rect_region(base, Rect2(0.0, y, base.get_width(), height),
				Rect2(0.0, 0.0, base.get_width(), height))
		y += height
	draw_texture(prev, Vector2.ZERO)
	draw_texture(next, Vector2(0.0, bottom))
	if is_scrollable():
		var thumb: Texture2D = _get_texture(look, "thumb")
		if thumb != null:
			draw_texture(thumb, Vector2(0.0, _get_thumb_top(thumb)))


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
	return Vector2(prev.get_height(), size.y - next.get_height())


func _get_thumb_top(thumb: Texture2D) -> float:
	var track: Vector2 = _get_track()
	var travel: float = maxf(track.y - track.x - thumb.get_height(), 0.0)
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
		if y >= top and y < top + thumb.get_height():
			return "thumb"
		return "above" if y < top else "below"
	return ""


func _gui_input(event: InputEvent) -> void:
	if not is_scrollable():
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _held == "thumb":
			_drag(motion.position.y)
		else:
			_set_hovered(_get_piece_at(motion.position.y))
		return
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if not button.pressed:
		if _held == "thumb":
			Sfx.play(self, CLICK_SOUND)
		_held = ""
		queue_redraw()
		return
	var piece: String = _get_piece_at(button.position.y)
	match piece:
		"prev":
			_scroll_to(first - 1)
		"next":
			_scroll_to(first + 1)
		"above":
			_scroll_to(first - page)
		"below":
			_scroll_to(first + page)
		"thumb":
			_drag_from_y = button.position.y
			_drag_from_first = first
			Sfx.play(self, CLICK_SOUND)
	_held = piece
	queue_redraw()
	accept_event()


func _drag(y: float) -> void:
	var thumb: Texture2D = _get_texture(_enabled, "thumb")
	var track: Vector2 = _get_track()
	var travel: float = track.y - track.x - (thumb.get_height() if thumb != null else 0)
	if travel <= 0.0:
		return
	_scroll_to(_drag_from_first + roundi((y - _drag_from_y) / travel * get_last_first()))


func _scroll_to(row: int) -> void:
	var clamped: int = clampi(row, 0, get_last_first())
	if clamped == first:
		return
	first = clamped
	queue_redraw()
	scrolled.emit(first)


func _set_hovered(piece: String) -> void:
	if piece != _hovered:
		# The thumb sounds like a button: over on entering it (audio.md 10; Phase 3 audit AUD-04).
		if piece == "thumb":
			Sfx.play(self, OVER_SOUND)
		_hovered = piece
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_set_hovered("")
