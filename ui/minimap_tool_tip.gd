## The minimap's hover tooltip (decomp/spec/ui-drawing.md "Minimap" hover): an NPC's name, and its "func" role
## below a divider when it has one, or a portal's target map name; centered lines in a UIToolTip.img Item/Frame2 box
## (the RE, M, 2026-10-23: as the world map's tooltip; the fill color argument is ignored),
## W = max(line widths) + 16, the first line at y = p (p = font height / 2), the divider (UI/Tooltip.img
## "WorldMap/Line", stretched) at (8, p + f + 2) and the second line at y = p + f + 5. Shown at the cursor + (20, 20).
## Assumed: Arial 12 white text, the box as tall as its last line + p, f = 12.
## A portal's tooltip is the portal-tooltip builder's (ui-drawing.md minimap "A portal" → Size): W = max(180, title
## + 20), H = 29 (the font metric + 20), the title centered with its cell at y 10 (live 2026-10-25_09-34-17).
class_name MinimapToolTip
extends Control

const FRAME_UI: String = "UIToolTip"
const FONT_SIZE: int = 12
## The client font's height f (Godot's Arial 12 reports 15; Phase 3 audit WUI-02).
const FONT_HEIGHT: int = 12
const SIDE_ROOM: int = 16
const LINE_AT_X: int = 8
const CURSOR_OFFSET := Vector2(20, 20)
const PORTAL_MIN_WIDTH: int = 180
const PORTAL_ROOM: int = 20
const PORTAL_HEIGHT: int = 29
const PORTAL_TEXT_TOP: int = 10

var lines: PackedStringArray = []
var _portal: bool = false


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


## Shows [param shown] (one or two lines) next to the cursor at [param cursor] (in the canvas, as
## [member global_position]).
func show_lines(shown: PackedStringArray, cursor: Vector2) -> void:
	lines = shown
	_portal = false
	var font: Font = Assets.ui_font(FONT_SIZE)
	var width: int = 0
	for line: String in lines:
		width = maxi(width, _width(font, line))
	var font_height: int = FONT_HEIGHT
	@warning_ignore("integer_division")
	var pad: int = font_height / 2
	var height: int = pad + font_height + pad
	if lines.size() > 1:
		height = pad + font_height + 5 + font_height + pad
	size = Vector2(width + SIDE_ROOM, height)
	global_position = (cursor + CURSOR_OFFSET).floor()
	visible = true
	_queue_repaint()


## Shows a portal's target [param title] at [param cursor] (the portal box).
func show_portal(title: String, cursor: Vector2) -> void:
	lines = PackedStringArray([title])
	_portal = true
	size = Vector2(maxi(PORTAL_MIN_WIDTH, _width(Assets.ui_font(FONT_SIZE), title) + PORTAL_ROOM), PORTAL_HEIGHT)
	global_position = (cursor + CURSOR_OFFSET).floor()
	visible = true
	_queue_repaint()


## The look as nodes on the internal canvas (made again after a change).
func _repaint() -> void:
	_repaint_queued = false
	UiNodeCanvas.clear(_canvas)
	var font: Font = Assets.ui_font(FONT_SIZE)
	if font == null or lines.is_empty():
		return
	var frame: UiLayoutData = Assets.ui_layout(FRAME_UI)
	if frame != null:
		ItemToolTip.add_frame2(_canvas, frame, Rect2(Vector2.ZERO, size))
	if _portal:
		_add_centered(font, lines[0], PORTAL_TEXT_TOP)
		return
	var font_height: int = FONT_HEIGHT
	@warning_ignore("integer_division")
	var pad: int = font_height / 2
	_add_centered(font, lines[0], pad)
	if lines.size() < 2:
		return
	var art: UiLayoutData = Assets.ui_layout("Tooltip")
	var divider: SpriteData = art.get_canvas("WorldMap/Line") if art != null else null
	if divider != null:
		UiNodeCanvas.stretched(
			_canvas,
			divider.texture,
			Rect2(LINE_AT_X, pad + font_height + 2, size.x - 2 * LINE_AT_X, divider.texture.get_height()),
		)
	_add_centered(font, lines[1], pad + font_height + 5)


func _add_centered(font: Font, text: String, top: int) -> void:
	@warning_ignore("integer_division")
	var x: int = (int(size.x) - _width(font, text)) / 2
	UiNodeCanvas.text(_canvas, font, Vector2(x, top + font.get_ascent(FONT_SIZE)), text, FONT_SIZE, Color.WHITE)


static func _width(font: Font, text: String) -> int:
	return roundi(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x) if font != null else 0
