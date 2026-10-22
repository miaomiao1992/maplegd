## Draws [member texture] repeated from its top-left corner over its whole size, like a [TextureRect] with
## [constant TextureRect.STRETCH_TILE]. Converted textures are regions of sprite sheets ([AtlasTexture]), which a
## TextureRect can't tile.
@tool
class_name TiledTextureRect
extends Control

@export var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()


func _draw() -> void:
	if texture == null:
		return
	var tile: Vector2 = texture.get_size()
	if tile.x <= 0.0 or tile.y <= 0.0:
		return
	var y: float = 0.0
	while y < size.y:
		var height: float = minf(tile.y, size.y - y)
		var x: float = 0.0
		while x < size.x:
			var width: float = minf(tile.x, size.x - x)
			draw_texture_rect_region(texture, Rect2(x, y, width, height), Rect2(0.0, 0.0, width, height))
			x += tile.x
		y += tile.y
