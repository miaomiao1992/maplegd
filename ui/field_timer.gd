## The field timer (decomp/spec/field.md "Clocks", type 2): a 258 × 58 window top-center at (W / 2 − 129, 30) on
## Map/Obj/etc.img "timer/backgrnd" (the colon is in the art) with "clock/fontTime" digits (26 × 35) at y 12.
## Under an hour it shows mm ss: minute tens at x 94 (only when not 0), minute ones 124, second tens 174, second
## ones 204. From an hour on it shows h mm on "timer/backgrndhour": hour tens 93 (only when not 0), hour ones 123,
## minute tens 174, minute ones 204. The shown seconds are trunc((end − now) / 1000); at 0 it stays at 0:00 (the
## server returns the player and removes it).
class_name FieldTimer
extends Control

const UI_NAME: String = "MapClock"
const WINDOW_SIZE := Vector2(258, 58)
const TOP: int = 30
const DIGIT_Y: int = 12
const MINUTE_X: Array[int] = [94, 124]
const SECOND_X: Array[int] = [174, 204]
const HOUR_X: Array[int] = [93, 123]

## When the timer runs out, in field ms.
var end_ms: int = 0
## The field's clock (Callable() -> int, field ms).
var get_now: Callable = func() -> int: return 0

var _shown: int = -1
var _art: UiLayoutData


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = WINDOW_SIZE
	_art = Assets.ui_layout(UI_NAME)


## Starts the timer at [param seconds] from now.
func start(seconds: int) -> void:
	end_ms = int(get_now.call()) + seconds * 1000
	_shown = -1
	_update()


func _process(_delta: float) -> void:
	# Top-center of the screen (the HUD root), whatever its size.
	var parent := get_parent() as Control
	if parent != null:
		position = Vector2(floorf(parent.size.x / 2.0) - WINDOW_SIZE.x / 2.0, TOP)
	_update()


func _update() -> void:
	@warning_ignore("integer_division")
	var left: int = maxi((end_ms - int(get_now.call())) / 1000, 0)
	if left != _shown:
		_shown = left
		queue_redraw()


func _draw() -> void:
	if _art == null or _shown < 0:
		return
	@warning_ignore("integer_division")
	var hours: int = _shown / 3600
	@warning_ignore("integer_division")
	var minutes: int = _shown / 60 % 60
	var background: SpriteData = _art.get_canvas("timer/backgrndhour" if hours > 0 else "timer/backgrnd")
	if background != null:
		draw_texture(background.texture, Vector2.ZERO)
	if hours > 0:
		_draw_pair(hours, HOUR_X)
		_draw_pair(minutes, SECOND_X, true)
	else:
		_draw_pair(minutes, MINUTE_X)
		_draw_pair(_shown % 60, SECOND_X, true)


## [param value]'s two digits at [param xs]; the tens digit only when not 0 unless [param both].
func _draw_pair(value: int, xs: Array[int], both: bool = false) -> void:
	@warning_ignore("integer_division")
	var tens: int = value / 10
	if tens != 0 or both:
		_draw_digit(tens, xs[0])
	_draw_digit(value % 10, xs[1])


func _draw_digit(digit: int, x: int) -> void:
	var glyph: SpriteData = _art.get_canvas("clock/fontTime/%d" % digit)
	if glyph != null:
		draw_texture(glyph.texture, Vector2(x, DIGIT_Y))
