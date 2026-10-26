## The name prompt (ui.md 8a; ui-drawing.md "The name prompt (kind 11)"): party invite and whisper target. A 266 px
## wide dialog, h = the prompt's height + 97: UI/PopupWindow.img "Notice1" (its "t", "c" stretched, and "s" at
## h − 55); the prompt in Arial 12 white from (18, 21); the name edit at (21, h − 63), 222 × 18 (fill #EEEEEE, border
## #A5A198, Arial 12 black), pre-filled with this session's most recent name; Basic's BtOK2 / BtCancel2 at (w − 104,
## h − 31) / (w − 55, h − 31). Enter or OK confirms the trimmed name (the caller checks it); Esc or Cancel closes.
## Assumed: the drop-down of earlier names isn't built, and a broken prompt line is at most 230 px. Its scene
## (res://ui/<client>/NamePromptDialog.tscn, made by [method build_extras]) holds the frame, the prompt line, the edit
## and the buttons.
class_name NamePromptDialog
extends Control

signal confirmed(name_text: String)
signal canceled

const SCENE_NAME: String = "NamePromptDialog"
const POPUP_UI: String = "PopupWindow"
const BASIC_UI: String = "Basic"
const FRAME: String = "Notice1"
const WIDTH: float = 266.0
const EXTRA_HEIGHT: float = 97.0
const BOTTOM_HEIGHT: float = 55.0
const PROMPT_AT := Vector2(18, 21)
const LINE_HEIGHT: float = 18.0
const WRAP_WIDTH: float = 230.0
const FONT_SIZE: int = 12
const EDIT_SIZE := Vector2(222, 18)
const EDIT_FROM_BOTTOM: float = 63.0
const EDIT_FILL := Color8(0xEE, 0xEE, 0xEE)
const EDIT_BORDER := Color8(0xA5, 0xA1, 0x98)
const OK_FROM_CORNER := Vector2(104, 31)
const CANCEL_FROM_CORNER := Vector2(55, 31)
const MAX_LENGTH: int = 12
const TOP: NodePath = ^"Top"
const CENTER: NodePath = ^"Center"
const BOTTOM: NodePath = ^"Bottom"
const PROMPT: NodePath = ^"Prompt"
const PROMPT_LINE: NodePath = ^"Prompt/Line"
const EDIT: NodePath = ^"Edit"
const OK: NodePath = ^"OK"
const CANCEL: NodePath = ^"Cancel"

## The session's most recent name (the edit starts with it).
static var last_name: String = ""

var prompt_text: String = ""
## The edit's limit, and whether it starts with (and keeps) the session's last name: a plain text question (a store
## title, a password) does neither.
var text_limit: int = MAX_LENGTH
var remembers: bool = true


## A prompt asking [param prompt].
static func ask(prompt: String) -> NamePromptDialog:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	var dialog: NamePromptDialog
	if ResourceLoader.exists(path):
		dialog = load(path).instantiate() as NamePromptDialog
	else:
		dialog = NamePromptDialog.new()
		dialog.build_extras()
	dialog.prompt_text = prompt
	return dialog


## Adds the dialog's nodes (saved with its scene): the frame, the prompt line, the edit and the buttons.
func build_extras() -> void:
	var popup: UiLayoutData = Assets.ui_layout(POPUP_UI)
	var basic: UiLayoutData = Assets.ui_layout(BASIC_UI)
	if popup == null or basic == null:
		return
	for entry: Array in [[TOP, "t"], [CENTER, "c"], [BOTTOM, "s"]]:
		var rect: TextureRect = UiSceneBuilder.make_canvas(popup, "%s/%s" % [FRAME, entry[1]])
		rect.name = String(entry[0])
		add_child(rect)
	var prompt := Control.new()
	prompt.name = String(PROMPT)
	prompt.position = PROMPT_AT
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prompt)
	var line := UiText.new()
	line.name = "Line"
	line.font = Assets.ui_font(FONT_SIZE)
	line.font_size = FONT_SIZE
	line.color = Color.WHITE
	prompt.add_child(line)
	var edit := LineEdit.new()
	edit.name = String(EDIT)
	edit.max_length = MAX_LENGTH
	edit.add_theme_font_override(&"font", Assets.ui_font(FONT_SIZE))
	edit.add_theme_font_size_override(&"font_size", FONT_SIZE)
	edit.add_theme_color_override(&"font_color", Color.BLACK)
	edit.add_theme_color_override(&"caret_color", Color.BLACK)
	for style_name: StringName in [&"normal", &"focus", &"read_only"]:
		var style := StyleBoxFlat.new()
		style.bg_color = EDIT_FILL
		style.border_color = EDIT_BORDER
		style.set_border_width_all(1)
		style.content_margin_left = 3.0
		style.content_margin_top = 0.0
		style.content_margin_bottom = 0.0
		edit.add_theme_stylebox_override(style_name, style)
	add_child(edit)
	for entry: Array in [[OK, "BtOK2"], [CANCEL, "BtCancel2"]]:
		var button: TextureButton = UiSceneBuilder.make_state_button(basic, entry[1])
		button.name = String(entry[0])
		add_child(button)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	# One copy of the prompt line per wrapped line, 18 px apart.
	var first: UiText = get_node(PROMPT_LINE)
	var lines: PackedStringArray = _wrap(prompt_text, first.font)
	first.text = lines[0]
	for index: int in range(1, lines.size()):
		var copy: UiText = first.duplicate() as UiText
		copy.text = lines[index]
		copy.position = Vector2(0, index * LINE_HEIGHT)
		get_node(PROMPT).add_child(copy)
	var height: float = lines.size() * LINE_HEIGHT + EXTRA_HEIGHT
	size = Vector2(WIDTH, height)
	var top: TextureRect = get_node(TOP)
	var center: TextureRect = get_node(CENTER)
	var bottom: TextureRect = get_node(BOTTOM)
	center.position = Vector2(0, top.size.y)
	center.size = Vector2(WIDTH, height - BOTTOM_HEIGHT - top.size.y)
	bottom.position = Vector2(0, height - BOTTOM_HEIGHT)
	var edit: LineEdit = get_node(EDIT)
	# Sized here: before entering the tree it would keep the theme's minimum height.
	edit.position = Vector2(21, height - EDIT_FROM_BOTTOM)
	edit.custom_minimum_size = Vector2.ZERO
	edit.size = EDIT_SIZE
	edit.max_length = text_limit
	edit.text = last_name if remembers else ""
	edit.caret_column = edit.text.length()
	edit.text_submitted.connect(
		func(_text: String) -> void:
			_confirm(),
	)
	LoginArt.ascii_only(edit)
	edit.grab_focus.call_deferred()
	(get_node(OK) as Control).position = Vector2(WIDTH, height) - OK_FROM_CORNER
	(get_node(CANCEL) as Control).position = Vector2(WIDTH, height) - CANCEL_FROM_CORNER
	for path: NodePath in [OK, CANCEL]:
		Hud.add_button_sounds(get_node(path))
	(get_node(OK) as TextureButton).pressed.connect(_confirm)
	(get_node(CANCEL) as TextureButton).pressed.connect(_cancel)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_cancel()
		get_viewport().set_input_as_handled()


func _confirm() -> void:
	var entered: String = (get_node(EDIT) as LineEdit).text.strip_edges()
	if not entered.is_empty():
		if remembers:
			last_name = entered
	confirmed.emit(entered)
	queue_free()


func _cancel() -> void:
	canceled.emit()
	queue_free()


## [param text] broken at spaces into lines at most [constant WRAP_WIDTH] wide (CW breaks only at the prompt's own
## line breaks and its width).
static func _wrap(text: String, font: Font) -> PackedStringArray:
	if font == null:
		return PackedStringArray([text])
	var lines: PackedStringArray = []
	var line: String = ""
	for word: String in text.split(" "):
		var candidate: String = word if line.is_empty() else line + " " + word
		if (
			not line.is_empty()
			and font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > WRAP_WIDTH
		):
			lines.append(line)
			line = word
		else:
			line = candidate
	lines.append(line)
	return lines
