## The chat target dropdown (decomp/spec/ui-drawing.md "Chat target dropdown"): a modal 82 × 82 list straight above the
## target button, from UI/StatusBar.img's "chat/targetSelect" head (82 × 5), four bodies (82 × 18) and tail (82 × 5),
## the entries "/To All(/s)", "/To Buddy(/b)", "/To Group(/gr)", "/To Party(/p)" (SP 5953-5956) in Arial 12 white at
## (4, 9 + 18i), no hover highlight, all always shown. A left press in row i (y 5 + 18i, 18 tall) picks that target;
## a press outside, Esc or Enter closes it unchanged.
class_name ChatTargetMenu
extends Control

## Target [param target] (0 All, 1 Buddy, 2 Group, 3 Party) was picked.
signal chosen(target: int)

const PIECES: String = "chat/targetSelect/%s"
const ENTRIES: Array[String] = ["/To All(/s)", "/To Buddy(/b)", "/To Group(/gr)", "/To Party(/p)"]
const HEAD_HEIGHT: float = 5.0
const ROW_HEIGHT: float = 18.0
const WIDTH: float = 82.0
const TEXT_AT := Vector2(4, 9)
const FONT_SIZE: int = 12

var layout: UiLayoutData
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
	size = Vector2(WIDTH, HEAD_HEIGHT * 2.0 + ROW_HEIGHT * ENTRIES.size())
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_font = Assets.ui_font(FONT_SIZE)


## The look as nodes on the internal canvas (made again after a change).
func _repaint() -> void:
	_repaint_queued = false
	UiNodeCanvas.clear(_canvas)
	if layout == null:
		return
	var head: SpriteData = layout.get_canvas(PIECES % "head")
	var body: SpriteData = layout.get_canvas(PIECES % "body")
	var tail: SpriteData = layout.get_canvas(PIECES % "tail")
	if head != null:
		UiNodeCanvas.texture(_canvas, head.texture, Vector2.ZERO)
	for index: int in ENTRIES.size():
		if body != null:
			UiNodeCanvas.texture(_canvas, body.texture, Vector2(0, HEAD_HEIGHT + ROW_HEIGHT * index))
		if _font != null:
			UiNodeCanvas.text(
				_canvas,
				_font,
				TEXT_AT + Vector2(0, ROW_HEIGHT * index + _font.get_ascent(FONT_SIZE)),
				ENTRIES[index],
				FONT_SIZE,
				Color.WHITE,
			)
	if tail != null:
		UiNodeCanvas.texture(_canvas, tail.texture, Vector2(0, HEAD_HEIGHT + ROW_HEIGHT * ENTRIES.size()))


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var key := event as InputEventKey
	if key != null and key.pressed:
		if key.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
			visible = false
		get_viewport().set_input_as_handled()
		return
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	get_viewport().set_input_as_handled()
	visible = false
	if button.button_index != MOUSE_BUTTON_LEFT:
		return
	var at: Vector2 = get_local_mouse_position()
	var row: int = floori((at.y - HEAD_HEIGHT) / ROW_HEIGHT)
	if at.x >= 0.0 and at.x < WIDTH and row >= 0 and row < ENTRIES.size():
		chosen.emit(row)
