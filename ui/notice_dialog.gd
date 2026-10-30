## A notice popup with an OK button (CUtilDlg style 1000, decomp/spec/ui-drawing.md "Notices and yes/no popups"),
## e.g. the number dialog's "Only numbers are allowed.", or a yes / no question (style 1001, OK and Cancel). Its scene
## (res://ui/<client>/NoticeDialog.tscn, made by [method build_extras]) holds UI/PopupWindow.img "Notice1" (its "t",
## "c" tiled from y 21 and "s" at the bottom), a text line to copy per line and the OK and Cancel buttons (Cancel
## shown only for a question). The host centers it; Enter or OK closes it (Yes), Esc or Cancel too (No). Assumed: a
## question's Enter answers Yes.
## From the spec: 266 wide, h = 55 + 41 + 20·⌊14·lines / 20⌋; the text in Arial 11 white, each line centered on
## x 133, 14 px apart, the first at y 21 + (h − 76 − 14·lines) / 2; wrapped at 200 px (M) and at the text's line
## breaks; OK (PopupWindow "BtOK") at (w − 55, h − 30). Assumed: centering rounds down.
class_name NoticeDialog
extends Control

signal closed
## A question closed: [param yes] when OK (or Enter) closed it.
signal answered(yes: bool)

const UI_NAME: String = "NoticeDialog"
const POPUP_UI: String = "PopupWindow"
const FRAME: String = "Notice1"
const OK_BUTTON: String = "BtOK"
const CANCEL_BUTTON: String = "BtCancel"
const TOP: NodePath = ^"Top"
const CENTER: NodePath = ^"Center"
const BOTTOM: NodePath = ^"Bottom"
const TEXT_LINE: NodePath = ^"Text/Line"
const OK: NodePath = ^"OK"
const CANCEL: NodePath = ^"Cancel"
const FONT_SIZE: int = 11
const LINE_HEIGHT: int = 14
const WRAP_WIDTH: int = 200
const TEXT_CENTER: int = 133
const BOTTOM_HEIGHT: int = 55
const TOP_HEIGHT: int = 21
const OK_FROM_CORNER := Vector2(55, 30)
## A question's OK and Cancel, from the bottom-right corner.
const YES_FROM_CORNER := Vector2(104, 30)
const NO_FROM_CORNER := Vector2(55, 30)

var _question: bool = false


## A notice showing [param text].
static func show_text(text: String) -> NoticeDialog:
	var dialog := UiSceneBuilder.instantiate(UI_NAME) as NoticeDialog
	if dialog == null:
		dialog = NoticeDialog.new()
		dialog.build_extras()
	dialog.lay_out_text(text)
	return dialog


## A yes / no question showing [param text]; [signal answered] tells the choice.
static func ask_yes_no(text: String) -> NoticeDialog:
	var dialog: NoticeDialog = show_text(text)
	dialog.make_question()
	return dialog


## Adds the dialog's nodes, so its scene holds them: the frame's three pieces, one text line and the OK and Cancel
## buttons.
func build_extras() -> void:
	var popup: UiLayoutData = Assets.ui_layout(POPUP_UI)
	if popup == null:
		return
	for entry: Array in [[TOP, "t"], [CENTER, "c"], [BOTTOM, "s"]]:
		var rect: TiledTextureRect = UiSceneBuilder.make_tiled_canvas(popup, "%s/%s" % [FRAME, entry[1]])
		rect.name = String(entry[0])
		add_child(rect)
	(get_node(CENTER) as Control).position.y = TOP_HEIGHT
	size.x = (get_node(TOP) as Control).size.x
	var text := Control.new()
	text.name = "Text"
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(text)
	var line := UiText.new()
	line.name = "Line"
	line.font = Assets.ui_font(FONT_SIZE)
	line.font_size = FONT_SIZE
	line.size = Vector2(WRAP_WIDTH, LINE_HEIGHT)
	text.add_child(line)
	var ok: TextureButton = UiSceneBuilder.make_state_button(popup, OK_BUTTON)
	ok.name = String(OK)
	add_child(ok)
	var cancel: TextureButton = UiSceneBuilder.make_state_button(popup, CANCEL_BUTTON)
	cancel.name = String(CANCEL)
	cancel.visible = false
	add_child(cancel)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	(get_node(OK) as TextureButton).pressed.connect(_close.bind(true))
	var cancel: TextureButton = get_node_or_null(CANCEL)
	if cancel != null:
		cancel.pressed.connect(_close.bind(false))


## A held Enter answers the popup once the client's key repeat runs ([constant KeyRouter.REPEAT_DELAY_MS] after the
## press): holding Enter through "Are you sure you want to sell it?" shows it for about a tick (the user, live
## 2026-10-29), but a short press that closed one notice leaves the next open (the user, 2026-10-30).
func _process(_delta: float) -> void:
	if answers_held_enter(self):
		_close(true)


## Whether Enter is held and has been past the repeat delay (from [member ScreenScalerNode.enter_down_ms]).
static func answers_held_enter(node: Node) -> bool:
	if not (Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER)):
		return false
	var scaler: ScreenScalerNode = ScreenScalerNode.of(node)
	return scaler != null and Time.get_ticks_msec() - scaler.enter_down_ms >= KeyRouter.REPEAT_DELAY_MS


## Lays [param text] out: its lines (broken at its line breaks and at [constant WRAP_WIDTH]), the window's height,
## the frame and the OK button.
func lay_out_text(text: String) -> void:
	var template: UiText = get_node(TEXT_LINE)
	var lines := PackedStringArray()
	for paragraph: String in text.replace("\r\n", "\n").split("\n"):
		lines.append_array(_wrap(paragraph.strip_edges(), template.font))
	@warning_ignore("integer_division")
	var height: int = BOTTOM_HEIGHT + 41 + 20 * (LINE_HEIGHT * lines.size() / 20)
	size.y = height
	var center: Control = get_node(CENTER)
	center.size.y = height - BOTTOM_HEIGHT - TOP_HEIGHT
	(get_node(BOTTOM) as Control).position.y = height - BOTTOM_HEIGHT
	_set_buttons()
	@warning_ignore("integer_division")
	var top: int = TOP_HEIGHT + (height - 76 - LINE_HEIGHT * lines.size()) / 2
	for index: int in lines.size():
		var line: UiText = template if index == 0 else template.duplicate()
		line.text = lines[index]
		var width: float = (
			template.font.get_string_size(lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
			if template.font != null
			else 0.0
		)
		line.position = Vector2(TEXT_CENTER - floorf(width / 2.0), top + LINE_HEIGHT * index)
		if index > 0:
			line.name = "Line%d" % (index + 1)
			template.get_parent().add_child(line)


## Turns the notice into a yes / no question: OK and Cancel.
func make_question() -> void:
	_question = true
	_set_buttons()


## Places OK (and, for a question, Cancel) from the bottom-right corner.
func _set_buttons() -> void:
	var corner := Vector2(size.x, size.y)
	(get_node(OK) as Control).position = corner - (YES_FROM_CORNER if _question else OK_FROM_CORNER)
	var cancel: Control = get_node_or_null(CANCEL)
	if cancel != null:
		cancel.visible = _question
		cancel.position = corner - NO_FROM_CORNER


## Breaks [param text] at spaces so each line is at most [constant WRAP_WIDTH] wide; a broken line ends with its space.
static func _wrap(text: String, font: Font) -> PackedStringArray:
	var lines := PackedStringArray()
	var line: String = ""
	for word: String in text.split(" "):
		var candidate: String = word if line.is_empty() else line + " " + word
		var too_wide: bool = (
			font != null and font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > WRAP_WIDTH
		)
		if not line.is_empty() and too_wide:
			# A broken line keeps its space, which counts in its centering (live 2026-10-25_20-46-32; M).
			lines.append(line + " ")
			line = word
		else:
			line = candidate
	lines.append(line)
	return lines


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	get_viewport().set_input_as_handled()
	if not key.echo and key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		_close(key.keycode != KEY_ESCAPE)


func _close(yes: bool) -> void:
	if _question:
		answered.emit(yes)
	closed.emit()
	queue_free()
