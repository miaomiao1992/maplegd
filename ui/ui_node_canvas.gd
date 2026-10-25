## Builds a list's look out of child nodes instead of drawing it: each call adds a [TextureRect] or a [UiText] child
## to a holder, at the place a draw call would have used, so a list that is laid out per refresh (the user list's
## rows) is plain nodes. [method clear] empties the holder first.
class_name UiNodeCanvas
extends RefCounted


## Removes [param holder]'s children.
static func clear(holder: Control) -> void:
	for child: Node in holder.get_children():
		holder.remove_child(child)
		child.queue_free()


## Adds [param picture] with its top-left at [param at].
static func texture(holder: Control, picture: Texture2D, at: Vector2) -> TextureRect:
	var shown_rect := TextureRect.new()
	shown_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shown_rect.texture = picture
	shown_rect.size = picture.get_size()
	shown_rect.position = at
	holder.add_child(shown_rect)
	return shown_rect


## Adds [param text] in [param font] at [param font_size] and [param color] with its baseline's start at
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


## Adds [param picture] stretched over [param area].
static func stretched(holder: Control, picture: Texture2D, area: Rect2) -> TextureRect:
	var shown_rect := TextureRect.new()
	shown_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shown_rect.texture = picture
	shown_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown_rect.stretch_mode = TextureRect.STRETCH_SCALE
	shown_rect.position = area.position
	shown_rect.size = area.size
	holder.add_child(shown_rect)
	return shown_rect
