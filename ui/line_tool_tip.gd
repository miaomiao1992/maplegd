## A one-line tooltip (CUIToolTip::ShowSingleLine; decomp/spec/ui-drawing.md "Equipment" hover rows): UIToolTip.img's
## "Item/Frame2" 9-slice, max(text width + 8, 26) × max(font height + 6, 26), the text in Arial 12 white centered in
## it. The equipment window's Beauty slots ("Light Skin") and the empty pants slot under an overall use it; the host
## shows it at the cursor + (0, 20), kept on screen.
class_name LineToolTip
extends Control

const FRAME_UI: String = "UIToolTip"
const FRAME2: String = "Item/Frame2"
const FONT_SIZE: int = 12
## The font's cell height (the GDI height the box is measured with).
const FONT_HEIGHT: int = 12
const PADDING_X: float = 8.0
const PADDING_Y: float = 6.0
const MIN_SIZE: float = 26.0

var text: String = ""
var _font: Font
var _frame: UiLayoutData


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


static func show_text(shown: String) -> LineToolTip:
	var tool_tip := LineToolTip.new()
	tool_tip.text = shown
	tool_tip._font = Assets.ui_font(FONT_SIZE)
	tool_tip._frame = Assets.ui_layout(FRAME_UI)
	var width: float = (
		tool_tip._font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x if tool_tip._font != null else 0.0
	)
	tool_tip.size = Vector2(maxf(width + PADDING_X, MIN_SIZE), maxf(FONT_HEIGHT + PADDING_Y, MIN_SIZE))
	return tool_tip


## The look as nodes on the internal canvas (made again after a change).
func _repaint() -> void:
	_repaint_queued = false
	UiNodeCanvas.clear(_canvas)
	if _frame != null:
		ItemToolTip.add_frame2(_canvas, _frame, Rect2(Vector2.ZERO, size))
	if _font == null:
		return
	var width: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var at := Vector2(floorf((size.x - width) / 2.0), floorf((size.y - FONT_HEIGHT) / 2.0))
	UiNodeCanvas.text(_canvas, _font, at + Vector2(0, _font.get_ascent(FONT_SIZE)), text, FONT_SIZE, Color.WHITE)


## Puts [param tool_tip] at [param layer]'s cursor + [param offset], kept on the screen.
static func place(tool_tip: Control, layer: Control, offset: Vector2 = ItemToolTip.CURSOR_OFFSET) -> void:
	var at: Vector2 = layer.get_local_mouse_position() + offset
	at.x = maxf(minf(at.x, layer.size.x - tool_tip.size.x), 0.0)
	at.y = maxf(minf(at.y, layer.size.y - tool_tip.size.y), 0.0)
	tool_tip.position = at.floor()
