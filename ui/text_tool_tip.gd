## The client's plain text tooltip (decomp/spec/ui-windows.md buddy list "Tooltip box"; CUIToolTip::ShowTextBox):
## Arial 12 white lines ("#…#" in the tooltip highlight #FF9900, live) in UIToolTip.img's Item/Frame2 box at the
## cursor + (20, 20). A text with line breaks ("\n") starts at (11, 14), 16 px a line, in a box as wide as its
## longest line + 17 and as tall as its text + 22 (the last line counting the font's 15); a single line is centered
## in a box of its width + 20 by the font's height + 6. Used by the buddy list's rows and headers.
## [method show_box] is the text box with another margin m at a fixed point, one line or more: text at (m + 5, m + 8),
## W = longest line + 2m + 5, H = text height + 2m + 10 (the Options window's tooltips use m 0; ui-windows.md 73d).
class_name TextToolTip
extends Control

const FRAME_UI: String = "UIToolTip"
const FONT_SIZE: int = 12
const HIGHLIGHT := Color8(0xFF, 0x99, 0x00)
const CURSOR_OFFSET := Vector2(20, 20)
const TEXT_AT := Vector2(11, 14)
const LINE_PITCH: float = 16.0
const BOX_WIDTH_ROOM: float = 17.0
const BOX_HEIGHT_ROOM: float = 22.0
const SINGLE_WIDTH_ROOM: float = 20.0
const SINGLE_HEIGHT_ROOM: float = 6.0
## The text box's own room around the margin (CUIToolTip::ShowTextBox: + 5 wide, + 10 tall, text at + (5, 8)).
const BOX_TEXT_AT := Vector2(5, 8)
const BOX_ROOM := Vector2(5, 10)
const DEFAULT_MARGIN: float = 6.0
## The name box's room and minimum width (its text centered, as the single-line box).
const NAME_WIDTH_ROOM: float = 8.0
const NAME_MIN_WIDTH: float = 26.0

## Each line's [text, color] runs.
var _lines: Array[Array] = []
var _single: bool = false
## Where the lines start in the box.
var _text_at := TEXT_AT


## The internal holder of the look's nodes ([UiNodeCanvas]); the first look is made at the end of the frame.
var _canvas: Control = _make_canvas()
var _repaint_queued: bool = false


func _make_canvas() -> Control:
	var canvas: Control = UiNodeCanvas.make_canvas(self)
	_queue_repaint()
	# The look follows the size (a drawn control redrew on a resize).
	resized.connect(_queue_repaint)
	return canvas


## Makes the nodes again at the end of the frame (once, however many changes).
func _queue_repaint() -> void:
	if not _repaint_queued:
		_repaint_queued = true
		_repaint.call_deferred()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	z_index = 100
	visible = false


## Shows [param text] (lines split at "\n") at [param cursor] (canvas coordinates).
func show_text(text: String, cursor: Vector2) -> void:
	_set_lines(text)
	var font: Font = Assets.ui_font(FONT_SIZE)
	var width: float = _get_width(font)
	var font_height: float = font.get_height(FONT_SIZE) if font != null else 15.0
	_text_at = TEXT_AT
	if _single:
		size = Vector2(width + SINGLE_WIDTH_ROOM, font_height + SINGLE_HEIGHT_ROOM)
	else:
		size = Vector2(width + BOX_WIDTH_ROOM, LINE_PITCH * (_lines.size() - 1) + font_height + BOX_HEIGHT_ROOM)
	global_position = (cursor + CURSOR_OFFSET).floor()
	visible = true
	_queue_repaint()


## The one-line name box (the NPC dialog's icon names; ui-drawing.md "NPC dialog scrolling, icon names, codes"):
## [param text] in a box its width + 8 by the font's height + 6 (at least 26 wide) at [param cursor] + (20, 20).
func show_name(text: String, cursor: Vector2, offset: Vector2 = CURSOR_OFFSET) -> void:
	_set_lines(text)
	var font: Font = Assets.ui_font(FONT_SIZE)
	var font_height: float = font.get_height(FONT_SIZE) if font != null else 15.0
	_single = true
	size = Vector2(maxf(_get_width(font) + NAME_WIDTH_ROOM, NAME_MIN_WIDTH), font_height + SINGLE_HEIGHT_ROOM)
	global_position = (cursor + offset).floor()
	visible = true
	_queue_repaint()


## Shows [param text] as a text box with [param margin], its top-left at [param at] (canvas coordinates).
func show_box(text: String, at: Vector2, margin: float = DEFAULT_MARGIN) -> void:
	_set_lines(text)
	_single = false
	var font: Font = Assets.ui_font(FONT_SIZE)
	var font_height: float = font.get_height(FONT_SIZE) if font != null else 15.0
	_text_at = Vector2(margin, margin) + BOX_TEXT_AT
	size = (
		Vector2(_get_width(font), LINE_PITCH * (_lines.size() - 1) + font_height)
		+ Vector2(2 * margin, 2 * margin) + BOX_ROOM
	)
	global_position = at.floor()
	visible = true
	_queue_repaint()


func _get_width(font: Font) -> float:
	var width: float = 0.0
	for runs: Array in _lines:
		width = maxf(width, _width(font, runs))
	return width


func _set_lines(text: String) -> void:
	_lines.clear()
	for paragraph: Array in UiRichText.parse(text, Color.WHITE):
		var runs: Array = []
		for character: Array in paragraph:
			var color: Color = HIGHLIGHT if character[1] == UiRichText.HIGHLIGHT else Color.WHITE
			if not runs.is_empty() and runs[-1][1] == color:
				runs[-1][0] += character[0]
			else:
				runs.append([character[0], color])
		_lines.append(runs)
	_single = _lines.size() == 1


## The look as nodes on the internal canvas (made again after a change).
func _repaint() -> void:
	_repaint_queued = false
	UiNodeCanvas.clear(_canvas)
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null or _lines.is_empty():
		return
	var frame: UiLayoutData = Assets.ui_layout(FRAME_UI)
	if frame != null:
		ItemToolTip.add_frame2(_canvas, frame, Rect2(Vector2.ZERO, size))
	if _single:
		var top: float = floorf((size.y - font.get_height(FONT_SIZE)) / 2.0)
		_add_runs(font, _lines[0], Vector2(floorf((size.x - _width(font, _lines[0])) / 2.0), top))
		return
	for index: int in _lines.size():
		_add_runs(font, _lines[index], _text_at + Vector2(0, LINE_PITCH * index))


func _add_runs(font: Font, runs: Array, at: Vector2) -> void:
	var x: float = at.x
	for run: Array in runs:
		UiNodeCanvas.text(_canvas, font, Vector2(x, at.y + font.get_ascent(FONT_SIZE)), run[0], FONT_SIZE, run[1])
		x += font.get_string_size(run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


static func _width(font: Font, runs: Array) -> float:
	var width: float = 0.0
	for run: Array in runs:
		width += font.get_string_size(run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x if font != null else 0.0
	return width
