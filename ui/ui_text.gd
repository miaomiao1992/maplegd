@tool
## One line of UI text from its top-left, cut at [member max_width], optionally outlined: the outline color is
## drawn one pixel left, right, above and below each glyph pixel (no diagonals), as Classic World outlines the
## status bar's name and job (live screenshots show solid #383E45 there).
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
@export var font_size: int = 12
@export var color := Color.WHITE
## Transparent for no outline.
@export var outline_color := Color.TRANSPARENT
## 0 draws the whole text.
@export var max_width: int = 0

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
	if outline_color.a > 0.0:
		for offset: Vector2 in OUTLINE_OFFSETS:
			draw_string(font, baseline + offset, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_color)
	draw_string(font, baseline, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
