## The world map's spot tooltip (decomp/spec/ui-drawing.md "World map"): a #0E395A α 0xCC box at the cursor +
## (20, 20), 180 wide without a description, 250 with one (or the title + 20 when wider); the title at y 10, the
## description (rich text) from y 10 + title height + 8, x 9, wrapped W − 21. Assumed: the title in Arial 12 bold
## white at x 9, the description in Arial 12 white, the box as tall as the text + 8.
class_name WorldMapToolTip
extends Control

const BOX_COLOR := Color(0x0E / 255.0, 0x39 / 255.0, 0x5A / 255.0, 0xCC / 255.0)
const FONT_SIZE: int = 12
const TEXT_X: int = 9
const TOP: int = 10
const DESC_GAP: int = 8
const NARROW: int = 180
const WIDE: int = 250
const CURSOR_OFFSET := Vector2(20, 20)

var title: String = ""
var _desc_pieces: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	z_index = 100


## Shows [param shown_title] and [param description] next to the cursor at [param cursor] (canvas).
func show_text(shown_title: String, description: String, cursor: Vector2) -> void:
	title = shown_title
	var bold: Font = Assets.ui_font(FONT_SIZE, true)
	var title_width: int = roundi(bold.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x) \
			if bold != null else 0
	var width: int = maxi(WIDE if not description.is_empty() else NARROW, title_width + 20)
	var title_height: int = roundi(bold.get_height(FONT_SIZE)) if bold != null else 15
	var height: int = TOP + title_height + DESC_GAP
	_desc_pieces = []
	if not description.is_empty():
		var colors: Array = DialogText.COLORS.duplicate()
		colors[0] = Color.WHITE
		var laid: Dictionary = DialogText.layout(description, width - 21, 0, DialogText.DEFAULT_COLOR,
				{"colors": colors, "line_height": title_height})
		_desc_pieces = laid["pieces"]
		height += int(laid["height"]) + DESC_GAP
	size = Vector2(width, height)
	global_position = (cursor + CURSOR_OFFSET).floor()
	visible = true
	queue_redraw()


func _draw() -> void:
	var bold: Font = Assets.ui_font(FONT_SIZE, true)
	var font: Font = Assets.ui_font(FONT_SIZE)
	if bold == null or font == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), BOX_COLOR)
	draw_string(bold, Vector2(TEXT_X, TOP + bold.get_ascent(FONT_SIZE)), title, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
			Color.WHITE)
	var desc_top: float = TOP + bold.get_height(FONT_SIZE) + DESC_GAP
	for piece: DialogText.Piece in _desc_pieces:
		var at := Vector2(piece.rect.position) + Vector2(TEXT_X, desc_top)
		if piece.kind == DialogText.Kind.TEXT:
			var piece_font: Font = bold if piece.bold else font
			draw_string(piece_font, at + Vector2(0, piece_font.get_ascent(FONT_SIZE)), piece.text,
					HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, piece.color)
		elif piece.kind == DialogText.Kind.IMAGE:
			draw_texture(piece.texture, at)
