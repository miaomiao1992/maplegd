## A one-line tooltip (CUIToolTip::ShowSingleLine; decomp/spec/ui-drawing.md "Equipment" hover rows): UIToolTip.img's
## "Item/Frame2" 9-slice, max(text width + 8, 26) × max(font height + 6, 26), the text in Arial 12 white centered in
## it. The equipment window's Beauty slots ("Light Skin") and the empty pants slot under an overall use it; the host
## shows it at the cursor + (0, 20), kept on screen.
class_name LineToolTip
extends NodeCanvasControl

const FRAME_UI: String = "UIToolTip"
const FONT_SIZE: int = 12
## The font's cell height (the GDI height the box is measured with).
const FONT_HEIGHT: int = 12
const PADDING_X: float = 8.0
const PADDING_Y: float = 6.0
const MIN_SIZE: float = 26.0

var text: String = ""
var _font: Font
var _frame: UiLayoutData


func _init() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func show_text(shown: String) -> LineToolTip:
	var tool_tip := LineToolTip.new()
	tool_tip.set_up(shown)
	return tool_tip


## Shows [param shown], sized to it.
func set_up(shown: String) -> void:
	text = shown
	_font = Assets.ui_font(FONT_SIZE)
	_frame = Assets.ui_layout(FRAME_UI)
	var width: float = (
		_font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x if _font != null else 0.0
	)
	size = Vector2(maxf(width + PADDING_X, MIN_SIZE), maxf(FONT_HEIGHT + PADDING_Y, MIN_SIZE))


## The look as nodes on the internal canvas (made again after a change).
func _repaint() -> void:
	UiNodeCanvas.clear(_canvas)
	if _frame != null:
		ItemToolTip.add_frame2(_canvas, _frame, Rect2(Vector2.ZERO, size))
	if _font == null:
		return
	var width: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var at := Vector2(floorf((size.x - width) / 2.0), floorf((size.y - FONT_HEIGHT) / 2.0))
	UiNodeCanvas.text(_canvas, _font, at + Vector2(0, _font.get_ascent(FONT_SIZE)), text, FONT_SIZE, Color.WHITE)


## Moves top-level [param tool_tip] (placed by its global position) back inside the window, in its canvas's
## coordinates (the HUD's layer is scaled, so the window's pixels aren't its units; the user, 2026-10-29: the EXP box
## ran off the right edge).
static func keep_on_screen(tool_tip: Control) -> void:
	if not tool_tip.is_inside_tree():
		return
	var screen: Rect2 = tool_tip.get_canvas_transform().affine_inverse() * tool_tip.get_viewport_rect()
	var box: Vector2 = tool_tip.size * tool_tip.scale
	var at: Vector2 = tool_tip.global_position
	at.x = maxf(minf(at.x, screen.end.x - box.x), screen.position.x)
	at.y = maxf(minf(at.y, screen.end.y - box.y), screen.position.y)
	tool_tip.global_position = at.floor()


## Puts [param tool_tip] at [param layer]'s cursor + [param offset], kept on the screen.
static func place(tool_tip: Control, layer: Control, offset: Vector2 = ItemToolTip.CURSOR_OFFSET) -> void:
	var at: Vector2 = layer.get_local_mouse_position() + offset
	at.x = maxf(minf(at.x, layer.size.x - tool_tip.size.x), 0.0)
	at.y = maxf(minf(at.y, layer.size.y - tool_tip.size.y), 0.0)
	tool_tip.position = at.floor()
