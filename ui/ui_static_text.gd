@tool
## A layout "staticText:" box (decomp/spec/ui-drawing.md "Options"): the text wrapped at whole words to the box's
## width, each line placed by [member align_horizontal] (0 left, 1 right, 2 centered) and the block by
## [member align_vertical] (0 top, 1 centered), lines [member line_margin] px closer than the font's height. With a
## glow the text is first stamped 9 times at dx, dy ∈ {−1, 0, 1} in [member glow_color] (its alpha per stamp: the
## client's shadowOpacity 10 / 255), then drawn on top. [member wrap_margin] narrows the wrap width (the Item
## Megaphone guide wraps 8 px short of its box, live); with [member ellipsis] only the lines that fit the box's
## height are kept, the last one cut with "..." when more text follows (live: the Double Item Megaphone's guide).
class_name UiStaticText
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
@export_range(0, 2) var align_horizontal: int = 0:
	set(value):
		align_horizontal = value
		queue_redraw()
@export_range(0, 1) var align_vertical: int = 0:
	set(value):
		align_vertical = value
		queue_redraw()
@export var line_margin: int = 0:
	set(value):
		line_margin = value
		queue_redraw()
## Moves vertically centered text down (live: the Options window's Arial 12 labels sit 1 px below a plain floor
## centering in 22 and 29 px boxes, one and two lines; its Arial 11 texts don't).
@export var center_offset: int = 0:
	set(value):
		center_offset = value
		queue_redraw()
## How much narrower than the box the text wraps.
@export var wrap_margin: int = 0:
	set(value):
		wrap_margin = value
		queue_redraw()
## Keep only the lines that fit the height, the last one ending in "..." when text is cut.
@export var ellipsis: bool = false:
	set(value):
		ellipsis = value
		queue_redraw()
## Transparent for no glow.
@export var glow_color := Color.TRANSPARENT:
	set(value):
		glow_color = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The wrapped lines.
func get_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	if font == null:
		return lines
	var wrap_width: float = size.x - wrap_margin
	for paragraph: String in text.replace("\\n", "\n").split("\n"):
		var line: String = ""
		for word: String in paragraph.split(" "):
			var candidate: String = word if line.is_empty() else line + " " + word
			if not line.is_empty() and _width(candidate) > wrap_width:
				# A broken line keeps its space (live: "Damage Skin " centers 2 px left).
				lines.append(line + " ")
				line = word
			else:
				line = candidate
		lines.append(line)
	if not ellipsis:
		return lines
	var fitting: int = maxi(int((size.y + line_margin) / (font.get_height(font_size) + line_margin)), 1)
	if lines.size() <= fitting:
		return lines
	var last: String = lines[fitting - 1] + lines[fitting]
	while last.length() > 0 and _width(last + "...") > wrap_width:
		last = last.left(-1)
	lines.resize(fitting)
	lines[fitting - 1] = last + "..."
	return lines


func _width(line: String) -> float:
	return font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _draw() -> void:
	if font == null or text.is_empty():
		return
	var lines: PackedStringArray = get_lines()
	var pitch: float = font.get_height(font_size) + line_margin
	var block: float = pitch * (lines.size() - 1) + font.get_height(font_size)
	var top: float = floorf((size.y - block) / 2.0) + center_offset if align_vertical == 1 else 0.0
	for index: int in lines.size():
		var width: float = _width(lines[index])
		var x: float = 0.0
		if align_horizontal == 1:
			x = size.x - width
		elif align_horizontal == 2:
			x = floorf((size.x - width) / 2.0)
		var at := Vector2(x, top + pitch * index + font.get_ascent(font_size))
		if glow_color.a > 0.0:
			for dy: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					draw_string(font, at + Vector2(dx, dy), lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
							glow_color)
		draw_string(font, at, lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
