## The name tags under a character or NPC (decomp/spec/ui-drawing.md "Field name tags"): one box per line, each
## W = text width + 4 by H = the font's line height + 1, filled #000000 at α 0xA0 with its 4 corner pixels left
## out, the text centered in it (x = ⌊W / 2⌋ − ⌊textW / 2⌋, 0 px on top). The first box is centered on the owner's x
## (left = −⌊W / 2⌋) with its top 2 px below the feet; each further box sits 1 px below the one above. Lines with
## empty text are skipped. A child of its owner (which flips its sprite, not itself), so it never flips; it keeps
## its alpha under Dark Sight. It draws just above its owner by child order (map-rendering.md 14: relative z 2), so
## characters in front of the owner and the owner's later children (its quest icon) draw over it.
## A worn Label Ring's [member style] (its info/nameTag) draws the name line as UI/NameTag.img/<style> instead: w,
## the c piece tiled under the text and e, each at −its origin from the text's top-left, the text in the style's
## "clr"; the whole plaque centered like the box, its top 2 px below the feet. Style 1 is the White Label (Arial
## 12 black on #FFFFFF α 0xB2); styles without art fall back to the black box. The plaque layout is M (from the
## origins); its offsets aren't pinned by a live comparison yet.
class_name NameTag
extends Node2D

## Character lines: the name (Arial 12 white), the guild (Arial 13 bold white).
const CHARACTER_NAME_STYLE: Array = [12, false, Color.WHITE]
const GUILD_STYLE: Array = [13, true, Color.WHITE]
## NPC lines: the name (Arial 12 yellow), the "func" role (Arial 13 yellow).
const NPC_NAME_STYLE: Array = [12, false, Color(1, 1, 0)]
const NPC_ROLE_STYLE: Array = [13, false, Color(1, 1, 0)]
const BOX_COLOR := Color(0, 0, 0, 0xA0 / 255.0)
const WHITE_LABEL_COLOR := Color(1, 1, 1, 0xB2 / 255.0)
const WHITE_LABEL_STYLE: int = 1
const STYLE_UI: String = "NameTag"
const TOP: int = 2
const GAP: int = 1
const PADDING: int = 4
## A Label Ring name's text cell from the plaque's text start and reference line.
const STYLED_TEXT_SHIFT := Vector2i(1, -2)

## The lines: [text, style] pairs (style: [font size, bold, color]).
var lines: Array = []:
	set(value):
		lines = value
		_queue_repaint()
## The name line's Label Ring style (0 for the plain box).
var style: int = 0:
	set(value):
		style = value
		_queue_repaint()
## The NameTag.img folder [member style] is in ("pet/" for a pet's tag).
var style_prefix: String = "":
	set(value):
		style_prefix = value
		_queue_repaint()


## A tag for a character named [param character_name] in guild [param guild] (empty for none).
## The internal holder of the look's nodes ([UiNodeCanvas]); the first look is made at the end of the frame.
var _canvas: Control = _make_canvas()
var _repaint_queued: bool = false


func _make_canvas() -> Control:
	var canvas: Control = UiNodeCanvas.make_canvas(self)
	_queue_repaint()
	return canvas


## Makes the nodes again at the end of the frame (once, however many changes).
func _queue_repaint() -> void:
	if not _repaint_queued:
		_repaint_queued = true
		_repaint.call_deferred()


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


## The look as nodes on the internal canvas (made again after a change).
func _repaint() -> void:
	_repaint_queued = false
	UiNodeCanvas.clear(_canvas)
	var top: int = TOP
	for index: int in lines.size():
		var line: Array = lines[index]
		var text: String = line[0]
		if text.is_empty():
			continue
		var line_style: Array = line[1]
		var font_size: int = line_style[0]
		var font: Font = Assets.ui_font(font_size, line_style[1])
		if font == null:
			continue
		var text_width: int = roundi(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		if index == 0 and style > 0:
			var used: int = _add_styled(font, font_size, text, text_width, top)
			if used > 0:
				top += used + GAP
				continue
		var width: int = text_width + PADDING
		var height: int = roundi(font.get_height(font_size)) + 1
		@warning_ignore("integer_division")
		var left: int = -(width / 2)
		var color: Color = line_style[2]
		if index == 0 and style == WHITE_LABEL_STYLE:
			_add_box(Rect2i(left, top, width, height), WHITE_LABEL_COLOR)
			color = Color.BLACK
		else:
			_add_box(Rect2i(left, top, width, height), BOX_COLOR)
		@warning_ignore("integer_division")
		var x: int = left + width / 2 - text_width / 2
		UiNodeCanvas.text(_canvas, font, Vector2(x, top + font.get_ascent(font_size)), text, font_size, color)
		top += height + GAP


## The name in Label Ring art from [param top] down; returns its height (0 when the style has no art).
func _add_styled(font: Font, font_size: int, text: String, text_width: int, top: int) -> int:
	var art: UiLayoutData = Assets.ui_layout(STYLE_UI)
	if art == null:
		return 0
	var left_piece: SpriteData = art.get_canvas("%s%d/w" % [style_prefix, style])
	var middle: SpriteData = art.get_canvas("%s%d/c" % [style_prefix, style])
	var right_piece: SpriteData = art.get_canvas("%s%d/e" % [style_prefix, style])
	if left_piece == null or middle == null or right_piece == null:
		return 0
	var pieces: Array[SpriteData] = [left_piece, middle, right_piece]
	# The plaque's extent around the text's top-left.
	var plaque_top: int = 0
	var plaque_bottom: int = 0
	for piece: SpriteData in pieces:
		plaque_top = mini(plaque_top, -piece.origin.y)
		plaque_bottom = maxi(plaque_bottom, -piece.origin.y + int(piece.texture.get_height()))
	var left_width: int = int(left_piece.texture.get_width())
	var total: int = left_width + text_width + int(right_piece.texture.get_width())
	@warning_ignore("integer_division")
	var text_at := Vector2i(-(total / 2) + left_width, top - plaque_top)
	UiNodeCanvas.texture(_canvas, left_piece.texture, Vector2(text_at - left_piece.origin))
	var middle_width: int = int(middle.texture.get_width())
	var x: int = 0
	while x < text_width:
		var part: int = mini(middle_width, text_width - x)
		var at := Vector2(text_at.x + x, text_at.y - middle.origin.y)
		UiNodeCanvas.region(
			_canvas,
			middle.texture,
			Rect2(at, Vector2(part, middle.texture.get_height())),
			Rect2(0, 0, part, middle.texture.get_height()),
		)
		x += part
	UiNodeCanvas.texture(_canvas, right_piece.texture, Vector2(text_at + Vector2i(text_width, 0) - right_piece.origin))
	var argb: int = int(art.values.get("%s%d/clr" % [style_prefix, style], -1)) & 0xFFFFFFFF
	var color := Color8((argb >> 16) & 0xFF, (argb >> 8) & 0xFF, argb & 0xFF, (argb >> 24) & 0xFF)
	# The text's cell sits 1 px right of the plaque's text area and 2 px above its reference line (ui-drawing.md
	# "Field name tags" → Styled tags → Layout; live 2026-10-25_17-33-38).
	var cell := Vector2(text_at + STYLED_TEXT_SHIFT)
	UiNodeCanvas.text(_canvas, font, Vector2(cell.x, cell.y + font.get_ascent(font_size)), text, font_size, color)
	return plaque_bottom - plaque_top


## [param box] without its 4 corner pixels, in [param color].
func _add_box(box: Rect2i, color: Color) -> void:
	UiNodeCanvas.rect(_canvas, Rect2(box.position.x + 1, box.position.y, box.size.x - 2, 1), color)
	UiNodeCanvas.rect(_canvas, Rect2(box.position.x, box.position.y + 1, box.size.x, box.size.y - 2), color)
	UiNodeCanvas.rect(_canvas, Rect2(box.position.x + 1, box.end.y - 1, box.size.x - 2, 1), color)
