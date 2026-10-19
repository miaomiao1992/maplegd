## The side messages (decomp/spec/ui.md 61): EXP, mesos and items gained and other system lines, at most
## [constant MAX_LINES], right-aligned in a [constant WIDTH] px column; each lives [constant LIFE_MS], then fades.
## Their font and the fade's length aren't in the spec: Arial 12 white with a dark shadow and a 500 ms fade are
## assumed.
class_name SideMessages
extends Control

const MAX_LINES: int = 6
const WIDTH: int = 340
const LIFE_MS: float = 6000.0
const FADE_MS: float = 500.0
const TEXT_SIZE: int = 12
const LINE_HEIGHT: int = 15
const TEXT_COLOR := Color.WHITE
const SHADOW_COLOR := Color(0.0, 0.0, 0.0, 0.8)

## [text, age in ms], oldest first.
var _lines: Array[Array] = []
var _font := SystemFont.new()


func _init() -> void:
	_font.font_names = PackedStringArray(["Arial"])
	_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	size = Vector2(WIDTH, MAX_LINES * LINE_HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Adds [param text] as the newest line, dropping the oldest beyond [constant MAX_LINES].
func add_line(text: String) -> void:
	_lines.append([text, 0.0])
	while _lines.size() > MAX_LINES:
		_lines.pop_front()
	queue_redraw()


func _process(delta: float) -> void:
	if _lines.is_empty():
		return
	for line: Array in _lines:
		line[1] += delta * 1000.0
	_lines = _lines.filter(func(line: Array) -> bool: return line[1] < LIFE_MS + FADE_MS)
	queue_redraw()


func _draw() -> void:
	var ascent: float = _font.get_ascent(TEXT_SIZE)
	var y: float = size.y - _lines.size() * LINE_HEIGHT
	for line: Array in _lines:
		var alpha: float = 1.0 - clampf((float(line[1]) - LIFE_MS) / FADE_MS, 0.0, 1.0)
		var at := Vector2(0.0, y + ascent)
		draw_string(_font, at + Vector2.ONE, line[0], HORIZONTAL_ALIGNMENT_RIGHT, WIDTH, TEXT_SIZE,
				Color(SHADOW_COLOR, SHADOW_COLOR.a * alpha))
		draw_string(_font, at, line[0], HORIZONTAL_ALIGNMENT_RIGHT, WIDTH, TEXT_SIZE, Color(TEXT_COLOR, alpha))
		y += LINE_HEIGHT
