## Builds a control's look out of child nodes instead of drawing it: each call adds a [TextureRect], [ColorRect] or
## [UiText] child to a holder, at the place a draw call would have used, so a look that is laid out per refresh (the
## user list's rows, a tooltip, an item slot) is plain nodes. [method clear] empties the holder first;
## [method make_canvas] gives a control the internal holder the converted controls build into.
class_name UiNodeCanvas
extends RefCounted


## An internal "Canvas" child of [param owner], under its other children (not saved with a scene).
static func make_canvas(owner: CanvasItem) -> Control:
	var canvas := Control.new()
	canvas.name = "Canvas"
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	owner.add_child(canvas, false, Node.INTERNAL_MODE_FRONT)
	return canvas


## Removes [param holder]'s children.
static func clear(holder: Control) -> void:
	for child: Node in holder.get_children():
		holder.remove_child(child)
		child.queue_free()


## Adds [param picture] with its top-left at [param at], tinted by [param tint].
static func texture(holder: Control, picture: Texture2D, at: Vector2, tint: Color = Color.WHITE) -> TextureRect:
	var shown_rect := TextureRect.new()
	shown_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shown_rect.texture = picture
	shown_rect.size = picture.get_size()
	shown_rect.position = at
	shown_rect.modulate = tint
	holder.add_child(shown_rect)
	return shown_rect


## Adds [param shown] in [param font] at [param font_size] and [param color] with its baseline's start at
## [param baseline] (where draw_string would put it).
static func text(holder: Control, font: Font, baseline: Vector2, shown: String, font_size: int, color: Color) -> UiText:
	var label := UiText.new()
	label.font = font
	label.font_size = font_size
	label.color = color
	label.text = shown
	label.position = baseline - Vector2(0, font.get_ascent(font_size))
	holder.add_child(label)
	return label


## Adds a [param color] rectangle [param area] (a 1-px tall one stands in for a horizontal line).
static func rect(holder: Control, area: Rect2, color: Color) -> ColorRect:
	var filled := ColorRect.new()
	filled.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filled.color = color
	filled.position = area.position
	filled.size = area.size
	holder.add_child(filled)
	return filled


## Adds a 1-px [param color] border just inside the pixel rect [param area] (what draw_rect(area.grow(−0.5), color,
## false, 1) paints).
static func outline(holder: Control, area: Rect2, color: Color) -> void:
	rect(holder, Rect2(area.position, Vector2(area.size.x, 1)), color)
	rect(holder, Rect2(area.position.x, area.end.y - 1, area.size.x, 1), color)
	rect(holder, Rect2(area.position.x, area.position.y + 1, 1, area.size.y - 2), color)
	rect(holder, Rect2(area.end.x - 1, area.position.y + 1, 1, area.size.y - 2), color)


## Adds [param picture] stretched over [param area], tinted by [param tint]. A negative width or height flips it and
## keeps the position, as draw_texture_rect does (a tooltip too short for its frame's middle row).
static func stretched(holder: Control, picture: Texture2D, area: Rect2, tint: Color = Color.WHITE) -> TextureRect:
	var shown_rect := TextureRect.new()
	shown_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shown_rect.texture = picture
	shown_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown_rect.stretch_mode = TextureRect.STRETCH_SCALE
	shown_rect.flip_h = area.size.x < 0.0
	shown_rect.flip_v = area.size.y < 0.0
	shown_rect.position = area.position
	shown_rect.size = area.size.abs()
	shown_rect.modulate = tint
	holder.add_child(shown_rect)
	return shown_rect


## Adds the [param source] part of [param picture] stretched over [param area] (an atlas frame's part is taken from
## its sheet).
static func region(
	holder: Control,
	picture: Texture2D,
	area: Rect2,
	source: Rect2,
	tint: Color = Color.WHITE,
) -> TextureRect:
	var part := AtlasTexture.new()
	var atlas := picture as AtlasTexture
	if atlas != null:
		part.atlas = atlas.atlas
		part.region = Rect2(atlas.region.position + source.position, source.size)
	else:
		part.atlas = picture
		part.region = source
	return stretched(holder, part, area, tint)


## Adds [param picture] repeated over [param area] from its top-left ([TiledTextureRect]: atlas frames tile too).
static func tiled(holder: Control, picture: Texture2D, area: Rect2) -> TiledTextureRect:
	var tiles := TiledTextureRect.new()
	tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tiles.texture = picture
	tiles.position = area.position
	tiles.size = area.size
	holder.add_child(tiles)
	return tiles
