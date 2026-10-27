## The text inputs of the HUD's dialogs and custom-drawn inputs take printable
## ASCII only (codes 32-126, TextFilter) and the number inputs the digits 0-9
## only (the user's rule of 2026-10-27), typed and pasted (LineEdit / TextEdit
## only), within their limits: the status bar's chat input, the NPC dialog's
## ask_text / ask_number, the number dialog (and its 64-bit storage-mesos
## kind), the house password keypad, the Options window's burst count, the
## name prompt (name and text modes), the megaphone and item megaphone
## dialogs and the report window. These pin the intended rule: a failure
## names the input that still lets other characters in.
extends "res://test/fixtures/cw_test.gd"

const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")
const Typing := preload("res://test/ui/typing_helpers.gd")
## Raymond (Henesys' general store), as test_npc_dialog.gd uses.
const NPC: int = 232
## A printable ASCII run longer than every limit here but the memo's.
const LONG_ASCII: String = (
	"abcdefghijklmnopqrstuvwxyz0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
	+ "abcdefghijklmnopqrstuvwxyz0123456789"
)
## A digit run longer than every number input's limit.
const LONG_DIGITS: String = "123456789012345678901234567890"

## [constant Typing.MIXED_TEXT] without its tab, for windows with more than
## one edit: there Tab moves the focus on (Godot's focus_next), so the "b"
## after it would land in the next edit.
static var mixed_no_tab: String = Typing.MIXED_TEXT.replace("\t", "")

var _saved_npc_position: Variant
var _saved_last_name: String = ""


func before_all() -> void:
	super()
	UiFixtures.redirect_options()


func after_all() -> void:
	UiFixtures.restore_options()


func before_each() -> void:
	_saved_npc_position = NpcDialog.saved_position
	NpcDialog.saved_position = null
	_saved_last_name = NamePromptDialog.last_name
	NamePromptDialog.last_name = ""


func after_each() -> void:
	NpcDialog.saved_position = _saved_npc_position
	NamePromptDialog.last_name = _saved_last_name


## Pastes [param text] into [param edit] as Ctrl+V does. Headless (no
## clipboard) it does what LineEdit.paste_text does with the clipboard's
## text: strips the control characters, inserts at the caret and emits
## text_changed (deferred) when the text changed. [method Typing.paste_text]
## alone skips that signal, which the inputs' filters listen to.
func _paste(edit: LineEdit, text: String) -> void:
	if DisplayServer.get_name() != "headless":
		Typing.paste_text(self, edit, text)
	else:
		edit.grab_focus()
		var before: String = edit.text
		edit.insert_text_at_caret(text.strip_escapes())
		if edit.text != before:
			edit.text_changed.emit.call_deferred(edit.text)
	await wait_process_frames(2)


## Types [param mixed] and pastes [constant Typing.MIXED_TEXT] into
## [param edit] (emptied first) and checks only their ASCII stays, then (when
## [param limit] > 0) that a long ASCII run stops at the limit;
## [param where] names the input.
func _check_ascii(
	edit: LineEdit,
	where: String,
	limit: int,
	mixed: String = Typing.MIXED_TEXT,
) -> void:
	var read := func() -> String:
		return edit.text
	edit.clear()
	var typed: String = await Typing.type_mixed_into(self, edit, read, mixed)
	assert_eq(typed, Typing.MIXED_ASCII, where + ": typing keeps printable ASCII only")
	edit.clear()
	await _paste(edit, Typing.MIXED_TEXT)
	assert_eq(edit.text, Typing.MIXED_ASCII, where + ": pasting keeps printable ASCII only")
	if limit <= 0:
		return
	assert_eq(edit.max_length, limit, where + ": its limit")
	edit.clear()
	var long: String = await Typing.type_mixed_into(self, edit, read, LONG_ASCII)
	assert_eq(long, LONG_ASCII.left(limit), where + ": typing stops at the limit")


## Pushes [param text]'s key events and waits for them to land.
func _type(text: String) -> void:
	Typing.type_text(self, text)
	await wait_process_frames(2)


## Presses and releases [param keycode] [param times] times.
func _press(keycode: Key, times: int = 1) -> void:
	for index: int in times:
		for pressed: bool in [true, false]:
			var key := InputEventKey.new()
			key.keycode = keycode
			key.physical_keycode = keycode
			key.pressed = pressed
			get_viewport().push_input(key)
	await wait_process_frames(1)


## The text the number dialog's field shows (its live text node).
static func _number_field_text(dialog: NumberDialog) -> String:
	for child: Node in dialog.get_node(NumberDialog.FIELD).get_children():
		if child is UiText and not child.is_queued_for_deletion():
			return (child as UiText).text
	return "<no text node>"


static func _npc_input_text(dialog: NpcDialog) -> String:
	return (dialog.get_node(NpcDialog.INPUT).get_node(^"Text") as UiText).text

# --- custom-drawn inputs ---------------------------------------------------


func test_chat_input_line_accepts_only_ascii() -> void:
	var where: String = "status bar chat input (ChatInput, ui/chat_input.gd)"
	var strip: Control = add_child_autofree(Control.new())
	strip.size = Vector2(400, 20)
	var input := ChatInput.new()
	input.size = Vector2(300, 14)
	strip.add_child(input)
	input.open()
	await _type(Typing.MIXED_TEXT)
	assert_eq(input.get_text(), Typing.MIXED_ASCII, where + ": typing keeps printable ASCII only")
	input.close()
	input.open()
	await _type(LONG_ASCII + LONG_ASCII)
	var limit: String = (LONG_ASCII + LONG_ASCII).left(ChatInput.MAX_LENGTH)
	assert_eq(input.get_text(), limit, where + ": typing stops at its 70 characters")


func _open_npc(type: int, extra: Dictionary) -> NpcDialog:
	var dialog: NpcDialog = NpcDialog.create(NPC, type, "Tell me.", extra, { "name": "Tester" })
	await UiFixtures.show(self, dialog)
	return dialog


func test_npc_dialog_ask_text_accepts_only_ascii() -> void:
	var where: String = "NpcDialog ask_text input (ui/npc_dialog.gd _type_key)"
	var extra: Dictionary = { "default": "", "min": 0, "max": 12 }
	var dialog: NpcDialog = await _open_npc(NpcDialogs.ASK_TEXT, extra)
	await _type(Typing.MIXED_TEXT)
	assert_eq(
		_npc_input_text(dialog),
		Typing.MIXED_ASCII,
		where + ": typing keeps printable ASCII only",
	)
	var long_dialog: NpcDialog = await _open_npc(NpcDialogs.ASK_TEXT, extra)
	dialog.queue_free()
	await wait_process_frames(1)
	await _type(LONG_ASCII)
	assert_eq(
		_npc_input_text(long_dialog),
		LONG_ASCII.left(12),
		where + ": typing stops at its max",
	)


func test_npc_dialog_ask_number_accepts_only_digits() -> void:
	var where: String = "NpcDialog ask_number input (ui/npc_dialog.gd _type_key)"
	var extra: Dictionary = { "default": "", "min": 0, "max": 100 }
	var dialog: NpcDialog = await _open_npc(NpcDialogs.ASK_NUMBER, extra)
	await _type(Typing.MIXED_NUMBER)
	assert_eq(
		_npc_input_text(dialog),
		Typing.MIXED_DIGITS,
		where + ": typing keeps the digits only",
	)
	var long_dialog: NpcDialog = await _open_npc(NpcDialogs.ASK_NUMBER, extra)
	dialog.queue_free()
	await wait_process_frames(1)
	await _type(LONG_DIGITS)
	assert_eq(
		_npc_input_text(long_dialog),
		LONG_DIGITS.left(NpcDialog.MAX_DIGITS),
		where + ": 19 digits at most",
	)


## [param digits]: the dialog's digit limit (10, or 12 for storage mesos).
func _check_number_dialog(digits: int, high: int, where: String) -> void:
	var dialog: NumberDialog = NumberDialog.ask("How many?", 0, 0, high, digits)
	await UiFixtures.show(self, dialog)
	# The first typed key replaces the selected default.
	await _type(Typing.MIXED_NUMBER)
	assert_eq(
		_number_field_text(dialog),
		Typing.MIXED_DIGITS,
		where + ": typing keeps the digits only",
	)
	await _press(KEY_BACKSPACE, Typing.MIXED_DIGITS.length())
	await _type(LONG_DIGITS)
	assert_eq(
		_number_field_text(dialog),
		LONG_DIGITS.left(digits),
		where + ": typing stops at its digits",
	)


func test_number_dialog_count_accepts_only_digits() -> void:
	await _check_number_dialog(
		NumberDialog.MAX_DIGITS,
		2147483647,
		"NumberDialog field (ui/number_dialog.gd _input)",
	)


func test_number_dialog_storage_mesos_accepts_only_digits() -> void:
	await _check_number_dialog(
		NumberDialog.LONG_DIGITS,
		999999999999,
		"NumberDialog 64-bit storage-mesos field (LONG_DIGITS, ui/number_dialog.gd _input)",
	)


## The keypad's characters are 0-9 and * (decomp/spec/housing.md 10, SP 6172
## "Password must be 4 characters using 0-9 or *."): the number rule plus
## its "*" key, 4 at most.
func _check_house_password(setting: bool, where: String) -> void:
	var dialog: HousePasswordDialog = HousePasswordDialog.create(setting)
	await UiFixtures.show(self, dialog)
	await _type(Typing.MIXED_NUMBER)
	assert_eq(
		dialog.password,
		Typing.MIXED_DIGITS.left(HousePasswordDialog.LENGTH),
		where + ": digits only, 4 at most",
	)
	await _press(KEY_BACKSPACE, HousePasswordDialog.LENGTH)
	await _type("é*a€9 -")
	assert_eq(dialog.password, "*9", where + ": the * key's character is kept, the rest dropped")


func test_house_password_dialog_password_accepts_only_digits() -> void:
	await _check_house_password(
		false,
		"HousePasswordDialog (visit) keypad (ui/house_password_dialog.gd)",
	)


func test_house_password_set_dialog_password_accepts_only_digits() -> void:
	await _check_house_password(
		true,
		"HousePasswordSetDialog (setting) keypad (ui/house_password_dialog.gd)",
	)


## The Game tab's burst count (73c), typed after a click on it: 2 digits.
func test_options_window_burst_count_accepts_only_digits() -> void:
	var where: String = (
		"OptionsWindow burst count (Game/edit_inarow, ui/options_window.gd _handle_burst_key)"
	)
	var window: OptionsWindow = OptionsWindow.create()
	await UiFixtures.show(self, window)
	window.show_tab(OptionsWindow.TABS.find("game"))
	await wait_process_frames(1)
	var edit := window.get_node_or_null(^"Game/edit_inarow") as UiText
	assert_not_null(edit, where + ": not found")
	if edit == null:
		return
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	edit.gui_input.emit(click)
	await _press(KEY_BACKSPACE, 2)
	assert_eq(edit.text, "", where + ": emptied")
	await _type(Typing.MIXED_NUMBER)
	assert_eq(edit.text, Typing.MIXED_DIGITS.left(2), where + ": digits only, 2 at most")

# --- dialogs ----------------------------------------------------------------


func test_name_prompt_dialog_name_accepts_only_ascii() -> void:
	var dialog: NamePromptDialog = NamePromptDialog.ask(
		"Enter the name of the character to whisper to."
	)
	await UiFixtures.show(self, dialog)
	await _check_ascii(
		dialog.get_node(NamePromptDialog.EDIT),
		"NamePromptDialog name edit (ui/name_prompt_dialog.gd:81)",
		NamePromptDialog.MAX_LENGTH,
	)


## Text mode: DialogHost.ask_text's free text (a weather message, a room's
## password), no name memory.
func test_name_prompt_dialog_text_accepts_only_ascii() -> void:
	var dialog: NamePromptDialog = NamePromptDialog.ask("Enter a message.")
	dialog.text_limit = WeatherItems.MAX_LENGTH
	dialog.remembers = false
	await UiFixtures.show(self, dialog)
	await _check_ascii(
		dialog.get_node(NamePromptDialog.EDIT),
		"NamePromptDialog text-mode edit (DialogHost.ask_text, ui/name_prompt_dialog.gd:81)",
		WeatherItems.MAX_LENGTH,
	)


func test_megaphone_dialog_message_accepts_only_ascii() -> void:
	for is_super: bool in [false, true]:
		var dialog: MegaphoneDialog = MegaphoneDialog.ask(is_super)
		await UiFixtures.show(self, dialog)
		await _check_ascii(
			dialog.get_node(MegaphoneDialog.EDIT),
			"MegaphoneDialog (super %s) message edit (ui/megaphone_dialog.gd:71)" % is_super,
			MegaphoneDialog.MAX_LENGTH,
		)
		dialog.queue_free()


func test_item_megaphone_dialog_lines_accept_only_ascii() -> void:
	var cases: Array[Array] = [
		[false, ItemMegaphoneDialog.SINGLE, 0],
		[true, ItemMegaphoneDialog.DOUBLE, 0],
		[true, ItemMegaphoneDialog.DOUBLE, 1],
	]
	for entry: Array in cases:
		var dialog: ItemMegaphoneDialog = ItemMegaphoneDialog.create(entry[0])
		await UiFixtures.show(self, dialog)
		var path := NodePath("%s/Message%d" % [entry[1], entry[2]])
		await _check_ascii(
			dialog.get_node(path),
			"ItemMegaphoneDialog %s (ui/item_megaphone_dialog.gd:111)" % path,
			ItemMegaphoneDialog.MAX_LENGTH,
			mixed_no_tab if entry[0] else Typing.MIXED_TEXT,
		)
		dialog.queue_free()


func _open_report() -> ReportWindow:
	var window: ReportWindow = ReportWindow.create()
	window.chat_senders = ["Friend"]
	await UiFixtures.show(self, window)
	return window


## A chat reason (code 1) shows the typed name over the character combo.
func test_report_window_typed_name_accepts_only_ascii() -> void:
	var window: ReportWindow = await _open_report()
	(window.get_node(^"Reason") as OptionsComboBox).selected.emit(1)
	await wait_process_frames(1)
	var typed: LineEdit = window.get_node(^"Typed")
	assert_true(typed.visible, "ReportWindow Typed shows for a chat reason")
	await _check_ascii(
		typed,
		"ReportWindow typed name (Typed, ui/report_window.gd:147)",
		0,
		mixed_no_tab,
	)


func test_report_window_details_accepts_only_ascii() -> void:
	var where: String = "ReportWindow details TextEdit (Details, ui/report_window.gd:158)"
	var window: ReportWindow = await _open_report()
	var details: TextEdit = window.get_node(^"Details")
	var read := func() -> String:
		return details.text
	var typed: String = await Typing.type_mixed_into(self, details, read, Typing.MIXED_TEXT)
	assert_eq(typed, Typing.MIXED_ASCII, where + ": typing keeps printable ASCII only")
	details.clear()
	# What TextEdit's Ctrl+V inserts (headless has no clipboard).
	details.insert_text_at_caret(Typing.MIXED_TEXT)
	await wait_process_frames(2)
	assert_eq(details.text, Typing.MIXED_ASCII, where + ": pasting keeps printable ASCII only")
