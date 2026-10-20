## The Quick Slot Keys dialog (window 1615; decomp/spec/ui-drawing.md "Quick Slot Keys dialog", ui-windows.md 34;
## UI/KeyBindings.img "quickslot"), on its scene (res://ui/<client>/QuickSlotKeys.tscn, made by
## [method build_extras]): the background, the "Enable 3 Rows" check box (Basic's CheckBox at (25, 35), its label
## Arial 11 black at "label:check/pos"), twelve slot buttons naming their keys (the client's own key-name table, Arial
## 12 black centered in the 97 × 16 button at x = (w − text) / 2, y = (h − font height) / 2 − 1; slots 8-11, the top
## row, are grayed #9D9D9D unless 3 rows are on) and its confirm / cancel buttons. Clicking a slot shows "Set Key" in
## gray until a key is pressed: Esc cancels, a key no slot can take is ignored, a key already on another slot asks to
## swap (SP 1091). Confirm reports the 32 keys (when changed) and the 3-row option (a local setting); Cancel asks to
## revert (SP 1092) when something changed. The host centers it the first time (assumed: kept above the key binding
## window).
class_name QuickSlotKeysDialog
extends Control

signal question_wanted(text: String, on_yes: Callable, on_no: Callable)
## Confirmed: the quick slot's 32 keys (when they changed) and the 3-row option.
signal confirmed(keys: Array[int], keys_changed: bool, three_rows: bool)
signal close_requested

const UI_NAME: String = "QuickSlotKeys"
const KEY_BINDINGS_UI: String = "KeyBindings"
const BACKGROUND: String = "quickslot/backgrnd"
const LABEL_POS: String = "quickslot/label:check/pos"
const LABEL_TEXT: String = "quickslot/label:check/text"
const LABEL_SIZE: String = "quickslot/label:check/customFont/fontSize"
const SLOT_BUTTON: String = "quickslot/button:slot%d"
const CONFIRM_BUTTON: String = "quickslot/button:confirm"
const CANCEL_BUTTON: String = "quickslot/button:cancel"
const CHECK_AT := Vector2(25, 35)
const SLOTS: int = 12
const TOP_ROW_FROM: int = 8
const FONT_SIZE: int = 12
## The font's GDI cell height (Canvas fonts are made with height 12; the centering uses it, not the line height).
const TEXT_HEIGHT: int = 12
## Basic's close button (live: at (w − 19, 6)).
const CLOSE_BUTTON: String = "BtClose"
const CLOSE_FROM_RIGHT: float = 19.0
const CLOSE_Y: float = 6.0
const TEXT_COLOR := Color.BLACK
const GRAY := Color8(0x9D, 0x9D, 0x9D)
const SET_KEY: String = "Set Key"
## StringPool 1091 / 1092.
const ASK_SWAP: String = "The key is already assigned to another quick slot. Do you want to swap the assignments?"
const ASK_REVERT: String = "Do you want to cancel the edit and revert the changes?"
## The client's key-name table (init_quickslot_key_names_q): names by scan code; other keys are their character.
const KEY_NAMES: Dictionary[int, String] = {
	1: "Esc", 14: "Backspace", 15: "Tab", 28: "Enter", 29: "Ctrl", 42: "Shift", 54: "Shift", 56: "Alt", 57: "Space",
	58: "Caps Lock", 59: "F1", 60: "F2", 61: "F3", 62: "F4", 63: "F5", 64: "F6", 65: "F7", 66: "F8", 67: "F9",
	68: "F10", 69: "Num Lock", 70: "Scroll Lock", 71: "Home", 72: "Up", 73: "Page Up", 75: "Left", 77: "Right",
	79: "End", 80: "Down", 81: "Page Down", 82: "Insert", 83: "Delete", 87: "F11", 88: "F12",
	2: "1", 3: "2", 4: "3", 5: "4", 6: "5", 7: "6", 8: "7", 9: "8", 10: "9", 11: "0", 12: "-", 13: "=", 16: "Q",
	17: "W", 18: "E", 19: "R", 20: "T", 21: "Y", 22: "U", 23: "I", 24: "O", 25: "P", 26: "[", 27: "]", 30: "A",
	31: "S", 32: "D", 33: "F", 34: "G", 35: "H", 36: "J", 37: "K", 38: "L", 39: ";", 40: "'", 41: "`", 43: "\\",
	44: "Z", 45: "X", 46: "C", 47: "V", 48: "B", 49: "N", 50: "M", 51: ",", 52: ".", 53: "/",
}
## Keys a quick slot can't take (no key slot in the binding window either).
const UNSETTABLE: Array[int] = [14, 15, 28, 53, 55, 58, 69, 89, 90]

## The keys being edited (32, slot order), the option, and the slot waiting for a key (−1 for none).
var keys: Array[int] = []
var three_rows: bool = false
var _original: Array[int] = []
var _original_three_rows: bool = false
var _waiting: int = -1
var _placed: bool = false


static func create() -> QuickSlotKeysDialog:
	var path: String = UiSceneBuilder.get_scene_path(Assets.root, UI_NAME)
	var dialog: QuickSlotKeysDialog
	if ResourceLoader.exists(path):
		dialog = load(path).instantiate() as QuickSlotKeysDialog
	else:
		dialog = QuickSlotKeysDialog.new()
		dialog.build_extras()
	return dialog


## Adds the dialog's nodes, so its scene holds them: the background, the check box and its label, the slot buttons
## with their names, and the confirm / cancel buttons.
func build_extras() -> void:
	var layout: UiLayoutData = Assets.ui_layout(KEY_BINDINGS_UI)
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, BACKGROUND)
	background.name = "Background"
	add_child(background)
	size = background.size
	var check := UiCheckBox.new()
	check.name = "Check"
	check.position = CHECK_AT
	add_child(check)
	var label_size: int = int(layout.get_value(LABEL_SIZE, 11))
	var label := UiText.new()
	label.name = "CheckLabel"
	label.font = Assets.ui_font(label_size)
	label.font_size = label_size
	label.color = TEXT_COLOR
	label.text = str(layout.get_value(LABEL_TEXT, ""))
	label.position = Vector2(layout.get_vector(LABEL_POS))
	label.size = Vector2(200, label_size + 4)
	add_child(label)
	for index: int in SLOTS:
		var button: TextureButton = UiSceneBuilder.make_button(layout, SLOT_BUTTON % index)
		button.name = "Slot%d" % index
		add_child(button)
		var name_text := UiText.new()
		name_text.name = "Name"
		name_text.font = Assets.ui_font(FONT_SIZE)
		name_text.font_size = FONT_SIZE
		name_text.size = button.size
		button.add_child(name_text)
	for entry: Array in [["Confirm", CONFIRM_BUTTON], ["Cancel", CANCEL_BUTTON]]:
		var button: TextureButton = UiSceneBuilder.make_button(layout, entry[1])
		button.name = entry[0]
		add_child(button)
	var basic: UiLayoutData = Assets.ui_layout("Basic")
	if basic != null:
		var close: TextureButton = UiSceneBuilder.make_state_button(basic, CLOSE_BUTTON)
		close.name = "Close"
		close.position = Vector2(size.x - CLOSE_FROM_RIGHT, CLOSE_Y)
		add_child(close)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	(get_node(^"Check") as UiCheckBox).clicked.connect(func() -> void:
		three_rows = not three_rows
		refresh())
	for index: int in SLOTS:
		(get_node("Slot%d" % index) as TextureButton).pressed.connect(_wait_for_key.bind(index))
	(get_node(^"Confirm") as TextureButton).pressed.connect(_confirm)
	(get_node(^"Cancel") as TextureButton).pressed.connect(ask_cancel)
	# The close button acts like Cancel (assumed).
	(get_node(^"Close") as TextureButton).pressed.connect(ask_cancel)
	visibility_changed.connect(func() -> void:
		var parent := get_parent() as Control
		if visible and not _placed and parent != null:
			_placed = true
			position = ((parent.size - size) / 2.0).floor())


## Starts an edit of [param current] keys with the option [param rows].
func open(current: Array[int], rows: bool) -> void:
	keys = current.duplicate()
	_original = current.duplicate()
	three_rows = rows
	_original_three_rows = rows
	_waiting = -1
	visible = true
	refresh()


## Shows the option and every slot's key name (or "Set Key").
func refresh() -> void:
	if not is_node_ready():
		return
	(get_node(^"Check") as UiCheckBox).checked = three_rows
	for index: int in SLOTS:
		var button: TextureButton = get_node("Slot%d" % index)
		var enabled: bool = index < TOP_ROW_FROM or three_rows
		button.disabled = not enabled
		var name_text: UiText = button.get_node(^"Name")
		var waiting: bool = index == _waiting
		name_text.text = SET_KEY if waiting else str(KEY_NAMES.get(keys[index], "")) if index < keys.size() else ""
		name_text.color = GRAY if waiting or not enabled else TEXT_COLOR
		var width: float = name_text.font.get_string_size(name_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				FONT_SIZE).x if name_text.font != null else 0.0
		@warning_ignore("integer_division")
		name_text.position = Vector2(floorf((button.size.x - width) / 2.0), ((int(button.size.y) - TEXT_HEIGHT) >> 1) - 1)


func _wait_for_key(index: int) -> void:
	_waiting = index
	refresh()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not visible or _waiting < 0 or key == null or not key.pressed or key.echo:
		return
	get_viewport().set_input_as_handled()
	if key.physical_keycode == KEY_ESCAPE:
		_waiting = -1
		refresh()
		return
	var scan: int = ScanCodes.from_event(key)
	scan = int(KeyMapData.SHARED_KEYS.get(scan, scan))
	if scan < 0 or scan in UNSETTABLE or not KEY_NAMES.has(scan):
		return
	var slot: int = _waiting
	var other: int = keys.find(scan)
	if other < 0 or other == slot:
		keys[slot] = scan
		_waiting = -1
		refresh()
		return
	question_wanted.emit(ASK_SWAP, func() -> void:
		keys[other] = keys[slot]
		keys[slot] = scan
		_waiting = -1
		refresh(), func() -> void:
		_waiting = -1
		refresh())


func _confirm() -> void:
	confirmed.emit(keys.duplicate(), keys != _original, three_rows)
	close_requested.emit()


## Cancel, the close X and Esc: asks to revert (SP 1092) when something changed.
func ask_cancel() -> void:
	if keys == _original and three_rows == _original_three_rows:
		close_requested.emit()
		return
	question_wanted.emit(ASK_REVERT, close_requested.emit, func() -> void: pass)
