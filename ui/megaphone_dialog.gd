## The Megaphone / Super Megaphone dialog (social.md "Megaphones and notices" 1): modal, UI/Megaphone.img's
## "Megaphone/backgrnd1" (266 × 131) or, for the super, "backgrnd2" (266 × 156, its "DISPLAY WHISPER ICON" label
## baked in); the prompt SP 175 at (63, 22) in Arial 12 white, 15 px a line; the edit at (20, 56), 224 × 18, black
## text, at most 60 characters; Basic's BtOK2 / BtCancel2 at (w − 106, h − 30) / (w − 56, h − 30); the super's
## whisper check box at (19, 94), checked. OK with an empty edit does nothing; Esc or Cancel closes. The clone has
## no curse filter (its notices SP 176 / 179 never show). Its scene (res://ui/<client>/MegaphoneDialog.tscn, made by
## [method build_extras]) holds both backgrounds, the prompt lines, the edit, the check box and the buttons.
class_name MegaphoneDialog
extends Control

## OK with [param text]; [param whisper]: the super megaphone's whisper icon.
signal confirmed(text: String, whisper: bool)
## The text is too long: the host shows [param text] in a notice and the dialog stays open.
signal notice_wanted(text: String)

const SCENE_NAME: String = "MegaphoneDialog"
const UI_NAME: String = "Megaphone"
const PROMPT: String = "What would you like to say in\r\nMegaphone?"
const TOO_LONG: String = "Use the megaphone to text up to 60 characters."
const PROMPT_AT := Vector2(63, 22)
const LINE_PITCH: float = 15.0
const EDIT_AT := Vector2(20, 56)
const EDIT_SIZE := Vector2(224, 18)
const CHECK_AT := Vector2(19, 94)
## Live (2026-10-25 megaphone captures): the check box art sits 2 px right and 1 px below its box, and the edit's text
## 1 px lower than the LineEdit centers it.
const CHECK_SHIFT := Vector2(2, 1)
const EDIT_TEXT_DROP: float = 1.0
const OK_FROM_CORNER := Vector2(106, 30)
const CANCEL_FROM_CORNER := Vector2(56, 30)
const MAX_LENGTH: int = 60
const FONT_SIZE: int = 12
const NORMAL_BACKGROUND: NodePath = ^"Background1"
const SUPER_BACKGROUND: NodePath = ^"Background2"
const EDIT: NodePath = ^"Edit"
const CHECK: NodePath = ^"Whisper"
const OK: NodePath = ^"OK"
const CANCEL: NodePath = ^"Cancel"

## Whether this is the Super Megaphone's dialog (the whisper box, the taller background).
var super_megaphone: bool = false


static func ask(is_super: bool) -> MegaphoneDialog:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, SCENE_NAME)
	var dialog: MegaphoneDialog
	if ResourceLoader.exists(path):
		dialog = load(path).instantiate() as MegaphoneDialog
	else:
		dialog = MegaphoneDialog.new()
		dialog.build_extras()
	dialog.super_megaphone = is_super
	return dialog


func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	if layout == null or basic == null:
		return
	for entry: Array in [[NORMAL_BACKGROUND, "Megaphone/backgrnd1"], [SUPER_BACKGROUND, "Megaphone/backgrnd2"]]:
		var background: TextureRect = UiSceneBuilder.make_canvas(layout, entry[1])
		background.name = String(entry[0])
		add_child(background)
	var lines: PackedStringArray = PROMPT.split("\r\n")
	for index: int in lines.size():
		var label := UiText.new()
		label.name = "Prompt%d" % index
		label.font = Assets.ui_font(FONT_SIZE)
		label.font_size = FONT_SIZE
		label.color = Color.WHITE
		label.text = lines[index]
		label.position = PROMPT_AT + Vector2(0, index * LINE_PITCH)
		add_child(label)
	var edit := LineEdit.new()
	edit.name = String(EDIT)
	edit.max_length = MAX_LENGTH
	edit.add_theme_font_override(&"font", Assets.ui_font(FONT_SIZE))
	edit.add_theme_font_size_override(&"font_size", FONT_SIZE)
	edit.add_theme_color_override(&"font_color", Color.BLACK)
	edit.add_theme_color_override(&"caret_color", Color.BLACK)
	for style_name: StringName in [&"normal", &"focus", &"read_only"]:
		var style := StyleBoxEmpty.new()
		style.content_margin_left = 2.0
		style.content_margin_top = EDIT_TEXT_DROP
		edit.add_theme_stylebox_override(style_name, style)
	add_child(edit)
	var check := UiCheckBox.new()
	check.name = String(CHECK)
	check.position = CHECK_AT + CHECK_SHIFT
	add_child(check)
	for entry: Array in [[OK, "BtOK2"], [CANCEL, "BtCancel2"]]:
		var button: TextureButton = UiSceneBuilder.make_state_button(basic, entry[1])
		button.name = String(entry[0])
		add_child(button)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var background: TextureRect = get_node(SUPER_BACKGROUND if super_megaphone else NORMAL_BACKGROUND)
	(get_node(NORMAL_BACKGROUND) as CanvasItem).visible = not super_megaphone
	(get_node(SUPER_BACKGROUND) as CanvasItem).visible = super_megaphone
	size = background.size
	var check: UiCheckBox = get_node(CHECK)
	check.visible = super_megaphone
	check.checked = true
	check.clicked.connect(
		func() -> void:
			check.checked = not check.checked,
	)
	var edit: LineEdit = get_node(EDIT)
	# Sized here: before entering the tree it would keep the theme's minimum height.
	edit.position = EDIT_AT
	edit.custom_minimum_size = Vector2.ZERO
	edit.size = EDIT_SIZE
	edit.text_submitted.connect(
		func(_text: String) -> void:
			_confirm(),
	)
	LoginArt.ascii_only(edit)
	edit.grab_focus.call_deferred()
	(get_node(OK) as Control).position = size - OK_FROM_CORNER
	(get_node(CANCEL) as Control).position = size - CANCEL_FROM_CORNER
	for path: NodePath in [OK, CANCEL]:
		Hud.add_button_sounds(get_node(path))
	(get_node(OK) as TextureButton).pressed.connect(_confirm)
	(get_node(CANCEL) as TextureButton).pressed.connect(queue_free)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()


func _confirm() -> void:
	var text: String = (get_node(EDIT) as LineEdit).text
	if text.strip_edges().is_empty():
		return
	if text.length() > MAX_LENGTH:
		notice_wanted.emit(TOO_LONG)
		return
	# It closes only when the line goes out (the field closes it on the server's answer).
	confirmed.emit(text, super_megaphone and (get_node(CHECK) as UiCheckBox).checked)
