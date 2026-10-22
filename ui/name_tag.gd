## The name tags under a character or NPC (decomp/spec/ui-drawing.md "Field name tags"): one box per line, each
## W = text width + 4 by H = the font's line height + 1, filled #000000 at α 0xA0 with its 4 corner pixels left
## out, the text centered in it (x = ⌊W / 2⌋ − ⌊textW / 2⌋, 0 px on top). The first box is centered on the owner's x
## (left = −⌊W / 2⌋) with its top 2 px below the feet; each further box sits 1 px below the one above. Lines with
## empty text are skipped. A child of its owner (which flips its sprite, not itself), so it never flips; it keeps
## its alpha under Dark Sight.
class_name NameTag
extends Node2D

## Character lines: the name (Arial 12 white), the guild (Arial 13 bold white).
const CHARACTER_NAME_STYLE: Array = [12, false, Color.WHITE]
const GUILD_STYLE: Array = [13, true, Color.WHITE]
## NPC lines: the name (Arial 12 yellow), the "func" role (Arial 13 yellow).
const NPC_NAME_STYLE: Array = [12, false, Color(1, 1, 0)]
const NPC_ROLE_STYLE: Array = [13, false, Color(1, 1, 0)]
const BOX_COLOR := Color(0, 0, 0, 0xA0 / 255.0)
const TOP: int = 2
const GAP: int = 1
const PADDING: int = 4

## The lines: [text, style] pairs (style: [font size, bold, color]).
var lines: Array = []:
	set(value):
		lines = value
		queue_redraw()


## A tag for a character named [param character_name] in guild [param guild] (empty for none).
static func for_character(character_name: String, guild: String = "") -> NameTag:
	var tag := NameTag.new()
	tag.lines = character_lines(character_name, guild)
	return tag


## A character tag's [member lines].
static func character_lines(character_name: String, guild: String = "") -> Array:
	return [[character_name, CHARACTER_NAME_STYLE], [guild, GUILD_STYLE]]


## A tag for NPC [param data]: its name and its role line.
static func for_npc(data: NpcData) -> NameTag:
	var tag := NameTag.new()
	tag.lines = [[data.npc_name, NPC_NAME_STYLE], [data.role, NPC_ROLE_STYLE]]
	return tag


func _ready() -> void:
	z_index = 2


func _draw() -> void:
	var top: int = TOP
	for line: Array in lines:
		var text: String = line[0]
		if text.is_empty():
			continue
		var style: Array = line[1]
		var font_size: int = style[0]
		var font: Font = Assets.ui_font(font_size, style[1])
		if font == null:
			continue
		var text_width: int = roundi(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		var width: int = text_width + PADDING
		var height: int = roundi(font.get_height(font_size)) + 1
		@warning_ignore("integer_division")
		var left: int = -(width / 2)
		_draw_box(Rect2i(left, top, width, height))
		@warning_ignore("integer_division")
		var x: int = left + width / 2 - text_width / 2
		draw_string(font, Vector2(x, top + font.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
				style[2])
		top += height + GAP


## The box without its 4 corner pixels.
func _draw_box(box: Rect2i) -> void:
	draw_rect(Rect2(box.position.x + 1, box.position.y, box.size.x - 2, 1), BOX_COLOR)
	draw_rect(Rect2(box.position.x, box.position.y + 1, box.size.x, box.size.y - 2), BOX_COLOR)
	draw_rect(Rect2(box.position.x + 1, box.end.y - 1, box.size.x - 2, 1), BOX_COLOR)
