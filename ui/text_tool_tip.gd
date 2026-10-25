## The client's plain text tooltip (decomp/spec/ui-windows.md buddy list "Tooltip box"; CUIToolTip::ShowTextBox):
## Arial 12 white lines ("#…#" in the tooltip highlight #FF9900, live) in UIToolTip.img's Item/Frame2 box at the
## cursor + (20, 20). A text with line breaks ("\n") starts at (11, 14), 16 px a line, in a box as wide as its
## longest line + 17 and as tall as its text + 22 (the last line counting the font's 15); a single line is centered
## in a box of its width + 20 by the font's height + 6. Used by the buddy list's rows and headers.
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

## Each line's [text, color] runs.
var _lines: Array[Array] = []
var _single: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	z_index = 100
	visible = false


## Shows [param text] (lines split at "\n") at [param cursor] (canvas coordinates).
func show_text(text: String, cursor: Vector2) -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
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
	var width: float = 0.0
	for runs: Array in _lines:
		width = maxf(width, _width(font, runs))
	var font_height: float = font.get_height(FONT_SIZE) if font != null else 15.0
	if _single:
		size = Vector2(width + SINGLE_WIDTH_ROOM, font_height + SINGLE_HEIGHT_ROOM)
	else:
		size = Vector2(width + BOX_WIDTH_ROOM, LINE_PITCH * (_lines.size() - 1) + font_height + BOX_HEIGHT_ROOM)
	global_position = (cursor + CURSOR_OFFSET).floor()
	visible = true
	queue_redraw()


func _draw() -> void:
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null or _lines.is_empty():
		return
	var frame: UiLayoutData = Assets.ui_layout(FRAME_UI)
	if frame != null:
		ItemToolTip.draw_frame2(self, frame, Rect2(Vector2.ZERO, size))
	if _single:
		var top: float = floorf((size.y - font.get_height(FONT_SIZE)) / 2.0)
		_draw_runs(font, _lines[0], Vector2(floorf((size.x - _width(font, _lines[0])) / 2.0), top))
		return
	for index: int in _lines.size():
		_draw_runs(font, _lines[index], TEXT_AT + Vector2(0, LINE_PITCH * index))


func _draw_runs(font: Font, runs: Array, at: Vector2) -> void:
	var x: float = at.x
	for run: Array in runs:
		draw_string(font, Vector2(x, at.y + font.get_ascent(FONT_SIZE)), run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
				run[1])
		x += font.get_string_size(run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


static func _width(font: Font, runs: Array) -> float:
	var width: float = 0.0
	for run: Array in runs:
		width += font.get_string_size(run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x if font != null else 0.0
	return width
