## The field timer (decomp/spec/field.md "Clocks", type 2): a 258 × 58 window top-center at (W / 2 − 129, 30) on
## Map/Obj/etc.img "timer/backgrnd" (the colon is in the art) with "clock/fontTime" digits (26 × 35) at y 12.
## Under an hour it shows mm ss: minute tens at x 94 (only when not 0), minute ones 124, second tens 174, second
## ones 204. From an hour on it shows h mm on "timer/backgrndhour": hour tens 93 (only when not 0), hour ones 123,
## minute tens 174, minute ones 204. The shown seconds are trunc((end − now) / 1000); at 0 it stays at 0:00 (the
## server returns the player and removes it). Its scene (res://ui/<client>/FieldTimer.tscn, made by
## [method build_extras]) holds the background and the four digits, which [method _update] fills.
class_name FieldTimer
extends Control

const UI_NAME: String = "MapClock"
const SCENE_NAME: String = "FieldTimer"
const WINDOW_SIZE := Vector2(258, 58)
const TOP: int = 30
const DIGIT_Y: int = 12
const MINUTE_X: Array[int] = [94, 124]
const SECOND_X: Array[int] = [174, 204]
const HOUR_X: Array[int] = [93, 123]
const BACKGROUND: NodePath = ^"Background"
## The four digit nodes, left to right ("Digit0" … "Digit3").
const DIGITS: int = 4

## When the timer runs out, in field ms.
var end_ms: int = 0
## The field's clock (Callable() -> int, field ms).
var get_now: Callable = func() -> int:
	return 0

var _shown: int = -1
var _art: UiLayoutData


static func create() -> FieldTimer:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	if ResourceLoader.exists(path):
		return load(path).instantiate() as FieldTimer
	var timer := FieldTimer.new()
	timer.build_extras()
	return timer


## Adds the timer's nodes (saved with its scene): the background and the four digits, empty until it starts.
func build_extras() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = WINDOW_SIZE
	for index: int in DIGITS + 1:
		var rect := TextureRect.new()
		rect.name = String(BACKGROUND) if index == 0 else "Digit%d" % (index - 1)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.position = Vector2(0, 0 if index == 0 else DIGIT_Y)
		add_child(rect)


func _ready() -> void:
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
	if left == _shown or _art == null:
		return
	_shown = left
	@warning_ignore("integer_division")
	var hours: int = _shown / 3600
	@warning_ignore("integer_division")
	var minutes: int = _shown / 60 % 60
	_set_texture(get_node(BACKGROUND), _art.get_canvas("timer/backgrndhour" if hours > 0 else "timer/backgrnd"))
	if hours > 0:
		_show_pair(0, hours, HOUR_X)
		_show_pair(2, minutes, SECOND_X, true)
	else:
		_show_pair(0, minutes, MINUTE_X)
		_show_pair(2, _shown % 60, SECOND_X, true)


## Digits [param first] and [param first] + 1 show [param value] at [param xs]; the tens digit only when not 0 unless
## [param both].
func _show_pair(first: int, value: int, xs: Array[int], both: bool = false) -> void:
	@warning_ignore("integer_division")
	var tens: int = value / 10
	var tens_digit: TextureRect = get_node("Digit%d" % first)
	var ones_digit: TextureRect = get_node("Digit%d" % (first + 1))
	tens_digit.visible = tens != 0 or both
	tens_digit.position.x = xs[0]
	_set_texture(tens_digit, _art.get_canvas("clock/fontTime/%d" % tens))
	ones_digit.position.x = xs[1]
	_set_texture(ones_digit, _art.get_canvas("clock/fontTime/%d" % (value % 10)))


static func _set_texture(rect: TextureRect, sprite: SpriteData) -> void:
	rect.texture = sprite.texture if sprite != null else null
	rect.size = sprite.texture.get_size() if sprite != null else Vector2.ZERO
