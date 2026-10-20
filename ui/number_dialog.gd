## The number-input dialog (decomp/spec/ui.md 7-8, CUtilDlgEx type 3: default, minimum, maximum, at most
## [constant MAX_DIGITS] digits), used for drop counts and meso drops. Its scene (res://ui/<client>/NumberDialog.tscn,
## made by [method build_extras]) holds the frame's three pieces, a prompt line to copy per wrapped line, the number
## field and the OK / Cancel buttons (under the bottom piece, so they follow it). It is modal and centered by its
## host: Enter or OK confirms, Esc or Cancel closes it.
## Measured on live CW screenshots (2026-10-20, UI at 2×): UI/PopupWindow.img "Notice2" (its "t", then "c"
## stretched to 2 + 18 px per prompt line, then "s", which holds the input box); the prompt in GDI Arial 12 white
## from (18, 22), 18 px a line; the number in Arial 12 black at "s" + (21, 6), starting selected (white on
## (0, 0, 127)) so typing replaces it, with a 1 px ascent-tall caret at the pen; Basic's BtOK2 / BtCancel2 at
## "s" + (162, 48) / (211, 48). Assumed: the wrap width (between 208 and 223 px; 216 used), out-of-range numbers
## clamped on OK, and the caret's 500 ms blink.
class_name NumberDialog
extends Control

signal confirmed(value: int)
signal canceled

const UI_NAME: String = "NumberDialog"
const POPUP_UI: String = "PopupWindow"
const FRAME: String = "Notice2"
const BASIC_UI: String = "Basic"
const TOP: NodePath = ^"Top"
const CENTER: NodePath = ^"Center"
const BOTTOM: NodePath = ^"Bottom"
const PROMPT: NodePath = ^"Prompt"
const PROMPT_LINE: NodePath = ^"Prompt/Line"
const FIELD: NodePath = ^"Bottom/Field"
const OK: NodePath = ^"Bottom/OK"
const CANCEL: NodePath = ^"Bottom/Cancel"
const OK_BUTTON: String = "BtOK2"
const CANCEL_BUTTON: String = "BtCancel2"
const MAX_DIGITS: int = 10
const FONT_SIZE: int = 12
const PROMPT_AT := Vector2(18, 22)
const LINE_HEIGHT: int = 18
const WRAP_WIDTH: int = 216
## The center piece is this much taller than the lines it holds.
const CENTER_EXTRA: int = 2
const FIELD_AT := Vector2(21, 6)
const FIELD_WIDTH: float = 223.0
const OK_AT := Vector2(162, 48)
const CANCEL_AT := Vector2(211, 48)
const TEXT_COLOR := Color.BLACK
const SELECTION_COLOR := Color8(0, 0, 127)
const SELECTED_TEXT_COLOR := Color.WHITE
const CARET_BLINK_MS: int = 500

var minimum: int = 0
var maximum: int = 0

var _text: String = ""
var _selected: bool = true
var _blink_ms: float = 0.0


## A dialog asking [param prompt], starting at [param default] and kept within [param low] .. [param high].
static func ask(prompt: String, default: int, low: int, high: int) -> NumberDialog:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, UI_NAME)
	var dialog: NumberDialog
	if ResourceLoader.exists(path):
		dialog = load(path).instantiate() as NumberDialog
	else:
		dialog = NumberDialog.new()
		dialog.build_extras()
	dialog.minimum = low
	dialog.maximum = high
	dialog._text = str(clampi(default, low, high))
	dialog._set_prompt(prompt)
	return dialog


## Adds the dialog's nodes, so its scene holds them: the frame's top, center and bottom pieces (the field and the
## buttons under the bottom one) and one prompt line.
func build_extras() -> void:
	var popup: UiLayoutData = Assets.ui_layout(POPUP_UI)
	var basic: UiLayoutData = Assets.ui_layout(BASIC_UI)
	if popup == null or basic == null:
		return
	var y: float = 0.0
	for entry: Array in [[TOP, "t"], [CENTER, "c"], [BOTTOM, "s"]]:
		var rect: TextureRect = UiSceneBuilder.make_canvas(popup, "%s/%s" % [FRAME, entry[1]])
		rect.name = String(entry[0])
		rect.position = Vector2(0.0, y)
		add_child(rect)
		y += rect.size.y
	size = Vector2(get_node(TOP).size.x, y)
	var prompt := Control.new()
	prompt.name = String(PROMPT)
	prompt.position = PROMPT_AT
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prompt)
	var line := UiText.new()
	line.name = "Line"
	line.font = Assets.ui_font(FONT_SIZE)
	line.font_size = FONT_SIZE
	line.size = Vector2(WRAP_WIDTH, LINE_HEIGHT)
	prompt.add_child(line)
	var bottom: Control = get_node(BOTTOM)
	var field := Control.new()
	field.name = "Field"
	field.position = FIELD_AT
	field.size = Vector2(FIELD_WIDTH, FONT_SIZE)
	field.clip_contents = true
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(field)
	for entry: Array in [["OK", OK_BUTTON, OK_AT], ["Cancel", CANCEL_BUTTON, CANCEL_AT]]:
		var button: TextureButton = UiSceneBuilder.make_state_button(basic, entry[1])
		button.name = entry[0]
		button.position = entry[2]
		bottom.add_child(button)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	get_node(FIELD).draw.connect(_draw_field)
	(get_node(OK) as TextureButton).pressed.connect(_confirm)
	(get_node(CANCEL) as TextureButton).pressed.connect(_cancel)


## Shows [param prompt] wrapped into lines (copies of the prompt line), sizing the center piece to them.
func _set_prompt(prompt: String) -> void:
	var template: UiText = get_node(PROMPT_LINE)
	var lines: PackedStringArray = _wrap(prompt, template.font)
	template.text = lines[0]
	for index: int in range(1, lines.size()):
		var line: UiText = template.duplicate()
		line.name = "Line%d" % (index + 1)
		line.text = lines[index]
		line.position = template.position + Vector2(0.0, LINE_HEIGHT * index)
		get_node(PROMPT).add_child(line)
	var center: Control = get_node(CENTER)
	center.size.y = LINE_HEIGHT * lines.size() + CENTER_EXTRA
	var bottom: Control = get_node(BOTTOM)
	bottom.position.y = center.position.y + center.size.y
	size.y = bottom.position.y + bottom.size.y


## Breaks [param prompt] at spaces so each line is at most [constant WRAP_WIDTH] wide.
static func _wrap(prompt: String, font: Font) -> PackedStringArray:
	var lines := PackedStringArray()
	var line: String = ""
	for word: String in prompt.split(" "):
		var candidate: String = word if line.is_empty() else line + " " + word
		var too_wide: bool = font != null and \
				font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > WRAP_WIDTH
		if not line.is_empty() and too_wide:
			lines.append(line)
			line = word
		else:
			line = candidate
	lines.append(line)
	return lines


func _process(delta: float) -> void:
	_blink_ms += delta * 1000.0
	(get_node(FIELD) as CanvasItem).queue_redraw()


func _draw_field() -> void:
	var field: Control = get_node(FIELD)
	var font: Font = (get_node(PROMPT_LINE) as UiText).font
	if font == null:
		return
	var width: float = font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var ascent: float = font.get_ascent(FONT_SIZE)
	if _selected and not _text.is_empty():
		field.draw_rect(Rect2(0.0, 0.0, width, ascent), SELECTION_COLOR)
	field.draw_string(font, Vector2(0.0, ascent), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
			SELECTED_TEXT_COLOR if _selected else TEXT_COLOR)
	if int(_blink_ms / CARET_BLINK_MS) % 2 == 0:
		field.draw_rect(Rect2(width, 0.0, 1.0, ascent), TEXT_COLOR)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	get_viewport().set_input_as_handled()
	_blink_ms = 0.0
	match key.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if not key.echo:
				_confirm()
			return
		KEY_ESCAPE:
			_cancel()
			return
		KEY_BACKSPACE:
			_text = "" if _selected else _text.left(-1)
			_selected = false
			return
	if key.unicode >= 48 and key.unicode <= 57:
		if _selected:
			_text = ""
			_selected = false
		if _text.length() < MAX_DIGITS:
			_text += char(key.unicode)


func _confirm() -> void:
	var value: int = clampi(int(_text) if _text.is_valid_int() else minimum, minimum, maximum)
	confirmed.emit(value)
	queue_free()


func _cancel() -> void:
	canceled.emit()
	queue_free()
