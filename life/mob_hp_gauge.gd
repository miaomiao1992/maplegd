## The HP gauge over a mob's head (Classic World CMob::UpdateHPIndicator): the HP indicators the server sends
## are applied 500 ms apart, and the gauge disappears 50 s after the last one. Its look isn't traced (CW has no
## over-head gauge image in its data), so it is drawn as a plain bar.
class_name MobHpGauge
extends Node2D

## Queued indicators are applied this far apart, and the gauge hides this long after the last.
const APPLY_INTERVAL_MS: int = 500
const SHOWN_MS: int = 50000
## The bar's size, and how far above the mob's head it sits.
const SIZE := Vector2i(50, 5)
const RAISE: int = 10
const BORDER_COLOR := Color(0.0, 0.0, 0.0, 0.85)
const EMPTY_COLOR := Color(0.25, 0.25, 0.25, 0.85)
const FILL_COLOR := Color(0.9, 0.1, 0.1)

## The percent shown, or -1 while hidden.
var percent: int = -1

## Indicators waiting to apply: [code][apply time, percent][/code].
var _queue: Array[Array] = []
var _last_apply_ms: int = -APPLY_INTERVAL_MS
var _hide_ms: int = 0


## Queues an indicator of [param value] percent received at [param now_ms].
func add_indicator(value: int, now_ms: int) -> void:
	var apply_ms: int = maxi(now_ms, _last_apply_ms + APPLY_INTERVAL_MS)
	if not _queue.is_empty():
		apply_ms = maxi(apply_ms, int(_queue[-1][0]) + APPLY_INTERVAL_MS)
	_queue.append([apply_ms, clampi(value, 0, 100)])


## Applies the indicators due by [param now_ms] and hides the gauge once it has shown long enough.
func update(now_ms: int) -> void:
	while not _queue.is_empty() and now_ms - int(_queue[0][0]) >= 0:
		percent = int(_queue.pop_front()[1])
		_last_apply_ms = now_ms
		_hide_ms = now_ms + SHOWN_MS
		queue_redraw()
	if percent >= 0 and now_ms - _hide_ms >= 0:
		percent = -1
		queue_redraw()


func _draw() -> void:
	if percent < 0:
		return
	var origin := Vector2(-SIZE.x / 2.0, -RAISE - SIZE.y)
	draw_rect(Rect2(origin - Vector2.ONE, Vector2(SIZE) + Vector2(2, 2)), BORDER_COLOR)
	draw_rect(Rect2(origin, Vector2(SIZE)), EMPTY_COLOR)
	draw_rect(Rect2(origin, Vector2(SIZE.x * percent / 100.0, SIZE.y)), FILL_COLOR)
