## A chat balloon over a speaker, composed like the v83 client's (0x48A935 / 0x4890C4): the text is wrapped
## into lines, the balloon is tiled around them from its style's pieces with the arrow under the middle, and
## the lines are drawn centered in the style's font. It follows its speaker for a while, then disappears.
class_name ChatBalloon
extends Node2D

## Balloons show this long (NPCs, 0x6D271F).
const DEFAULT_DURATION_MS: float = 5000.0
## Lines are at most this many fill tiles wide (0x4890C4).
const MAX_COLUMNS: int = 7
## The text starts this far above the bottom of the top edge.
const TEXT_RAISE: int = 1
## The balloon is placed this far right of centering its middle on the anchor.
const ANCHOR_SHIFT: int = 3
const WHITESPACE: String = " \t\r\n"
## Glyph coverage and the canvas channels have 4 bits (0-15).
const COVERAGE_LEVELS: float = 15.0

## The node the balloon follows, and where the balloon's anchor is relative to it.
var speaker: Node2D
var anchor_offset := Vector2i.ZERO
## A speaker's avatar, when it has one: the balloon rides on its head rather than at a fixed height, so it
## follows the character down as it lies down and up again as it stands.
var speaker_avatar: Avatar

var _duration_ms: float = DEFAULT_DURATION_MS
var _elapsed_ms: float = 0.0
var _sprite: Sprite2D


## Shows [param text] in [param style] over [param follow] at [param offset] from it (the balloon's anchor: the
## middle of its bottom edge, where the arrow points), on [param parent]. With [param avatar] the balloon keeps
## to the top of that avatar instead, whatever height its action has it at. Returns the balloon, or null when the
## style can't draw it.
static func show_over(
	parent: Node,
	style: ChatBalloonStyleData,
	text: String,
	follow: Node2D,
	offset: Vector2i,
	duration_ms: float = DEFAULT_DURATION_MS,
	avatar: Avatar = null,
) -> ChatBalloon:
	if style == null or text.is_empty():
		return null
	var composed: Dictionary = compose(style, text)
	if composed.is_empty():
		return null
	var balloon := ChatBalloon.new()
	balloon.speaker = follow
	balloon.anchor_offset = offset
	balloon.speaker_avatar = avatar
	balloon.open_on(parent, composed, duration_ms)
	return balloon


## Shows the drawn balloon [param composed] (from [method compose]) on [param parent] for
## [param duration_ms], at its speaker.
func open_on(parent: Node, composed: Dictionary, duration_ms: float) -> void:
	_duration_ms = duration_ms
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture = ImageTexture.create_from_image(composed["image"])
	_sprite.position = Vector2(composed["top_left"])
	add_child(_sprite)
	parent.add_child(self)
	_follow()


## Wraps [param text] into lines of at most [param width] pixels, breaking between words where it can
## ([method ChatBalloonStyleData.get_fitting_count]), without the white space around each break (0x4890C4). A word
## wider than a line stays whole on a line of its own (by choice; CW breaks it mid-word), so a
## line can be wider than [param width].
static func wrap_lines(style: ChatBalloonStyleData, text: String, width: int) -> PackedStringArray:
	var lines: PackedStringArray = []
	var rest: String = text
	while true:
		var count: int = style.get_fitting_count(rest, width)
		if count > 0 and count < rest.length() and not _has_whitespace(rest.left(count)):
			while count < rest.length() and not WHITESPACE.contains(rest[count]):
				count += 1
		if count >= rest.length():
			break
		var end: int = count
		while end > 0 and WHITESPACE.contains(rest[end - 1]):
			end -= 1
		lines.append(rest.left(end))
		var start: int = count
		while start < rest.length() and WHITESPACE.contains(rest[start]):
			start += 1
		rest = rest.substr(start)
	lines.append(rest)
	return lines


static func _has_whitespace(text: String) -> bool:
	for character: String in text:
		if WHITESPACE.contains(character):
			return true
	return false


## Builds the balloon for [param text]: returns "image" and "top_left" (from the anchor), or an empty
## dictionary when the style lacks pieces.
static func compose(style: ChatBalloonStyleData, text: String) -> Dictionary:
	var nw: SpriteData = style.get_part("nw")
	var n: SpriteData = style.get_part("n")
	var ne: SpriteData = style.get_part("ne")
	var w: SpriteData = style.get_part("w")
	var c: SpriteData = style.get_part("c")
	var e: SpriteData = style.get_part("e")
	var sw: SpriteData = style.get_part("sw")
	var s: SpriteData = style.get_part("s")
	var se: SpriteData = style.get_part("se")
	var arrow: SpriteData = style.get_part("arrow")
	var head: SpriteData = style.get_part("head")
	for part: SpriteData in [nw, n, ne, w, c, e, sw, s, se]:
		if part == null or part.texture == null:
			return { }
	var left: int = maxi(maxi(nw.origin.x, sw.origin.x), w.origin.x)
	var right: int = maxi(maxi(_right_of(se), _right_of(ne)), _right_of(e))
	var top: int = maxi(maxi(ne.origin.y, nw.origin.y), n.origin.y)
	var bottom: int = maxi(maxi(_below(arrow) if arrow != null else 0, _below(s)), maxi(_below(se), _below(sw)))
	var min_middle: int = maxi(_below(ne) + se.origin.y, _below(nw) + sw.origin.y)
	var tile_width: int = n.texture.get_width()
	var row_height: int = w.texture.get_height()
	var columns: int = MAX_COLUMNS
	var lines: PackedStringArray = wrap_lines(style, text, tile_width * columns)
	var text_lines: int = lines.size()
	while lines.size() * row_height < min_middle:
		lines.append("")
	if text_lines == 1:
		@warning_ignore("integer_division")
		columns = ((style.get_text_width(lines[0]) + tile_width - 1) / tile_width) | 1
	else:
		# A whole word wider than a line widens the balloon to fit it.
		for line: String in lines:
			@warning_ignore("integer_division")
			columns = maxi(columns, ((style.get_text_width(line) + tile_width - 1) / tile_width) | 1)
	var middle: int = tile_width * columns
	var width: int = right + middle + left
	var height: int = bottom + lines.size() * row_height + top
	var image := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	@warning_ignore("integer_division")
	var center_column: int = columns / 2
	var bottom_y: int = height - bottom
	for column: int in columns:
		var x: int = left + column * tile_width
		var top_piece: SpriteData = head if head != null and column == center_column else n
		_blend(image, top_piece, x, top)
		var bottom_piece: SpriteData = arrow if arrow != null and column == center_column else s
		_blend(image, bottom_piece, x, bottom_y)
	for row: int in lines.size():
		var y: int = top + row * row_height
		_blend(image, w, left, y)
		for column: int in columns:
			_blend(image, c, left + column * tile_width, y)
		_blend(image, e, left + middle, y)
	_blend(image, nw, left, top)
	_blend(image, ne, left + middle, top)
	_blend(image, sw, left, bottom_y)
	_blend(image, se, left + middle, bottom_y)
	var glyphs: Image = style.glyph_atlas.get_image() if style.glyph_atlas != null else null
	if glyphs != null:
		glyphs.convert(Image.FORMAT_RGBA8)
		for row: int in text_lines:
			@warning_ignore("integer_division")
			var pen: int = left + (middle - style.get_text_width(lines[row])) / 2
			_draw_text(image, style, glyphs, lines[row], pen, top - TEXT_RAISE + row * row_height)
	@warning_ignore("integer_division")
	return { "image": image, "top_left": Vector2i(ANCHOR_SHIFT - middle / 2 - left, -height) }


func _process(delta: float) -> void:
	_elapsed_ms += delta * 1000.0
	if _elapsed_ms >= _duration_ms or not is_instance_valid(speaker):
		queue_free()
		return
	_follow()


func _follow() -> void:
	# Global, so a balloon can sit in any layer (the field's, or the Cash Shop preview's clipped view).
	if is_instance_valid(speaker_avatar):
		# Taken from the avatar rather than the speaker, so the balloon follows whatever moves it: its height,
		# which the action decides and lying down lowers, and a dead ghost's drift around its death point.
		global_position = (speaker_avatar.global_position + Vector2(0, -speaker_avatar.get_height())).round()
		return
	global_position = (speaker.global_position + Vector2(anchor_offset)).round()


static func _right_of(part: SpriteData) -> int:
	return part.texture.get_width() - part.origin.x


static func _below(part: SpriteData) -> int:
	return part.texture.get_height() - part.origin.y


## Draws [param part] with its origin at ([param x], [param y]).
static func _blend(image: Image, part: SpriteData, x: int, y: int) -> void:
	var source: Image = part.texture.get_image()
	source.convert(Image.FORMAT_RGBA8)
	image.blend_rect(source, Rect2i(Vector2i.ZERO, source.get_size()), Vector2i(x, y) - part.origin)


## Draws [param line] from pen position [param x], text top [param y]: each glyph pixel blends the text color
## over the balloon by its coverage (k / 15), rounded to 4 bits per channel like the client's A4R4G4B4 canvas.
static func _draw_text(image: Image, style: ChatBalloonStyleData, glyphs: Image, line: String, x: int, y: int) -> void:
	var pen: int = x
	for index: int in line.length():
		var code: int = line.unicode_at(index)
		if style.glyph_rects.has(code):
			var rect: Rect2i = style.glyph_rects[code]
			var origin := Vector2i(pen + int(style.glyph_offsets[code]), y)
			for gy: int in rect.size.y:
				for gx: int in rect.size.x:
					var at: Vector2i = origin + Vector2i(gx, gy)
					var alpha: float = glyphs.get_pixel(rect.position.x + gx, rect.position.y + gy).a
					var coverage: int = roundi(alpha * COVERAGE_LEVELS)
					if coverage == 0 or at.x < 0 or at.y < 0 or at.x >= image.get_width() or at.y >= image.get_height():
						continue
					image.set_pixelv(
						at,
						_blend_text(image.get_pixelv(at), style.text_color, float(coverage) / COVERAGE_LEVELS),
					)
		pen += int(style.glyph_advances.get(code, style.glyph_advances.get(0x3F, 0)))


static func _blend_text(under: Color, text: Color, weight: float) -> Color:
	return Color(
		_quantize(lerpf(under.r, text.r, weight)),
		_quantize(lerpf(under.g, text.g, weight)),
		_quantize(lerpf(under.b, text.b, weight)),
		under.a,
	)


## Rounds a channel to 4 bits (multiples of 17 / 255).
static func _quantize(channel: float) -> float:
	return roundf(channel * COVERAGE_LEVELS) / COVERAGE_LEVELS
