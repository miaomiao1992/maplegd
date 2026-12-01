## The number-input dialog (decomp/spec/ui.md 7-8, CUtilDlgEx type 3: default, minimum, maximum, at most
## [constant MAX_DIGITS] digits), used for drop counts and meso drops. Its scene (res://ui/<client>/NumberDialog.tscn,
## made by [method build_extras]) holds the frame's three pieces, a prompt line to copy per wrapped line, the number
## field and the OK / Cancel buttons (under the bottom piece, so they follow it). It is modal and centered by its
## host: Enter or OK confirms, Esc or Cancel closes it.
## Measured on live CW screenshots (2026-10-20, UI at 2×) and confirmed by decomp/spec/ui-drawing.md ("The number
## dialog"): UI/PopupWindow.img "Notice2" (its "t", then "c" tiled from y 21 over 2 + 18 px per prompt line, then
## "s", which holds the input box); the prompt in Arial 12 white from (18, 22), 18 px a line, a broken line at most
## 222 px and the last at most 232; the number in Arial 12 black at "s" + (21, 6), starting selected (white on
## (0, 0, 127)) so typing replaces it, with a 1 px ascent-tall caret at the pen; PopupWindow's BtOK / BtCancel (the
## same pixels as Basic's BtOK2 / BtCancel2) at "s" + (162, 48) / (211, 48). OK checks the number (EndDialogValidated:
## digits only, within the range, long enough) and on failure asks for a notice and stays open; nothing is clamped,
## and an empty box counts as 0. The caret blinks 300 ms on, 300 off; typing deletes the selection first.
class_name NumberDialog
extends Control

signal confirmed(value: int)
signal canceled
## OK found the number wrong: the host shows [param text] in a [NoticeDialog] and the dialog stays open.
signal notice_wanted(text: String)

const UI_NAME: String = "NumberDialog"
const POPUP_UI: String = "PopupWindow"
const FRAME: String = "Notice2"
const TOP: NodePath = ^"Top"
const CENTER: NodePath = ^"Center"
const BOTTOM: NodePath = ^"Bottom"
const PROMPT: NodePath = ^"Prompt"
const PROMPT_LINE: NodePath = ^"Prompt/Line"
const FIELD: NodePath = ^"Bottom/Field"
const OK: NodePath = ^"Bottom/OK"
const CANCEL: NodePath = ^"Bottom/Cancel"
const OK_BUTTON: String = "BtOK"
const CANCEL_BUTTON: String = "BtCancel"
const MAX_DIGITS: int = 10
## The 64-bit dialog's digit limit (storage mesos; npcs.md "Storage").
const LONG_DIGITS: int = 12
const FONT_SIZE: int = 12
const PROMPT_AT := Vector2(18, 22)
const LINE_HEIGHT: int = 18
## A line that has to break is at most this wide; the last line may reach [constant LAST_LINE_WIDTH].
const WRAP_WIDTH: int = 222
const LAST_LINE_WIDTH: int = 232
## The notices for a wrong number (StringPool 1161, 1162, 1163, 1166).
const ONLY_NUMBERS: String = "Only numbers are allowed."
const TOO_LOW: String = "You may only enter a number \r\nequal to or higher than %d."
const TOO_HIGH: String = "You may only enter a number \r\nequal to or lower than %d."
## The 64-bit dialog's range notices (StringPool 1164, 1165).
const TOO_LOW_LONG: String = "You must enter a value of\r\n%d higher."
const TOO_HIGH_LONG: String = "You cannot enter a value\r\nhigher than %d."
const TOO_SHORT: String = "Please enter more than %d digits."
## The center piece is this much taller than the lines it holds.
const CENTER_EXTRA: int = 2
const FIELD_AT := Vector2(21, 6)
const FIELD_WIDTH: float = 223.0
const OK_AT := Vector2(162, 48)
const CANCEL_AT := Vector2(211, 48)
const TEXT_COLOR := Color.BLACK
const SELECTION_COLOR := Color8(0, 0, 127)
const SELECTED_TEXT_COLOR := Color.WHITE
const CARET_BLINK_MS: int = 300

var minimum: int = 0
var maximum: int = 0
## The fewest digits accepted (0 for every classic caller).
var min_length: int = 0
## The most digits that can be typed.
var max_digits: int = MAX_DIGITS

var _text: String = ""
var _selected: bool = true
var _blink_ms: float = 0.0


## A dialog asking [param prompt], starting at [param default] (selected, as every edit starts) and kept within
## [param low] .. [param high], taking at most [param digits] digits.
static func ask(prompt: String, default: int, low: int, high: int, digits: int = MAX_DIGITS) -> NumberDialog:
	var dialog := UiSceneBuilder.instantiate(UI_NAME) as NumberDialog
	if dialog == null:
		dialog = NumberDialog.new()
		dialog.build_extras()
	dialog.minimum = low
	dialog.maximum = high
	dialog.max_digits = digits
	dialog.set_up(prompt, default)
	return dialog


## Adds the dialog's nodes, so its scene holds them: the frame's top, center and bottom pieces (the field and the
## buttons under the bottom one) and one prompt line.
func build_extras() -> void:
	var popup: UiLayoutData = Assets.ui_layout(POPUP_UI)
	if popup == null:
		return
	var y: float = 0.0
	for entry: Array in [[TOP, "t"], [CENTER, "c"], [BOTTOM, "s"]]:
		var rect: TiledTextureRect = UiSceneBuilder.make_tiled_canvas(popup, "%s/%s" % [FRAME, entry[1]])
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
		var button: TextureButton = UiSceneBuilder.make_state_button(popup, entry[1])
		button.name = entry[0]
		button.position = entry[2]
		bottom.add_child(button)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_show_field()
	(get_node(OK) as TextureButton).pressed.connect(_confirm)
	(get_node(CANCEL) as TextureButton).pressed.connect(_cancel)


## Starts the field at [param default] (never below 0) and shows [param prompt].
func set_up(prompt: String, default: int) -> void:
	_text = str(maxi(default, 0))
	_set_prompt(prompt)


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


## Breaks [param prompt] at spaces: a line that breaks is at most [constant WRAP_WIDTH] wide, but the rest stays on
## one line when it fits in [constant LAST_LINE_WIDTH].
static func _wrap(prompt: String, font: Font) -> PackedStringArray:
	var lines := PackedStringArray()
	var words: PackedStringArray = prompt.split(" ")
	var line: String = ""
	for index: int in words.size():
		var candidate: String = words[index] if line.is_empty() else line + " " + words[index]
		var rest: String = (
			" ".join(words.slice(index))
			if line.is_empty()
			else line + " " + " ".join(words.slice(index))
		)
		if _width(rest, font) <= LAST_LINE_WIDTH:
			line = rest
			break
		if not line.is_empty() and _width(candidate, font) > WRAP_WIDTH:
			lines.append(line)
			line = words[index]
		else:
			line = candidate
	lines.append(line)
	return lines


static func _width(text: String, font: Font) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x if font != null else 0.0


func _process(delta: float) -> void:
	var phase: int = int(_blink_ms / CARET_BLINK_MS)
	_blink_ms += delta * 1000.0
	if int(_blink_ms / CARET_BLINK_MS) != phase:
		_show_field()


## The field's selection, number and caret (made again on each change and caret blink).
func _show_field() -> void:
	var field: Control = get_node(FIELD)
	UiNodeCanvas.clear(field)
	var font: Font = (get_node(PROMPT_LINE) as UiText).font
	if font == null:
		return
	var width: float = font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var ascent: float = font.get_ascent(FONT_SIZE)
	if _selected and not _text.is_empty():
		UiNodeCanvas.rect(field, Rect2(0.0, 0.0, width, ascent), SELECTION_COLOR)
	UiNodeCanvas.text(
		field,
		font,
		Vector2(0.0, ascent),
		_text,
		FONT_SIZE,
		SELECTED_TEXT_COLOR if _selected else TEXT_COLOR,
	)
	if int(_blink_ms / CARET_BLINK_MS) % 2 == 0:
		UiNodeCanvas.rect(field, Rect2(width, 0.0, 1.0, ascent), TEXT_COLOR)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	get_viewport().set_input_as_handled()
	_blink_ms = 0.0
	# After whatever the key changes below.
	_show_field.call_deferred()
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
	# Typing deletes the selection first, so a rejected non-digit still empties a selected box (CCtrlEdit).
	if key.unicode >= 32 and _selected:
		_text = ""
		_selected = false
	if key.unicode >= 48 and key.unicode <= 57:
		if _text.length() < max_digits:
			_text += char(key.unicode)


## OK: the number's checks in the client's order; a failure asks for its notice and keeps the dialog open.
func _confirm() -> void:
	var value: int = 0 if _text.is_empty() else int(_text)
	var notice: String = ""
	if not _text.is_empty() and not _text.is_valid_int():
		notice = ONLY_NUMBERS
	elif max_digits <= MAX_DIGITS and _text.length() > 9 and int(_text) > 2147483647:
		notice = TOO_HIGH % maximum
	elif value < minimum:
		notice = (TOO_LOW_LONG if max_digits > MAX_DIGITS else TOO_LOW) % minimum
	elif value > maximum:
		notice = (TOO_HIGH_LONG if max_digits > MAX_DIGITS else TOO_HIGH) % maximum
	elif _text.length() < min_length:
		notice = TOO_SHORT % min_length
	if not notice.is_empty():
		notice_wanted.emit(notice)
		return
	confirmed.emit(value)
	queue_free()


func _cancel() -> void:
	canceled.emit()
	queue_free()
