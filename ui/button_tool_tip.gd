## A button's help tooltip (decomp/spec/ui.md 24a; String/ToolTipHelp.img Title / Desc, or a layout's ToolTip key):
## shown the moment the mouse enters the enabled button, hidden on leaving or pressing it, anchored at the button's
## top-right corner (clamped to the screen); UIToolTip.img "Item/Frame2" 9-slice, 270 wide (or the title's width + 16).
## The description is Arial 12 white rich text at x 10, wrapping at 245 px, from y 10 (from below the title when there
## is one); the title is Arial 14 white, centered at y 10. Height: 14 + the description's, or 22 + title + description.
class_name ButtonToolTip
extends Control

const FRAME_UI: String = "UIToolTip"
const WIDTH: int = 270
## Wraps at 245 px: DialogText splits a long run 10 px short of its width (the dialog's slack).
const WRAP: int = 245 + DialogText.SPLIT_SLACK
const TEXT_AT := Vector2(10, 10)
const TITLE_SIZE: int = 14
const TITLE_ROOM: int = 16

var title: String = ""
var _pieces: Array = []
var _title_height: int = 0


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


## Gives [param button] the tooltip [param description] (and [param tool_title]) shown in [param layer].
static func attach(button: BaseButton, description: String, layer: Callable, tool_title: String = "") -> void:
	var holder: Array = [null]
	var hide_tip: Callable = func() -> void:
		if holder[0] != null and is_instance_valid(holder[0]):
			(holder[0] as Node).queue_free()
		holder[0] = null
	button.mouse_entered.connect(
		func() -> void:
			var parent: Control = layer.call()
			if button.disabled or parent == null:
				return
			hide_tip.call()
			var tip := ButtonToolTip.new()
			tip.set_text(description, tool_title)
			parent.add_child(tip)
			var corner: Vector2 = button.get_global_rect().position + Vector2(button.size.x, 0)
			var at: Vector2 = parent.get_global_transform().affine_inverse() * corner
			at.x = clampf(at.x, 0.0, maxf(parent.size.x - tip.size.x, 0.0))
			at.y = clampf(at.y, 0.0, maxf(parent.size.y - tip.size.y, 0.0))
			tip.position = at.floor()
			holder[0] = tip,
	)
	button.mouse_exited.connect(hide_tip)
	button.button_down.connect(hide_tip)
	button.tree_exiting.connect(hide_tip)


func set_text(description: String, tool_title: String = "") -> void:
	title = tool_title
	var colors: Array = DialogText.COLORS.duplicate()
	colors[0] = Color.WHITE
	var laid: Dictionary = DialogText.layout(description, WRAP, 0, DialogText.DEFAULT_COLOR, { "colors": colors })
	_pieces = laid["pieces"]
	var width: int = WIDTH
	var height: int = 14 + int(laid["height"])
	if not title.is_empty():
		var font: Font = Assets.ui_font(TITLE_SIZE)
		width = maxi(
			WIDTH,
			roundi(font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x) + TITLE_ROOM,
		)
		_title_height = roundi(font.get_height(TITLE_SIZE))
		height = 22 + _title_height + int(laid["height"])
	size = Vector2(width, height)
	_queue_repaint()


## The look as nodes on the internal canvas (made again after a change).
func _repaint() -> void:
	_repaint_queued = false
	UiNodeCanvas.clear(_canvas)
	var frame: UiLayoutData = Assets.ui_layout(FRAME_UI)
	if frame != null:
		ItemToolTip.add_frame2(_canvas, frame, Rect2(Vector2.ZERO, size))
	var top: float = TEXT_AT.y
	if not title.is_empty():
		var title_font: Font = Assets.ui_font(TITLE_SIZE)
		var title_width: float = title_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
		UiNodeCanvas.text(
			_canvas,
			title_font,
			Vector2(floorf((size.x - title_width) / 2.0), top + title_font.get_ascent(TITLE_SIZE)),
			title,
			TITLE_SIZE,
			Color.WHITE,
		)
		top += _title_height + 8
	var font: Font = Assets.ui_font(DialogText.FONT_SIZE)
	var bold: Font = Assets.ui_font(DialogText.FONT_SIZE, true)
	for piece: DialogText.Piece in _pieces:
		var at := Vector2(piece.rect.position) + Vector2(TEXT_AT.x, top)
		if piece.kind == DialogText.Kind.TEXT:
			var piece_font: Font = bold if piece.bold else font
			UiNodeCanvas.text(
				_canvas,
				piece_font,
				at + Vector2(0, piece_font.get_ascent(DialogText.FONT_SIZE)),
				piece.text,
				DialogText.FONT_SIZE,
				piece.color,
			)
		elif piece.kind == DialogText.Kind.IMAGE:
			UiNodeCanvas.texture(_canvas, piece.texture, at)
