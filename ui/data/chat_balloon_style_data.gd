## A chat balloon style converted from "UI/ChatBalloon.img/<style>": its pieces, the text colour and the glyphs
## of its text, drawn by the converter with Windows GDI like the client's Canvas.dll fonts (Arial, the "w"
## piece's height minus 2), in the text colour on the balloon's fill.
class_name ChatBalloonStyleData
extends Resource

## Balloon pieces by name: "nw", "n", "ne", "w", "c", "e", "sw", "s", "se", "arrow" and "head".
@export var parts: Dictionary = {}
@export var text_color: Color = Color.BLACK
## Frame time of animated styles.
@export var frame_delay: int = 120
@export var font_height: int = 12
## The glyphs: pixels GDI drew for each character (opaque) in an atlas, by character code, with each one's x
## offset from the pen position and the pen's advance.
@export var glyph_atlas: Texture2D
@export var glyph_rects: Dictionary = {}
@export var glyph_offsets: Dictionary = {}
@export var glyph_advances: Dictionary = {}


## Returns piece [param part_name], or null.
func get_part(part_name: String) -> SpriteData:
	return parts.get(part_name) as SpriteData


## How far the pen moves over [param text] (GDI adds the characters' advances, without kerning).
func get_text_width(text: String) -> int:
	var width: int = 0
	for index: int in text.length():
		width += int(glyph_advances.get(text.unicode_at(index), glyph_advances.get(0x3F, 0)))
	return width


## How many leading characters of [param text] fit in [param width] pixels.
func get_fitting_count(text: String, width: int) -> int:
	var used: int = 0
	for index: int in text.length():
		used += int(glyph_advances.get(text.unicode_at(index), glyph_advances.get(0x3F, 0)))
		if used > width:
			return index
	return text.length()
