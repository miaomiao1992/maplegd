## The cloud overlay of maps with info "cloud" = 1 (decomp/spec/field.md "Weather" 6; Perion's maps): at entry,
## 10–29 + 30 · min(1, area of the bounds ± 200 / 9,000,000) Map/MapHelper.img "weather/cloud/<0..6>" sprites at random
## over the map bounds ± 200, alpha 140–219, each drifting by (500 + 10r, (r − 60) / 4) px every 30 s (r random 0–99),
## wrapping inside the bounds. Assumed: drawn over the map, linear drift.
class_name CloudOverlay
extends Node2D

const UI_NAME: String = "MapHelper"
const PIECES: int = 7
const MARGIN: int = 200
const FULL_AREA: float = 9000000.0
const DRIFT_PERIOD_S: float = 30.0

## The sprites: [texture, position, velocity (px/s), alpha].
var _clouds: Array = []
var _bounds := Rect2()


## Scatters the clouds over [param map_bounds].
func setup(map_bounds: Rect2i) -> void:
	_bounds = Rect2(map_bounds).grow(MARGIN)
	var art: UiLayoutData = Assets.ui_layout(UI_NAME)
	if art == null:
		return
	var count: int = 10 + randi() % 20 + int(30.0 * minf(1.0, _bounds.get_area() / FULL_AREA))
	for index: int in count:
		var piece: SpriteData = art.get_canvas("weather/cloud/%d" % (randi() % PIECES))
		if piece == null:
			continue
		var r: int = randi() % 100
		var at := Vector2(_bounds.position.x + randf() * _bounds.size.x, _bounds.position.y + randf() * _bounds.size.y)
		var velocity := Vector2(500 + 10 * r, (r - 60) / 4.0) / DRIFT_PERIOD_S
		_clouds.append([piece.texture, at, velocity, (140 + randi() % 80) / 255.0])


func _process(delta: float) -> void:
	for cloud: Array in _clouds:
		var at: Vector2 = cloud[1] + (cloud[2] as Vector2) * delta
		at.x = _bounds.position.x + fposmod(at.x - _bounds.position.x, _bounds.size.x)
		at.y = _bounds.position.y + fposmod(at.y - _bounds.position.y, _bounds.size.y)
		cloud[1] = at
	queue_redraw()


func _draw() -> void:
	for cloud: Array in _clouds:
		draw_texture(cloud[0], (cloud[1] as Vector2).floor(), Color(1, 1, 1, cloud[3]))
