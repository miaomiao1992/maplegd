## The key bindings' Default dialog (decomp/spec/ui-drawing.md "Key bindings", ui-windows.md 33;
## UI/KeyBindings.img "defaultKeySettingDlg"), on its scene (res://ui/<client>/DefaultKeySetting.tscn, made by
## [method build_extras]): the 333 × 300 background, three radios (Basic's CheckBox at (22, 78 + 62k)) and the
## texts SID_DEFAULTKEYSETTING_1..7 at their vectors (the header and the descriptions in Arial 12 #24476B, the
## style names in Arial 12 bold black; wrapped at 290 px, 16 px a line), with its confirm and cancel buttons. Classic
## starts checked; a click checks one radio and clears the others. Confirm reports the chosen set; Cancel, Enter
## and Esc close without one (CW: Enter cancels too). The host centers it and keeps it modal.
class_name DefaultKeyDialog
extends Control

## Confirmed: [param default_set] ([enum KeySettingsData.DefaultSet]).
signal chosen(default_set: int)
signal closed

const UI_NAME: String = "DefaultKeySetting"
const KEY_BINDINGS_UI: String = "KeyBindings"
const ROOT: String = "defaultKeySettingDlg"
const BACKGROUND: String = "defaultKeySettingDlg/backgrnd"
const CONFIRM_BUTTON: String = "defaultKeySettingDlg/button:confirm"
const CANCEL_BUTTON: String = "defaultKeySettingDlg/button:cancel"
const RADIOS: NodePath = ^"Radios"
const TEXTS: NodePath = ^"Texts"
const RADIO_AT := Vector2(22, 78)
const RADIO_PITCH: float = 62.0
const FONT_SIZE: int = 12
const LINE_HEIGHT: int = 16
const WRAP_WIDTH: float = 290.0
const TEXT_COLOR := Color8(0x24, 0x47, 0x6B)
const NAME_COLOR := Color.BLACK
## SID_DEFAULTKEYSETTING_1..7, by vector, and whether each is a style name (bold black).
const TEXT_LINES: Array[Array] = [
	["vector:text1", "Please select the key settings you want.\\nEach type may have different shortcut keys.", false],
	["vector:text2", "Classic Style", true],
	[
		"vector:text3",
		"Traditional layout using Arrow keys for movement and the Ins/Del/Home cluster for Quickslots.",
		false,
	],
	["vector:text4", "Modern Style", true],
	["vector:text5", "Action-game layout using WASD for movement and QERT / ZXCV for Quickslots.", false],
	["vector:text6", "Compact Classic Style", true],
	["vector:text7", "Laptop-friendly layout using Arrow keys for movement without the Ins/Del/Home cluster.", false],
]

var selected: int = KeySettingsData.DefaultSet.CLASSIC


static func create() -> DefaultKeyDialog:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, UI_NAME)
	var dialog: DefaultKeyDialog
	if ResourceLoader.exists(path):
		dialog = load(path).instantiate() as DefaultKeyDialog
	else:
		dialog = DefaultKeyDialog.new()
		dialog.build_extras()
	return dialog


## Adds the dialog's nodes, so its scene holds them: the background, the radios, the texts and the buttons.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(KEY_BINDINGS_UI)
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, BACKGROUND)
	background.name = "Background"
	add_child(background)
	size = background.size
	var radios := Control.new()
	radios.name = String(RADIOS)
	radios.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(radios)
	for index: int in 3:
		var radio := UiCheckBox.new()
		radio.name = "Radio%d" % (index + 1)
		radio.position = RADIO_AT + Vector2(0, RADIO_PITCH * index)
		radios.add_child(radio)
	var texts := Control.new()
	texts.name = String(TEXTS)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(texts)
	for entry: Array in TEXT_LINES:
		var font: Font = Assets.ui_font(FONT_SIZE, entry[2])
		var lines: Array[Array] = UiRichText.wrap(
			entry[1],
			NAME_COLOR if entry[2] else TEXT_COLOR,
			font,
			FONT_SIZE,
			WRAP_WIDTH,
			true,
		)
		for index: int in lines.size():
			var line := UiRichText.new()
			line.name = "%s_%d" % [String(entry[0]).trim_prefix("vector:"), index + 1]
			line.font = font
			line.font_size = FONT_SIZE
			line.runs = lines[index]
			line.position = Vector2(layout.get_vector("%s/%s" % [ROOT, entry[0]])) + Vector2(0, LINE_HEIGHT * index)
			texts.add_child(line)
	for entry: Array in [["Confirm", CONFIRM_BUTTON], ["Cancel", CANCEL_BUTTON]]:
		var button: TextureButton = UiSceneBuilder.make_button(layout, entry[1])
		button.name = entry[0]
		add_child(button)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for radio: Node in get_node(RADIOS).get_children():
		(radio as UiCheckBox).clicked.connect(_select.bind(radio.get_index()))
	_select(selected)
	(get_node(^"Confirm") as TextureButton).pressed.connect(
		func() -> void:
			chosen.emit(selected)
			_close(),
	)
	(get_node(^"Cancel") as TextureButton).pressed.connect(_close)


func _select(index: int) -> void:
	selected = index
	for radio: Node in get_node(RADIOS).get_children():
		(radio as UiCheckBox).checked = radio.get_index() == index


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	get_viewport().set_input_as_handled()
	if not key.echo and key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		_close()


func _close() -> void:
	closed.emit()
	queue_free()
