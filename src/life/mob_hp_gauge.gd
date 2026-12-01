## The HP gauge over a mob's head (decomp/spec/mobs.md 13–16; CMob::UpdateHPIndicator): every HP indicator the
## server sends shows on the next update, and the gauge disappears 50 s after the last one. Drawn in code, 52 × 10:
## a black frame, white (1, 1, 50, 8), black (2, 2, 48, 6), then the fill from (3, 3), 46 × % / 100 wide, green
## #00FF00 with a #A00300 row at y 6. A drop leaves the lost part (from the old fill to the new) in #E60003 with the
## same #A00300 row, one layer faded linearly from opaque to 0 over 2000 ms; another drop rebuilds it at full
## opacity from the previous fill (mobs.md 16, CMob::DrawHPGauge 0x141D33900). The mob places it (its body's center
## x − 26, its top − 30) and decides whether it shows (Enemy Info's HP bit, not hideHP).
class_name MobHpGauge
extends Node2D

## The gauge hides this long after the last indicator.
const SHOWN_MS: int = 50000
const SIZE := Vector2(52, 10)
## Where the gauge's top-left sits from the body's top center.
const OFFSET := Vector2(-26, -30)
const FILL_AT := Vector2(3, 3)
const FILL_WIDTH: float = 46.0
const FILL_HEIGHT: float = 3.0
const EDGE_Y: float = 6.0
const FILL_COLOR := Color8(0x00, 0xFF, 0x00)
## A friendly mob's fill (mobs.md 16h: 0xFFFF0000 instead of green).
const FRIENDLY_FILL_COLOR := Color8(0xFF, 0x00, 0x00)
const EDGE_COLOR := Color8(0xA0, 0x03, 0x00)
const TRAIL_COLOR := Color8(0xE6, 0x00, 0x03)
const TRAIL_MS: float = 2000.0

## The percent shown, or -1 while hidden.
var percent: int = -1

## Indicators waiting to apply: [code][apply time, percent][/code].
var _queue: Array[Array] = []
var _hide_ms: int = 0
var _trail_since_ms: int = -1
var _fill: ColorRect
var _fill_edge: ColorRect
var _trail: Node2D


func _init() -> void:
	visible = false
	_add_rect(Vector2.ZERO, SIZE, Color.BLACK)
	_add_rect(Vector2(1, 1), SIZE - Vector2(2, 2), Color.WHITE)
	_add_rect(Vector2(2, 2), SIZE - Vector2(4, 4), Color.BLACK)
	_trail = Node2D.new()
	_trail.name = "Trail"
	_trail.visible = false
	add_child(_trail)
	_add_rect(Vector2.ZERO, Vector2(0, FILL_HEIGHT), TRAIL_COLOR, _trail).name = "Lost"
	_add_rect(Vector2(0, EDGE_Y - FILL_AT.y), Vector2(0, 1), EDGE_COLOR, _trail).name = "LostEdge"
	_fill = _add_rect(FILL_AT, Vector2(0, FILL_HEIGHT), FILL_COLOR)
	_fill_edge = _add_rect(Vector2(FILL_AT.x, EDGE_Y), Vector2(0, 1), EDGE_COLOR)


func _add_rect(at: Vector2, rect_size: Vector2, color: Color, parent: Node = self) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = at
	rect.size = rect_size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect


## The fill's color ([constant FILL_COLOR], or [constant FRIENDLY_FILL_COLOR] on a friendly mob).
func get_fill_color() -> Color:
	return _fill.color


## Whether an indicator has arrived and the gauge hasn't timed out (the name tag lives as long).
func is_alive() -> bool:
	return percent >= 0


## Shows an indicator of [param value] percent received at [param now_ms] at once: the gauge follows every HP change
## (live doesn't space them out; mobs.md 14 reads them queued 500 ms apart).
func add_indicator(value: int, now_ms: int) -> void:
	_queue.append([now_ms, clampi(value, 0, 100)])


## A friendly mob's gauge at [param value] percent, set at once at [param now_ms] (mobs.md 16h): the red fill and no
## lost-HP trail. It stays [constant SHOWN_MS] after the last damage message (assumed (M): read literally, CW's
## damage message doesn't restart the removal timer).
func show_friendly(value: int, now_ms: int) -> void:
	_fill.color = FRIENDLY_FILL_COLOR
	percent = clampi(value, 0, 100)
	_hide_ms = now_ms + SHOWN_MS
	var width: float = _width(percent)
	_fill.size.x = width
	_fill_edge.size.x = width
	_trail_since_ms = -1
	_trail.visible = false


## Applies the indicators due by [param now_ms], fades the trail and times the gauge out.
func update(now_ms: int) -> void:
	while not _queue.is_empty() and now_ms - int(_queue[0][0]) >= 0:
		_apply(int(_queue.pop_front()[1]), now_ms)
	if percent >= 0 and now_ms - _hide_ms >= 0:
		percent = -1
	if _trail_since_ms >= 0:
		var faded: float = (now_ms - _trail_since_ms) / TRAIL_MS
		_trail.modulate.a = 1.0 - clampf(faded, 0.0, 1.0)
		_trail.visible = faded < 1.0
		if faded >= 1.0:
			_trail_since_ms = -1


func _apply(value: int, now_ms: int) -> void:
	var old_width: float = _width(percent) if percent >= 0 else -1.0
	percent = value
	_hide_ms = now_ms + SHOWN_MS
	var width: float = _width(value)
	_fill.size.x = width
	_fill_edge.size.x = width
	if old_width > width:
		_trail.position = FILL_AT + Vector2(width, 0)
		for rect: ColorRect in [_trail.get_node(^"Lost"), _trail.get_node(^"LostEdge")]:
			rect.size.x = old_width - width
		_trail_since_ms = now_ms
		_trail.modulate.a = 1.0
		_trail.visible = true


static func _width(value: int) -> float:
	@warning_ignore("integer_division")
	return float(int(FILL_WIDTH) * value / 100)
