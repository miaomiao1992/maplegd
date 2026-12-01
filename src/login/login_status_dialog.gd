## The login stage's status dialog (decomp/spec/housing.md 2; CW's type 5), on its scene
## (res://ui/<client>/LoginStatusDialog.tscn, made by [method build_extras]): Notice/backgrnd/0 (251 × 144) centered
## on the stage, resting 20 px above center, with its rich text and a Confirm button. The text (#k #52290F, #r
## #C13E30 bold Arial 11, #g #7D5641 bold Arial 10) wraps at 211 px, each line centered between 20 px margins at a
## pitch of its font height − 2, the block centered in the top 100 px. Confirm (Notice/BtConfirm at (91, 107)) has
## its label "Confirm" drawn centered (bold: #6D492B Arial 11, pressed Arial 12, hover #FFF9F4, disabled #B7A080
## Arial 12). It slides in from (+20, −20) and fades in over 150 ms, and fades out over 150 ms in place; Enter and
## Esc close it too. Everything behind it is blocked.
class_name LoginStatusDialog
extends Control

signal closed

const UI_NAME: String = "LoginStatusDialog"
const BOX: NodePath = ^"Box"
const BACKGROUND: NodePath = ^"Box/Background"
const LINES: NodePath = ^"Box/Lines"
const CONFIRM: NodePath = ^"Box/Confirm"
const LABEL: NodePath = ^"Box/Confirm/Label"
const STAGE_SIZE := Vector2i(1366, 768)
const REST_RISE: int = 20
const SLIDE_FROM := Vector2(20, -20)
const IN_MS: float = 150.0
const OUT_MS: float = 150.0
const CONFIRM_AT := Vector2(91, 107)
const CONFIRM_TEXT: String = "Confirm"
const MARGIN: int = 20
const WRAP_WIDTH: int = 211
const TEXT_BOX_HEIGHT: int = 100
const LINE_GAP: int = -2
## The scene's text slots: lines of colored runs.
const MAX_LINES: int = 8
const MAX_RUNS: int = 4
## The text codes' colors and sizes (all bold).
const STYLES: Dictionary[String, Array] = {
	"k": [Color8(0x52, 0x29, 0x0F), 11],
	"r": [Color8(0xC1, 0x3E, 0x30), 11],
	"g": [Color8(0x7D, 0x56, 0x41), 10],
}
const LABEL_NORMAL: Array = [Color8(0x6D, 0x49, 0x2B), 11]
const LABEL_PRESSED: Array = [Color8(0x6D, 0x49, 0x2B), 12]
const LABEL_HOVER: Array = [Color8(0xFF, 0xF9, 0xF4), 11]
const LABEL_DISABLED: Array = [Color8(0xB7, 0xA0, 0x80), 12]
## SP 6140 and 6141: a house owner's last character can't be deleted.
const HOUSE_OWNER_TEXT: String = (
	"This character #rcannot be deleted#k due to an active game status.\r\nPlease "
	+ "resolve the character's status before trying again.\r\n#gHomeowner Status: Relinquish house ownership "
	+ "before deleting the last character.#k"
)

var _box: Control
var _rest := Vector2.ZERO
var _elapsed_ms: float = 0.0
var _closing_ms: float = -1.0


## A dialog showing rich text [param text].
static func create(text: String) -> LoginStatusDialog:
	var dialog := UiSceneBuilder.instantiate(UI_NAME) as LoginStatusDialog
	if dialog == null:
		dialog = LoginStatusDialog.new()
		dialog.build_extras()
	dialog.show_text(text)
	return dialog


## Adds the dialog's nodes (saved with its scene): the box, its line holder and the Confirm button with its label.
func build_extras() -> void:
	var art: UiLayoutData = LoginArt.layout()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box := Control.new()
	box.name = String(BOX)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var background: TextureRect = LoginArt.canvas(art, "Notice/backgrnd/0", Vector2.ZERO)
	background.name = "Background"
	box.add_child(background)
	var lines := Control.new()
	lines.name = String(LINES).get_file()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(lines)
	for line_index: int in MAX_LINES:
		var line := Control.new()
		line.name = "Line%d" % line_index
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lines.add_child(line)
		for run_index: int in MAX_RUNS:
			var run := UiText.new()
			run.name = "Run%d" % run_index
			run.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(run)
	var button: TextureButton = LoginArt.state_button(art, "Notice/BtConfirm", CONFIRM_AT)
	button.name = String(CONFIRM).get_file()
	box.add_child(button)
	var label := UiText.new()
	label.name = String(LABEL).get_file()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(label)


## Lays out [param text] and the button's label, and places the box at its start.
func show_text(text: String) -> void:
	_box = get_node(BOX)
	var lines: Control = get_node(LINES)
	var laid: Array = _wrap(_parse(text))
	var total: int = 0
	for line: Dictionary in laid:
		total += int(line["pitch"])
	var y: int = MARGIN + int(float(TEXT_BOX_HEIGHT - (2 * MARGIN + total)) / 2.0)
	for line_index: int in MAX_LINES:
		var line_node: Control = lines.get_child(line_index)
		line_node.visible = line_index < laid.size()
		if not line_node.visible:
			continue
		var line: Dictionary = laid[line_index]
		var runs: Array = line["runs"]
		@warning_ignore("integer_division")
		var x: int = MARGIN + (WRAP_WIDTH - int(line["width"])) / 2
		for run_index: int in MAX_RUNS:
			var piece: UiText = line_node.get_child(run_index)
			piece.visible = run_index < runs.size()
			if not piece.visible:
				continue
			var run: Array = runs[run_index]
			piece.font = Assets.ui_font(int(run[2]), true)
			piece.font_size = int(run[2])
			piece.color = run[1]
			piece.text = run[0]
			piece.position = Vector2(x, y)
			x += int(_measure(run[0], int(run[2])))
		y += int(line["pitch"])
	var button: TextureButton = get_node(CONFIRM)
	button.pressed.connect(_close)
	for signal_name: StringName in [&"mouse_entered", &"mouse_exited", &"button_down", &"button_up"]:
		# Deferred: the button's draw mode changes after these signals.
		button.connect(
			signal_name,
			func() -> void:
				_style_label.call_deferred(),
		)
	_style_label()
	var background: Control = get_node(BACKGROUND)
	@warning_ignore("integer_division")
	var center := Vector2((STAGE_SIZE - Vector2i(background.size)) / 2)
	_rest = center - Vector2(0, REST_RISE)
	_box.position = _rest + SLIDE_FROM
	_box.modulate.a = 0.0


## The text as runs [text, color, size], a "\n" run for each line break.
static func _parse(text: String) -> Array:
	var runs: Array = []
	var style: Array = STYLES["k"]
	var current: String = ""
	var index: int = 0
	var source: String = text.replace("\r\n", "\n")
	while index < source.length():
		var character: String = source[index]
		if character == "#" and index + 1 < source.length() and STYLES.has(source[index + 1]):
			if not current.is_empty():
				runs.append([current, style[0], style[1]])
			current = ""
			style = STYLES[source[index + 1]]
			index += 2
			continue
		if character == "\n":
			if not current.is_empty():
				runs.append([current, style[0], style[1]])
			current = ""
			runs.append(["\n", style[0], style[1]])
		else:
			current += character
		index += 1
	if not current.is_empty():
		runs.append([current, style[0], style[1]])
	return runs


## Splits the runs into lines no wider than [constant WRAP_WIDTH] at spaces: each {"runs", "width", "pitch"}.
static func _wrap(runs: Array) -> Array:
	var lines: Array = []
	var line: Array = []
	var width: float = 0.0
	var height: int = 0
	for run: Array in runs:
		var run_size: int = int(run[2])
		if run[0] == "\n":
			lines.append(_finish(line, width, maxi(height, _font_height(run_size))))
			line = []
			width = 0.0
			height = 0
			continue
		for word: String in _split_words(run[0]):
			var word_width: float = _measure(word, run_size)
			if width + word_width > WRAP_WIDTH and not line.is_empty():
				lines.append(_finish(line, width, height))
				line = []
				width = 0.0
				height = 0
				word = word.lstrip(" ")
				word_width = _measure(word, run_size)
			if not line.is_empty() and (line[-1] as Array)[1] == run[1] and int((line[-1] as Array)[2]) == run_size:
				(line[-1] as Array)[0] += word
			else:
				line.append([word, run[1], run_size])
			width += word_width
			height = maxi(height, _font_height(run_size))
	if not line.is_empty():
		lines.append(_finish(line, width, height))
	return lines


## The line's runs without a trailing space, its width and its pitch.
static func _finish(line: Array, width: float, height: int) -> Dictionary:
	if not line.is_empty():
		var last: Array = line[-1]
		var trimmed: String = str(last[0]).rstrip(" ")
		width -= _measure(str(last[0]), int(last[2])) - _measure(trimmed, int(last[2]))
		last[0] = trimmed
	return { "runs": line, "width": roundi(width), "pitch": height + LINE_GAP }


## [param text] cut before each space ("a b c" → "a", " b", " c").
static func _split_words(text: String) -> PackedStringArray:
	var words := PackedStringArray()
	var current: String = ""
	for character: String in text:
		if character == " " and not current.strip_edges().is_empty():
			words.append(current)
			current = ""
		current += character
	if not current.is_empty():
		words.append(current)
	return words


static func _measure(text: String, font_size: int) -> float:
	var font: Font = Assets.ui_font(font_size, true)
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font != null else 0.0


static func _font_height(font_size: int) -> int:
	var font: Font = Assets.ui_font(font_size, true)
	return int(font.get_height(font_size)) if font != null else font_size


## The Confirm label's color and size for the button's state, centered on it.
func _style_label() -> void:
	var button: TextureButton = get_node(CONFIRM)
	var style: Array = LABEL_NORMAL
	match button.get_draw_mode():
		BaseButton.DRAW_DISABLED:
			style = LABEL_DISABLED
		BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED:
			style = LABEL_PRESSED
		BaseButton.DRAW_HOVER:
			style = LABEL_HOVER
	var label: UiText = get_node(LABEL)
	var size_px: int = int(style[1])
	label.font = Assets.ui_font(size_px, true)
	label.font_size = size_px
	label.color = style[0]
	label.text = CONFIRM_TEXT
	var face: Vector2 = button.texture_normal.get_size() if button.texture_normal != null else Vector2(72, 23)
	@warning_ignore("integer_division")
	label.position = Vector2(
		(int(face.x) - int(_measure(CONFIRM_TEXT, size_px))) / 2,
		(int(face.y) - _font_height(size_px)) / 2,
	)


func _enter_tree() -> void:
	LoginNotice.open_count += 1


func _exit_tree() -> void:
	LoginNotice.open_count -= 1


func _process(delta: float) -> void:
	_elapsed_ms += delta * 1000.0
	if _closing_ms >= 0.0:
		_closing_ms += delta * 1000.0
		_box.modulate.a = 1.0 - minf(_closing_ms / OUT_MS, 1.0)
		if _closing_ms >= OUT_MS:
			queue_free()
		return
	var progress: float = minf(_elapsed_ms / IN_MS, 1.0)
	_box.position = _rest + SLIDE_FROM * (1.0 - progress)
	_box.modulate.a = progress


## Keys go to the dialog first and no further while it shows: Enter and Esc close it.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null:
		return
	get_viewport().set_input_as_handled()
	if key.pressed and not key.echo and key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		_close()


func _close() -> void:
	if _closing_ms >= 0.0:
		return
	_closing_ms = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	closed.emit()
