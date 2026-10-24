@tool
## One line of UI text from its top-left (or ending at its right edge with [member align_right]), cut at
## [member max_width], optionally outlined: the outline color is
## drawn one pixel left, right, above and below each glyph pixel (no diagonals), as Classic World outlines the
## status bar's name and job (live screenshots show solid #383E45 there).
## With [member pen_overhang] a glyph reaching left of its pen (a negative A width: Arial 11's "t", Arial 12 bold's
## "t" / "y") is drawn from the pen and advances that much further, as the chat input, the Cash Shop's bold sub-tab
## names and the crate dialog draw (live); the chat log and balloons let it overlap instead.
class_name UiText
extends Control

@export var text: String = "":
	set(value):
		text = value
		queue_redraw()
@export var font: Font:
	set(value):
		font = value
		queue_redraw()
@export var font_size: int = 12:
	set(value):
		font_size = value
		queue_redraw()
@export var color := Color.WHITE:
	set(value):
		color = value
		queue_redraw()
## Transparent for no outline.
@export var outline_color := Color.TRANSPARENT:
	set(value):
		outline_color = value
		queue_redraw()
## 0 draws the whole text.
@export var max_width: int = 0:
	set(value):
		max_width = value
		queue_redraw()
## The text ends at the node's right edge instead of starting at its left.
@export var align_right: bool = false:
	set(value):
		align_right = value
		queue_redraw()
@export var pen_overhang: bool = false:
	set(value):
		pen_overhang = value
		queue_redraw()

const OUTLINE_OFFSETS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if font == null or text.is_empty():
		return
	var shown: String = text
	if max_width > 0:
		while shown.length() > 1 and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
			shown = shown.left(-1)
	var baseline := Vector2(0.0, font.get_ascent(font_size))
	if pen_overhang:
		if align_right:
			baseline.x = size.x - get_pen_width(font, shown, font_size)
		draw_pen_string(self, font, baseline, shown, font_size, color)
		return
	if align_right:
		baseline.x = size.x - font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if outline_color.a > 0.0:
		for offset: Vector2 in OUTLINE_OFFSETS:
			draw_string(font, baseline + offset, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_color)
	draw_string(font, baseline, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## How far glyph [param code] reaches left of its pen (its negative left bearing), 0 for most.
static func get_overhang(text_font: Font, code: int, text_size: int) -> float:
	var file := text_font as FontFile
	if file == null:
		return 0.0
	return maxf(-file.get_glyph_offset(0, Vector2i(text_size, 0), code).x, 0.0)


## [param line]'s width when each overhanging glyph starts at its pen ([member pen_overhang]).
static func get_pen_width(text_font: Font, line: String, text_size: int) -> float:
	var width: float = 0.0
	for index: int in line.length():
		var code: int = line.unicode_at(index)
		width += text_font.get_char_size(code, text_size).x + get_overhang(text_font, code, text_size)
	return width


## Draws [param line] on [param canvas] from [param baseline], each overhanging glyph from its pen; returns the
## pen's end.
static func draw_pen_string(canvas: CanvasItem, text_font: Font, baseline: Vector2, line: String, text_size: int,
		text_color: Color) -> float:
	var pen: float = baseline.x
	for index: int in line.length():
		var code: int = line.unicode_at(index)
		var overhang: float = get_overhang(text_font, code, text_size)
		canvas.draw_char(text_font, Vector2(pen + overhang, baseline.y), char(code), text_size, text_color)
		pen += text_font.get_char_size(code, text_size).x + overhang
	return pen


## Where a row of [param line] that fits [param fitting] characters should break so words stay whole: just after the
## last space before the cut (a space right at the cut keeps the word before it); [param fitting] itself when no
## space past [param keep] (a continuation indent) is found, so a word longer than the row still breaks.
static func back_to_word(line: String, fitting: int, keep: int = 0) -> int:
	if fitting >= line.length() or line[fitting] == " ":
		return fitting
	var space: int = line.left(fitting).rfind(" ")
	return space + 1 if space >= keep else fitting
