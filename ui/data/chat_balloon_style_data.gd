## A chat balloon style converted from "UI/ChatBalloon.img/<style>": its pieces, the text color and its font's
## glyphs, which the converter takes from Windows GDI the way the client's Canvas.dll does (Arial at the "w"
## piece's height minus 2, each character drawn alone, 4-bit coverage).
class_name ChatBalloonStyleData
extends Resource

## Line breaks may follow these characters (Canvas.dll 0x50005347).
const BREAK_CHARACTERS: String = " .,!?"
const SPACE: int = 0x20
const TAB: int = 0x09
const QUESTION_MARK: int = 0x3F
## A tab moves the pen to the next multiple of this many spaces.
const TAB_SPACES: int = 4

## Balloon pieces by name: "nw", "n", "ne", "w", "c", "e", "sw", "s", "se", "arrow" and "head".
@export var parts: Dictionary = { }
@export var text_color: Color = Color.BLACK
## Frame time of animated styles.
@export var frame_delay: int = 120
@export var font_height: int = 12
## The glyphs: each character's coverage (0-15, stored as alpha x 17) in an atlas, by character code, with
## its x offset from the pen position and the pen's advance.
@export var glyph_atlas: Texture2D
@export var glyph_rects: Dictionary = { }
@export var glyph_offsets: Dictionary = { }
@export var glyph_advances: Dictionary = { }


## Returns piece [param part_name], or null.
func get_part(part_name: String) -> SpriteData:
	return parts.get(part_name) as SpriteData


## How far the pen moves over [param text] (GDI adds the characters' advances, without kerning).
func get_text_width(text: String) -> int:
	var width: int = 0
	for index: int in text.length():
		width += get_advance(text.unicode_at(index))
	return width


## How many leading characters of [param text] go on a line [param width] pixels wide (Canvas.dll IWzFont
## 0x50005347): characters are added until the pen passes the width; the line then breaks before that
## character if no space came yet or it is a space, keeps it if it is a break character or the text ends
## after it, and otherwise backs up to just after the last space or ". , ! ?" before it.
func get_fitting_count(text: String, width: int) -> int:
	var pen: int = 0
	var seen_space: bool = false
	for index: int in text.length():
		var code: int = text.unicode_at(index)
		if code == TAB:
			var tab_width: int = maxi(get_advance(SPACE) * TAB_SPACES, 1)
			@warning_ignore("integer_division")
			pen = tab_width * (pen / tab_width + 1)
		elif code >= SPACE:
			pen += get_advance(code)
		seen_space = seen_space or code == SPACE
		if pen <= width:
			continue
		if not seen_space or code == SPACE:
			return index
		var next: int = text.unicode_at(index + 1) if index + 1 < text.length() else 0
		if next < SPACE or char(code) in BREAK_CHARACTERS:
			return index + 1
		# Back from the overflowing character itself: a space after it doesn't keep it on the line (live CW wraps
		# "Do you have / any questions / about pets? / Ask me / anything!" in Cloy's balloon; the user, 2026-11-02).
		for back: int in range(index, -1, -1):
			if text[back] in BREAK_CHARACTERS:
				return back + 1
		return index
	return text.length()


## How far the pen moves for character [param code] (unknown characters move like "?").
func get_advance(code: int) -> int:
	return int(glyph_advances.get(code, glyph_advances.get(QUESTION_MARK, 0)))
