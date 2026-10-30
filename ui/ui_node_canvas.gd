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
	show_text(label, font, baseline, shown, font_size, color)
	holder.add_child(label)
	return label


## Adds a hidden [TextureRect] to [param holder], for [method show_texture] to fill later (a pooled node made once
## and reused instead of made again per refresh).
static func pooled_texture(holder: Control) -> TextureRect:
	var shown_rect := TextureRect.new()
	shown_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shown_rect.visible = false
	holder.add_child(shown_rect)
	return shown_rect


## Shows [param shown_rect] (made by [method texture] or [method pooled_texture]) as [param picture] with its
## top-left at [param at], tinted by [param tint], as [method texture] would have made it.
static func show_texture(shown_rect: TextureRect, picture: Texture2D, at: Vector2, tint: Color = Color.WHITE) -> void:
	shown_rect.texture = picture
	shown_rect.size = picture.get_size()
	shown_rect.position = at
	shown_rect.modulate = tint
	shown_rect.visible = true


## Adds a hidden [UiText] to [param holder], for [method show_text] to fill later.
static func pooled_text(holder: Control) -> UiText:
	var label := UiText.new()
	label.visible = false
	holder.add_child(label)
	return label


## Shows [param label] (made by [method text] or [method pooled_text]) as [method text] would have made it.
static func show_text(
	label: UiText,
	font: Font,
	baseline: Vector2,
	shown: String,
	font_size: int,
	color: Color,
) -> void:
	label.font = font
	label.font_size = font_size
	label.color = color
	label.text = shown
	label.position = baseline - Vector2(0, font.get_ascent(font_size))
	# A Control is culled by its own rect: sized to the text, it stays drawn while any of it is on the screen (a
	# zero size vanished once its top-left left the view: NPC tags at the left edge, the user 2026-10-30).
	label.size = Vector2(
		font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x,
		font.get_height(font_size),
	)
	label.visible = true


## Adds a hidden [ColorRect] to [param holder], for [method show_rect] to fill later.
static func pooled_rect(holder: Control) -> ColorRect:
	var filled := ColorRect.new()
	filled.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filled.visible = false
	holder.add_child(filled)
	return filled


## Shows [param filled] (made by [method rect] or [method pooled_rect]) as a [param color] rectangle [param area].
static func show_rect(filled: ColorRect, area: Rect2, color: Color) -> void:
	filled.color = color
	filled.position = area.position
	filled.size = area.size
	filled.visible = true


## Hides the children of [param holder] from [param from] on (the pooled nodes a refill didn't use).
static func hide_from(holder: Node, from: int) -> void:
	for index: int in range(from, holder.get_child_count()):
		(holder.get_child(index) as CanvasItem).visible = false


## Adds a [param color] rectangle [param area] (a 1-px tall one stands in for a horizontal line).
static func rect(holder: Control, area: Rect2, color: Color) -> ColorRect:
	var filled := ColorRect.new()
	filled.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filled.color = color
	filled.position = area.position
	filled.size = area.size
	holder.add_child(filled)
	return filled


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
