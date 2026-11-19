## The client's plain text tooltip (decomp/spec/ui-windows.md buddy list "Tooltip box"; CUIToolTip::ShowTextBox):
## Arial 12 white lines ("#…#" in the tooltip highlight #FF9900, live) in UIToolTip.img's Item/Frame2 box at the
## cursor + (20, 20). A text with line breaks ("\n") starts at (11, 14), 16 px a line, in a box as wide as its
## longest line + 17 and as tall as its text + 22 (the last line counting the font's 15); a single line is centered
## in a box of its width + 20 by the font's height + 6. Used by the buddy list's rows and headers.
## [method show_box] is the text box with another margin m at a fixed point, one line or more: text at (m + 5, m + 8),
## W = longest line + 2m + 5, H = text height + 2m + 10 (the Options window's tooltips use m 0; ui-windows.md 73d).
class_name TextToolTip
extends NodeCanvasControl

const FRAME_UI: String = "UIToolTip"
const FONT_SIZE: int = 12
const HIGHLIGHT := UiColors.HIGHLIGHT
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


func _init() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	z_index = 100
	visible = false


## A mouse event's "global_position" as the canvas point of [param control]'s layer. The event's point is in the
## window's pixels; inside the HUD, a layer drawn at the UI scale, the same number is a point twice as far out.
static func get_cursor(control: Control, event_position: Vector2) -> Vector2:
	return control.get_canvas_transform().affine_inverse() * event_position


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
	_place(cursor, CURSOR_OFFSET)
	visible = true
	queue_repaint()


## Shows [param text] wrapped into lines at most [param width] px wide, as [method show_text] (the party tab's
## pick-up tooltip, CUIToolTip::ShowTextBox with a width).
func show_wrapped(text: String, cursor: Vector2, width: float) -> void:
	var lines: PackedStringArray = []
	for runs: Array in UiRichText.wrap(text, Color.WHITE, Assets.ui_font(FONT_SIZE), FONT_SIZE, width):
		var line: String = ""
		for run: Array in runs:
			line += str(run[0])
		lines.append(line)
	show_text("\n".join(lines), cursor)


## The one-line name box (the NPC dialog's icon names; ui-drawing.md "NPC dialog scrolling, icon names, codes"):
## [param text] in a box its width + 8 by the font's height + 6 (at least 26 wide) at [param cursor] + (20, 20).
func show_name(text: String, cursor: Vector2, offset: Vector2 = CURSOR_OFFSET) -> void:
	_set_lines(text)
	var font: Font = Assets.ui_font(FONT_SIZE)
	var font_height: float = font.get_height(FONT_SIZE) if font != null else 15.0
	_single = true
	size = Vector2(maxf(_get_width(font) + NAME_WIDTH_ROOM, NAME_MIN_WIDTH), font_height + SINGLE_HEIGHT_ROOM)
	_place(cursor, offset)
	visible = true
	queue_repaint()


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
	_place(at, Vector2.ZERO)
	visible = true
	queue_repaint()


## Puts the box at [param at] + [param offset] (canvas coordinates). Being top-level, it skips its parents' scale, so
## it takes it back: inside the Cash Shop's view, drawn at 3x, it would come out a third of its size.
func _place(at: Vector2, offset: Vector2) -> void:
	var parent := get_parent() as CanvasItem
	scale = parent.get_global_transform().get_scale() if parent != null else Vector2.ONE
	global_position = (at + offset * scale).floor()
	LineToolTip.keep_on_screen(self)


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
