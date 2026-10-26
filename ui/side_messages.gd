## The side messages (decomp/spec/ui.md 61): EXP, mesos and items gained and other system lines, at most
## [constant MAX_LINES] strips of [constant WIDTH] × [constant LINE_HEIGHT], the newest always in the bottom one.
## Each line's text is right-aligned in its strip (cut on the left when wider), with a 1 px opaque black shadow, and
## fades linearly from full opacity to nothing over its whole life ([constant LIFE_MS] unless given). A new line
## moves the others up a strip; past the cap the oldest goes at once. The host anchors the strips to the screen's bottom-right corner.
## The font (Arial 12) isn't in the spec; it matches live screenshots.
class_name SideMessages
extends Control

const MAX_LINES: int = 6
const WIDTH: int = 340
const LINE_HEIGHT: int = 14
const LIFE_MS: float = 6000.0
const TEXT_SIZE: int = 12
## The yellow of EXP lines without the white flag (fontColor 4).
const EXP_COLOR := Color(0xFFFF20FF)
const SHADOW_COLOR := Color.BLACK

## [text, color, age in ms, life in ms], oldest first.
var _lines: Array[Array] = []
var _font: Font


## The internal holder of the look's nodes ([UiNodeCanvas]); the first look is made at the end of the frame.
var _canvas: Control = _make_canvas()
var _repaint_queued: bool = false


func _make_canvas() -> Control:
	var canvas: Control = UiNodeCanvas.make_canvas(self)
	_queue_repaint()
	return canvas


## Makes the nodes again at the end of the frame (once, however many changes).
func _queue_repaint() -> void:
	if not _repaint_queued:
		_repaint_queued = true
		_repaint.call_deferred()


func _init() -> void:
	size = Vector2(WIDTH, MAX_LINES * LINE_HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


## Adds [param text] as the newest line in [param color], living [param life_ms]; the oldest beyond
## [constant MAX_LINES] goes at once.
func add_line(text: String, color: Color = Color.WHITE, life_ms: float = LIFE_MS) -> void:
	_lines.append([text, color, 0.0, life_ms])
	while _lines.size() > MAX_LINES:
		_lines.pop_front()
	_queue_repaint()


func _process(delta: float) -> void:
	if _lines.is_empty():
		return
	for line: Array in _lines:
		line[2] += delta * 1000.0
	_lines = _lines.filter(
		func(line: Array) -> bool:
			return line[2] < line[3],
	)
	_queue_repaint()


## The look as nodes on the internal canvas (made again after a change).
func _repaint() -> void:
	_repaint_queued = false
	UiNodeCanvas.clear(_canvas)
	if _font == null:
		_font = Assets.ui_font(TEXT_SIZE)
		if _font == null:
			_font = ThemeDB.fallback_font
	var ascent: float = _font.get_ascent(TEXT_SIZE)
	for index: int in _lines.size():
		var line: Array = _lines[index]
		var alpha: float = 1.0 - clampf(float(line[2]) / float(line[3]), 0.0, 1.0)
		var width: float = _font.get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
		# The newest line always takes the bottom strip; a short list sits at the bottom.
		var at := Vector2(WIDTH - width, LINE_HEIGHT * (MAX_LINES - _lines.size() + index) + ascent)
		UiNodeCanvas.text(_canvas, _font, at + Vector2.ONE, line[0], TEXT_SIZE, Color(SHADOW_COLOR, alpha))
		UiNodeCanvas.text(_canvas, _font, at, line[0], TEXT_SIZE, Color(line[1], alpha))
