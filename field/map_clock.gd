## A map's time-of-day clock (decomp/spec/field.md "Clocks", the map clock; live only 010002090, the Ellinia ship
## station): drawn in the map's "clock" area as AM/PM then hh:mm in Map/Obj/etc.img "clock/fontTime" glyphs, the
## "comma" colon at α 64 on odd seconds; no seconds. In an area W × H wide the glyphs start at
## x0 = (W − 2 · (17 + 2 · 26) − 22 − 8) >> 1 and y = (H − 35) >> 1: AM/PM at x0, the hour digits at x0 + 39 and
## + 67, the colon at + 95, the minute digits at + 114 and + 142. It shows AM 12:00 until the server sets the time
## (clock type 1), then runs on with the field time as a normal 12-hour clock: AM / PM follows the running hour and
## 12 shows instead of 00 (CW freezes AM / PM at the set and shows "PM 13", a bug the clone doesn't copy:
## docs/roadmap/README.md "Intentional differences").
class_name MapClock
extends Node2D

## A 12-hour clock: hours 0 and 12 show as 12.
const HOURS_PER_HALF: int = 12
const UI_NAME: String = "MapClock"
const FONT: String = "clock/fontTime/"
const GLYPH_X: Array[int] = [39, 67, 95, 114, 142]
const FADED_COLON := Color(1, 1, 1, 64 / 255.0)
const SECONDS_PER_DAY: int = 86400

## The clock's area in map coordinates.
var area := Rect2i()
## The field's clock (Callable() -> int, field ms).
var get_now: Callable = func() -> int:
	return 0

## The time of day (seconds) at [member _set_ms]; −1 until set.
var _set_seconds: int = -1
var _set_ms: int = 0
var _shown: int = -1
var _art: UiLayoutData


func _init() -> void:
	_art = Assets.ui_layout(UI_NAME)


## Sets the time of day (clock type 1).
func set_time(hour: int, minute: int, second: int) -> void:
	_set_seconds = hour * 3600 + minute * 60 + second
	_set_ms = int(get_now.call())
	_shown = -1


func _ready() -> void:
	position = Vector2(area.position)


func _process(_delta: float) -> void:
	var now: int = _get_seconds()
	if now != _shown:
		_shown = now
		queue_redraw()


func _get_seconds() -> int:
	if _set_seconds < 0:
		return 0
	@warning_ignore("integer_division")
	return (_set_seconds + (int(get_now.call()) - _set_ms) / 1000) % SECONDS_PER_DAY


func _draw() -> void:
	if _art == null:
		return
	var seconds: int = maxi(_shown, 0)
	@warning_ignore("integer_division")
	var hour: int = seconds / 3600
	@warning_ignore("integer_division")
	var minute: int = seconds / 60 % 60
	@warning_ignore("integer_division")
	var x0: int = (area.size.x - 2 * (17 + 2 * 26) - 22 - 8) >> 1
	@warning_ignore("integer_division")
	var y: int = (area.size.y - 35) >> 1
	_draw_glyph("pm" if hour >= HOURS_PER_HALF else "am", x0, y)
	var shown_hour: int = hour % HOURS_PER_HALF if hour % HOURS_PER_HALF != 0 else HOURS_PER_HALF
	@warning_ignore("integer_division")
	_draw_glyph(str(shown_hour / 10), x0 + GLYPH_X[0], y)
	_draw_glyph(str(shown_hour % 10), x0 + GLYPH_X[1], y)
	_draw_glyph("comma", x0 + GLYPH_X[2], y, FADED_COLON if seconds % 2 == 1 else Color.WHITE)
	@warning_ignore("integer_division")
	_draw_glyph(str(minute / 10), x0 + GLYPH_X[3], y)
	_draw_glyph(str(minute % 10), x0 + GLYPH_X[4], y)


func _draw_glyph(glyph_name: String, x: int, y: int, color := Color.WHITE) -> void:
	var glyph: SpriteData = _art.get_canvas(FONT + glyph_name)
	if glyph != null:
		draw_texture(glyph.texture, Vector2(x, y), color)
