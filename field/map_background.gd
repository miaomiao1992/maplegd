@tool
## Draws one map background, placed relative to the screen centre like the client (CMapLoadable::MakeBack,
## alpha 0x4819F0 / v83 0x63CD4E).
##
## Each axis sits at the background's x/y minus the sprite origin. On a fixed axis it is relative to the screen
## centre and shifted by rx/ry percent of the centre's position (integer division; a Shape2D "ratio" link to
## Gr2D's centre vector): rx = 0 stays on the screen, rx = -100 moves with the map. A scrolling axis moves by
## 100 px every 20000 / |r| ms from when the map loaded; v83 keeps it fixed to the map, the alpha to the screen
## ([ClientRules]). Tiled axes repeat every cx/cy pixels (the sprite size when 0).
class_name MapBackground
extends Node2D

## Distance a scrolling background moves per period.
const SCROLL_DISTANCE: int = 100
## Milliseconds per [constant SCROLL_DISTANCE] at a speed (rx/ry) of 1.
const SCROLL_PERIOD_MS: int = 20000

## The background: its set, sprite, placement, parallax and tiling.
@export var data: BackgroundData:
	set(value):
		data = value
		_update_sprite()

var sprite: SpriteData
var player: SpriteAnimationPlayer

var _start_ms: int = 0


func _ready() -> void:
	_start_ms = _get_time_ms()
	_update_sprite()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var frame: SpriteData = player.get_current_frame() if player != null else sprite
	if data == null or frame == null or frame.texture == null:
		return
	var center: Vector2i
	var view: Vector2i
	if Engine.is_editor_hint():
		# The editor's view stands in for the camera, so backgrounds follow panning (and zooming) there. The
		# editor pans with the viewport's global canvas transform, which the viewport transform includes.
		var to_screen: Transform2D = get_viewport_transform()
		var screen: Vector2 = get_viewport_rect().size
		center = Vector2i((to_screen.affine_inverse() * (screen / 2.0)).round())
		view = Vector2i((screen / to_screen.get_scale().abs()).ceil())
	else:
		var camera: Camera2D = get_viewport().get_camera_2d()
		center = Vector2i(camera.position) if camera != null else Vector2i.ZERO
		view = Vector2i(get_viewport_rect().size)
	var size := Vector2i(frame.texture.get_size())
	var base := Vector2i(data.x, data.y) - frame.origin
	var top_left := Vector2i(
			_axis_position(base.x, center.x, data.rx, _scrolls_horizontally(), _scrolls_vertically()),
			_axis_position(base.y, center.y, data.ry, _scrolls_vertically(), _scrolls_horizontally()))
	var period := Vector2i(data.cx if data.cx > 0 else size.x, data.cy if data.cy > 0 else size.y)
	@warning_ignore("integer_division")
	var view_start: Vector2i = center - view / 2
	for row: int in _tile_positions(top_left.y, period.y, view_start.y, view.y, _tiles_vertically()):
		for column: int in _tile_positions(top_left.x, period.x, view_start.x, view.x, _tiles_horizontally()):
			if data.flipped:
				draw_set_transform(Vector2(column + size.x, row), 0.0, Vector2(-1.0, 1.0))
				draw_texture(frame.texture, Vector2.ZERO)
				draw_set_transform(Vector2.ZERO)
			else:
				draw_texture(frame.texture, Vector2(column, row))


## Returns the world position of one axis: [param base] is the background's coordinate minus the sprite
## origin, [param center] the screen centre on that axis, [param ratio] its rx/ry.
func _axis_position(base: int, center: int, ratio: int, scrolling: bool, other_axis_scrolling: bool) -> int:
	if scrolling:
		return base + _scroll_offset(ratio) + (center if ClientRules.alpha else 0)
	if other_axis_scrolling and not ClientRules.alpha:
		# v83 detaches scrolling backgrounds from the centre and links this axis by (ratio + 100) percent.
		@warning_ignore("integer_division")
		return base + (ratio + 100) * center / 100
	@warning_ignore("integer_division")
	return center + base + ratio * center / 100


## Offset of a scrolling axis: SCROLL_DISTANCE px every SCROLL_PERIOD_MS / |speed| ms in the speed's direction.
func _scroll_offset(speed: int) -> int:
	# The editor shows scrolling backgrounds at their base position.
	if speed == 0 or Engine.is_editor_hint():
		return 0
	@warning_ignore("integer_division")
	var period_ms: int = SCROLL_PERIOD_MS / absi(speed)
	var elapsed_ms: int = _get_time_ms() - _start_ms
	# The client animates from SCROLL_DISTANCE behind the base position to the base over the first period.
	return signi(speed) * (MovementController.round_half_up(float(SCROLL_DISTANCE * elapsed_ms) / period_ms)
			- SCROLL_DISTANCE)


func _tile_positions(start: int, period: int, view_start: int, view_size: int, tiled: bool) -> Array[int]:
	if not tiled or period <= 0:
		return [start]
	var first: int = view_start - posmod(view_start - start, period)
	var positions: Array[int] = []
	var offset: int = first
	while offset < view_start + view_size:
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


## Takes the sprite (or, for animated backgrounds, the animation) from the background's set.
func _update_sprite() -> void:
	if not is_inside_tree():
		return
	if player != null:
		player.queue_free()
		player = null
	sprite = null
	MapScene.use_assets_of(self)
	var background_set: MapBackgroundSetData = Assets.background_set(data.background_set_name) 			if data != null and not data.background_set_name.is_empty() else null
	if background_set == null:
		queue_redraw()
		return
	modulate.a = data.alpha / 255.0
	if data.animated:
		player = SpriteAnimationPlayer.new()
		player.animation = background_set.get_animation(data.number)
		player.visible = false
		add_child(player)
	else:
		sprite = background_set.get_sprite(data.number)
	queue_redraw()


## The game clock's time; the editor (without one) uses real time.
func _get_time_ms() -> int:
	if Engine.is_editor_hint():
		return Time.get_ticks_msec()
	return GameClockNode.of(self).get_time_ms()
