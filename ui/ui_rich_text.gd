## One line of UI text in several colors: [member runs] of [text, color] drawn one after another from the node's
## top-left. The static helpers read Classic World's tooltip strings (decomp/spec/ui-drawing.md "Skill tooltip"): a
## literal backslash-n breaks the line and "#c…#" marks a highlight; [method wrap] breaks lines when the pen
## passes the limit (tested before each character, so the last one may reach past it), back at the last space
## (dropped) or after the last ", . : ;" (kept; not one between digits), mid-word when there is none.
class_name UiRichText
extends Control

## The highlight "#c…#" gives.
const HIGHLIGHT := Color8(0xFF, 0xCC, 0x00)
const BREAK_AFTER: String = ",.:;"
## "#xx" escapes for characters the codes use.
const HEX_ESCAPES: Dictionary[String, String] = { "23": "#", "5C": "\\", "3C": "<", "3E": ">", "26": "&" }

## [text, color] runs, left to right (exported, so a scene keeps lines built ahead).
@export var runs: Array[Array] = []:
	set(value):
		runs = value
		queue_redraw()
@export var font: Font
@export var font_size: int = 12


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if font == null:
		return
	var pen := Vector2(0.0, font.get_ascent(font_size))
	for run: Array in runs:
		draw_string(font, pen, run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, run[1])
		pen.x += font.get_string_size(run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## [param text]'s paragraphs (split at its literal "\n"), each a list of [character, color] in [param color] with
## the highlights in [param highlight] (ui-drawing.md "Tooltip rich-text # rules"): "#c" starts one (the c
## consumed), "#" + any other letter starts one keeping that letter as its first glyph, the next "#" ends it (on a
## later line too: "#cAttack Power +50\nMagic Attack +50#" highlights both; the user, live 2026-10-29); "#l"
## (consumed) changes no color; "#23" / "#5C" / "#3C" / "#3E" / "#26" draw # \ < > &. A "#" is never drawn.
static func parse(text: String, color: Color, highlight: Color = HIGHLIGHT) -> Array[Array]:
	var paragraphs: Array[Array] = []
	var highlighted: bool = false
	# WZ strings break lines with a literal "\r\n" or "\n"; the "\r" draws nothing.
	for paragraph: String in text.replace("\\r", "").split("\\n"):
		var characters: Array = []
		var index: int = 0
		while index < paragraph.length():
			if paragraph[index] != "#":
				characters.append([paragraph[index], highlight if highlighted else color])
				index += 1
				continue
			var code: String = paragraph.substr(index + 1, 2).to_upper()
			if HEX_ESCAPES.has(code):
				characters.append([HEX_ESCAPES[code], highlight if highlighted else color])
				index += 3
				continue
			index += 1
			if highlighted:
				highlighted = false
				continue
			var letter: String = paragraph[index] if index < paragraph.length() else ""
			if letter == "c" or letter == "l":
				highlighted = letter == "c"
				index += 1
			elif not letter.is_empty() and letter != "#":
				highlighted = true
		paragraphs.append(characters)
	return paragraphs


## [param text] in [param text_font] laid out in lines at most [param width] px wide: each line its runs
## ([text, color]).
## [param reach]: break before the character that would reach past [param width] (dialog texts), instead of once
## the pen has passed it (tooltips). [param keep_space]: a break at a space keeps it at the next line's start (the
## tooltip's dye line, live).
static func wrap(
	text: String,
	color: Color,
	text_font: Font,
	text_size: int,
	width: float,
	reach: bool = false,
	keep_space: bool = false,
	highlight: Color = HIGHLIGHT,
) -> Array[Array]:
	var lines: Array[Array] = []
	for characters: Array in parse(text, color, highlight):
		var start: int = 0
		while true:
			var end: int = _fit(characters, start, text_font, text_size, width, reach)
			lines.append(_runs(characters.slice(start, end)))
			if end >= characters.size():
				break
			start = end
			# A break at a space drops it.
			if characters[start][0] == " " and not keep_space:
				start += 1
	return lines


## Where the line starting at [param start] ends: all of it when it fits, else back at the last break.
static func _fit(characters: Array, start: int, text_font: Font, text_size: int, width: float, reach: bool) -> int:
	var pen: float = 0.0
	var last_break: int = -1
	for index: int in range(start, characters.size()):
		var character: String = characters[index][0]
		var advance: float = 0.0
		if text_font != null:
			advance = text_font.get_string_size(character, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
		if (pen + advance > width if reach else pen > width) and index > start:
			# A space right at the limit is the break itself.
			if character == " ":
				return index
			return last_break if last_break > start else index
		pen += advance
		if character == " ":
			last_break = index
		elif character in BREAK_AFTER and not _is_in_number(characters, index):
			last_break = index + 1
	return characters.size()


## Whether the mark at [param index] sits between digits ("1.5x", "1,000"): no break there (the user, 2026-10-29: live
## keeps "1.5x" whole).
static func _is_in_number(characters: Array, index: int) -> bool:
	return (
		index > 0 and index + 1 < characters.size() and (characters[index - 1][0] as String).is_valid_int()
		and (characters[index + 1][0] as String).is_valid_int()
	)


## [param characters] ([character, color]) joined into [text, color] runs.
static func _runs(characters: Array) -> Array[Array]:
	var joined: Array[Array] = []
	for entry: Array in characters:
		if not joined.is_empty() and joined[-1][1] == entry[1]:
			joined[-1][0] += entry[0]
		else:
			joined.append([entry[0], entry[1]])
	return joined
