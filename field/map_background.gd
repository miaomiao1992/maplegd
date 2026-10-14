## Draws one map background with parallax and tiling relative to the active camera.
##
## Parallax: rx/ry of 0 keeps the sprite fixed in the world, -100 fixes it to the screen. Scrolling types
## move by rx/ry over time. The exact client formulas are still to be verified.
class_name MapBackground
extends Node2D

## Pixels per second a scrolling background moves per unit of rx/ry.
const SCROLL_SPEED_SCALE: float = 20.0

var data: BackgroundData
var sprite: SpriteData
var player: SpriteAnimationPlayer

var _scroll: Vector2 = Vector2.ZERO


## Shows [param background] using [param static_sprite] or, for animated ones, [param animation].
func setup(background: BackgroundData, static_sprite: SpriteData, animation: SpriteAnimationData) -> void:
	data = background
	sprite = static_sprite
	modulate.a = data.alpha / 255.0
	if animation != null:
		player = SpriteAnimationPlayer.new()
		player.animation = animation
		player.visible = false
		add_child(player)


func _process(delta: float) -> void:
	match data.type:
		BackgroundData.Type.SCROLLING_HORIZONTAL, BackgroundData.Type.SCROLLING_HORIZONTAL_TILED_VERTICAL:
			_scroll.x += data.rx * SCROLL_SPEED_SCALE * delta
		BackgroundData.Type.SCROLLING_VERTICAL, BackgroundData.Type.SCROLLING_VERTICAL_TILED_HORIZONTAL:
			_scroll.y += data.ry * SCROLL_SPEED_SCALE * delta
	queue_redraw()


func _draw() -> void:
	var frame: SpriteData = player.get_frame() if player != null else sprite
	if frame == null or frame.texture == null:
		return
	var camera: Camera2D = get_viewport().get_camera_2d()
	var center: Vector2 = camera.get_screen_center_position() if camera != null else Vector2.ZERO
	var view: Vector2 = get_viewport_rect().size
	var size := Vector2(frame.texture.get_size())
	var anchor := Vector2(data.x, data.y) - Vector2(frame.origin) + _scroll
	if not _scrolls_horizontally():
		anchor.x -= data.rx * center.x / 100.0
	if not _scrolls_vertically():
		anchor.y -= data.ry * center.y / 100.0
	anchor = anchor.round()
	var period := Vector2(float(data.cx) if data.cx > 0 else size.x, float(data.cy) if data.cy > 0 else size.y)
	var columns: Array[float] = _tile_positions(anchor.x, period.x, center.x - view.x / 2.0, view.x, _tiles_horizontally())
	var rows: Array[float] = _tile_positions(anchor.y, period.y, center.y - view.y / 2.0, view.y, _tiles_vertically())
	for row: float in rows:
		for column: float in columns:
			if data.flipped:
				draw_set_transform(Vector2(column + size.x, row), 0.0, Vector2(-1.0, 1.0))
				draw_texture(frame.texture, Vector2.ZERO)
				draw_set_transform(Vector2.ZERO)
			else:
				draw_texture(frame.texture, Vector2(column, row))


func _tile_positions(start: float, period: float, view_start: float, view_size: float, tiled: bool) -> Array[float]:
	if not tiled or period <= 0.0:
		return [start]
	var first: float = start - ceilf((start - view_start) / period) * period - period
	var positions: Array[float] = []
	var offset: float = first
	while offset < view_start + view_size + period:
		positions.append(offset)
		offset += period
	return positions


func _tiles_horizontally() -> bool:
	return data.type in [BackgroundData.Type.TILED_HORIZONTAL, BackgroundData.Type.TILED_BOTH,
			BackgroundData.Type.SCROLLING_HORIZONTAL, BackgroundData.Type.SCROLLING_VERTICAL_TILED_HORIZONTAL,
			BackgroundData.Type.SCROLLING_HORIZONTAL_TILED_VERTICAL]


func _tiles_vertically() -> bool:
	return data.type in [BackgroundData.Type.TILED_VERTICAL, BackgroundData.Type.TILED_BOTH,
			BackgroundData.Type.SCROLLING_VERTICAL, BackgroundData.Type.SCROLLING_HORIZONTAL_TILED_VERTICAL,
			BackgroundData.Type.SCROLLING_VERTICAL_TILED_HORIZONTAL]


func _scrolls_horizontally() -> bool:
	return data.type in [BackgroundData.Type.SCROLLING_HORIZONTAL,
			BackgroundData.Type.SCROLLING_HORIZONTAL_TILED_VERTICAL]


func _scrolls_vertically() -> bool:
	return data.type in [BackgroundData.Type.SCROLLING_VERTICAL,
			BackgroundData.Type.SCROLLING_VERTICAL_TILED_HORIZONTAL]
