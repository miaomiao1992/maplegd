## The world map's spot tooltip (decomp/spec/ui-drawing.md "World map" Tooltip, re-traced 2026-10-23 and matched to
## live screenshots): UIToolTip.img Item/Frame2 9-slice over the W × H layer at the cursor + (20, 20), kept on the
## screen. The title is centered at y 10: Arial 14 bold with a description, Arial 12 regular without. W = max(250 with
## a description / 180 without, title width + 20); the description (Arial 12 white rich text, 16-px lines) is at x 9
## from y 10 + the title's font height + 8, wrapping at W − 30. H = the title's font height + 20, plus the
## description's height + 8. Not drawn yet: party member rows.
class_name WorldMapToolTip
extends Control

const FRAME_UI: String = "UIToolTip"
const TITLE_SIZE: int = 14
const PLAIN_TITLE_SIZE: int = 12
const FONT_SIZE: int = 12
## The fonts' cell heights (the client's layout heights).
const TITLE_HEIGHT: int = 14
const PLAIN_TITLE_HEIGHT: int = 12
const DESC_LINE_HEIGHT: int = 14
const TEXT_X: int = 9
const TOP: int = 10
const DESC_GAP: int = 8
const TITLE_ROOM: int = 20
const WRAP_ROOM: int = 30
const NARROW: int = 180
const WIDE: int = 250
const CURSOR_OFFSET := Vector2(20, 20)

var title: String = ""
var _desc_pieces: Array = []
var _bold_title: bool = false
var _title_width: int = 0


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


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	z_index = 100


## Shows [param shown_title] and [param description] next to the cursor at [param cursor] (canvas).
func show_text(shown_title: String, description: String, cursor: Vector2) -> void:
	title = shown_title
	_bold_title = not description.is_empty()
	var title_size: int = TITLE_SIZE if _bold_title else PLAIN_TITLE_SIZE
	var title_font: Font = Assets.ui_font(title_size, _bold_title)
	_title_width = (
		roundi(title_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x) if title_font != null else 0
	)
	var width: int = maxi(WIDE if _bold_title else NARROW, _title_width + TITLE_ROOM)
	var title_height: int = TITLE_HEIGHT if _bold_title else PLAIN_TITLE_HEIGHT
	var height: int = title_height + 2 * TOP
	_desc_pieces = []
	if _bold_title:
		var colors: Array = DialogText.COLORS.duplicate()
		colors[0] = Color.WHITE
		var laid: Dictionary = DialogText.layout(
			description,
			width - WRAP_ROOM + DialogText.SPLIT_SLACK,
			0,
			DialogText.DEFAULT_COLOR,
			{ "colors": colors, "line_height": DESC_LINE_HEIGHT },
		)
		_desc_pieces = laid["pieces"]
		height += int(laid["height"]) + DESC_GAP
	size = Vector2(width, height)
	# Kept on the screen: x in [0, screen − W − 1], the same for y.
	var screen: Vector2 = get_viewport_rect().size / get_canvas_transform().get_scale()
	var at: Vector2 = (cursor + CURSOR_OFFSET).floor()
	at.x = clampf(at.x, 0.0, maxf(screen.x - width - 1, 0.0))
	at.y = clampf(at.y, 0.0, maxf(screen.y - height - 1, 0.0))
	global_position = at
	visible = true
	_queue_repaint()


## The look as nodes on the internal canvas (made again after a change).
func _repaint() -> void:
	_repaint_queued = false
	UiNodeCanvas.clear(_canvas)
	var frame: UiLayoutData = Assets.ui_layout(FRAME_UI)
	if frame != null:
		ItemToolTip.add_frame2(_canvas, frame, Rect2(Vector2.ZERO, size))
	var title_size: int = TITLE_SIZE if _bold_title else PLAIN_TITLE_SIZE
	var title_font: Font = Assets.ui_font(title_size, _bold_title)
	var font: Font = Assets.ui_font(FONT_SIZE)
	var bold: Font = Assets.ui_font(FONT_SIZE, true)
	if title_font == null or font == null:
		return
	@warning_ignore("integer_division")
	UiNodeCanvas.text(
		_canvas,
		title_font,
		Vector2((int(size.x) - _title_width) / 2, TOP + title_font.get_ascent(title_size)),
		title,
		title_size,
		Color.WHITE,
	)
	var desc_top: float = TOP + TITLE_HEIGHT + DESC_GAP
	for piece: DialogText.Piece in _desc_pieces:
		var at := Vector2(piece.rect.position) + Vector2(TEXT_X, desc_top)
		if piece.kind == DialogText.Kind.TEXT:
			var piece_font: Font = bold if piece.bold else font
			UiNodeCanvas.text(
				_canvas,
				piece_font,
				at + Vector2(0, piece_font.get_ascent(FONT_SIZE)),
				piece.text,
				FONT_SIZE,
				piece.color,
			)
		elif piece.kind == DialogText.Kind.IMAGE:
			UiNodeCanvas.texture(_canvas, piece.texture, at)
