## The number-input dialog (decomp/spec/ui.md 7-8, CUtilDlgEx type 3: default, minimum, maximum, at most
## [constant MAX_DIGITS] digits), used for drop counts and meso drops. It is modal and centered on the screen: Enter
## or OK confirms, Esc or Cancel closes it.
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

const POPUP_UI: String = "PopupWindow"
const FRAME: String = "Notice2"
const BASIC_UI: String = "Basic"
const OK_BUTTON: String = "BtOK2"
const CANCEL_BUTTON: String = "BtCancel2"
const MAX_DIGITS: int = 10
const FONT_SIZE: int = 12
const PROMPT_AT := Vector2(18, 22)
const LINE_HEIGHT: int = 18
const WRAP_WIDTH: int = 216
## The center piece is this much taller than the lines it holds.
const CENTER_EXTRA: int = 2
const INPUT_AT := Vector2(21, 6)
const INPUT_WIDTH: float = 223.0
const OK_AT := Vector2(162, 48)
const CANCEL_AT := Vector2(211, 48)
const PROMPT_COLOR := Color.WHITE
const TEXT_COLOR := Color.BLACK
const SELECTION_COLOR := Color8(0, 0, 127)
const SELECTED_TEXT_COLOR := Color.WHITE
const CARET_BLINK_MS: int = 500

var minimum: int = 0
var maximum: int = 0

var _text: String = ""
var _selected: bool = true
var _font: Font
var _input_top: float = 0.0
var _field := Control.new()
var _blink_ms: float = 0.0


## A dialog asking [param prompt], starting at [param default] and kept within [param low] .. [param high].
static func ask(prompt: String, default: int, low: int, high: int) -> NumberDialog:
	var dialog := NumberDialog.new()
	dialog.minimum = low
	dialog.maximum = high
	dialog._text = str(clampi(default, low, high))
	dialog._build(prompt)
	return dialog


func _build(prompt: String) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = Assets.ui_font(FONT_SIZE)
	if _font == null:
		_font = ThemeDB.fallback_font
	var popup: UiLayoutData = Assets.ui_layout(POPUP_UI)
	var lines: PackedStringArray = _wrap(prompt)
	var y: float = 0.0
	for piece: String in ["t", "c", "s"]:
		var sprite: SpriteData = popup.get_canvas("%s/%s" % [FRAME, piece]) if popup != null else null
		if sprite == null:
			continue
		var rect := TextureRect.new()
		rect.texture = sprite.texture
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.position = Vector2(0.0, y)
		var height: float = sprite.texture.get_height()
		if piece == "c":
			height = LINE_HEIGHT * lines.size() + CENTER_EXTRA
		rect.size = Vector2(sprite.texture.get_width(), height)
		add_child(rect)
		if piece == "s":
			_input_top = y
		y += height
		size = Vector2(sprite.texture.get_width(), y)
	for index: int in lines.size():
		var line := UiText.new()
		line.font = _font
		line.font_size = FONT_SIZE
		line.color = PROMPT_COLOR
		line.text = lines[index]
		line.position = PROMPT_AT + Vector2(0.0, LINE_HEIGHT * index)
		add_child(line)
	_field.position = Vector2(INPUT_AT.x, _input_top + INPUT_AT.y)
	_field.size = Vector2(INPUT_WIDTH, FONT_SIZE)
	_field.clip_contents = true
	_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field.draw.connect(_draw_input)
	add_child(_field)
	var basic: UiLayoutData = Assets.ui_layout(BASIC_UI)
	if basic != null:
		_add_button(basic, OK_BUTTON, OK_AT, _confirm)
		_add_button(basic, CANCEL_BUTTON, CANCEL_AT, _cancel)


func _add_button(basic: UiLayoutData, button_name: String, at: Vector2, action: Callable) -> void:
	var button := TextureButton.new()
	for entry: Array in [["normal", "texture_normal"], ["pressed", "texture_pressed"],
			["mouseOver", "texture_hover"], ["disabled", "texture_disabled"]]:
		var look: SpriteAnimationData = basic.get_animation("%s/%s" % [button_name, entry[0]])
		if look != null and not look.frames.is_empty():
			button.set(entry[1], look.frames[0].texture)
	button.position = Vector2(at.x, _input_top + at.y)
	button.pressed.connect(action)
	add_child(button)


## Breaks [param prompt] at spaces so each line is at most [constant WRAP_WIDTH] wide.
func _wrap(prompt: String) -> PackedStringArray:
	var lines := PackedStringArray()
	var line: String = ""
	for word: String in prompt.split(" "):
		var candidate: String = word if line.is_empty() else line + " " + word
		if not line.is_empty() and _font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x \
				> WRAP_WIDTH:
			lines.append(line)
			line = word
		else:
			line = candidate
	lines.append(line)
	return lines


func _process(delta: float) -> void:
	_blink_ms += delta * 1000.0
	_field.queue_redraw()


func _draw_input() -> void:
	var width: float = _font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var ascent: float = _font.get_ascent(FONT_SIZE)
	if _selected and not _text.is_empty():
		_field.draw_rect(Rect2(0.0, 0.0, width, ascent), SELECTION_COLOR)
	_field.draw_string(_font, Vector2(0.0, ascent), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
			SELECTED_TEXT_COLOR if _selected else TEXT_COLOR)
	if int(_blink_ms / CARET_BLINK_MS) % 2 == 0:
		_field.draw_rect(Rect2(width, 0.0, 1.0, ascent), TEXT_COLOR)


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
