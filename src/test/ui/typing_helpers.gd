## Typing into the game's text inputs the way a player does: key events
## through the viewport to the focused control (one per character, with its
## unicode), and pasting with Ctrl+V (or its insertion when headless). By
## design every text input accepts only printable ASCII (32-126, TextFilter),
## and number inputs only digits.
extends RefCounted

## Typed into ASCII inputs: letters, a space, symbols at both ends of the
## printable range, and characters outside it (accented, euro, CJK, emoji,
## a no-break space, a tab, a control character).
const MIXED_TEXT: String = "aé€中 ~Z 😀!\t\u0001b"
## What an ASCII input keeps of [constant MIXED_TEXT].
const MIXED_ASCII: String = "a ~Z!b"
## Typed into number inputs: digits among letters, symbols and non-ASCII.
const MIXED_NUMBER: String = "1a-2é3 4.5"
## What a number input keeps of [constant MIXED_NUMBER].
const MIXED_DIGITS: String = "12345"


## Pushes a key press and release for each character of [param text] through
## [param test]'s viewport (the focused control gets them). All in one frame:
## LineEdit emits text_changed once per frame, so for max_length checks or
## multi-edit windows (Tab moves the focus) type one character per frame.
static func type_text(test: GutTest, text: String) -> void:
	for index: int in text.length():
		var code: int = text.unicode_at(index)
		var keycode: Key = KEY_NONE
		if code < 128:
			keycode = OS.find_keycode_from_string(char(code).to_upper())
		if code == 32:
			keycode = KEY_SPACE
		elif code == 9:
			keycode = KEY_TAB
		for pressed: bool in [true, false]:
			var key := InputEventKey.new()
			key.keycode = keycode
			key.physical_keycode = keycode
			key.unicode = code if pressed else 0
			key.pressed = pressed
			test.get_viewport().push_input(key)


## Pastes [param text] into [param edit] as Ctrl+V does: through the clipboard
## when the display server has one, else (headless) with insert_text_at_caret,
## the insertion LineEdit.paste performs.
static func paste_text(test: GutTest, edit: LineEdit, text: String) -> void:
	edit.grab_focus()
	if DisplayServer.get_name() == "headless":
		# As LineEdit's own paste: escapes stripped, inserted, then text_changed
		# (insert_text_at_caret alone doesn't emit it, so filters would be skipped).
		var before: String = edit.text
		edit.insert_text_at_caret(text.strip_escapes())
		if edit.text != before:
			edit.text_changed.emit.call_deferred(edit.text)
		return
	DisplayServer.clipboard_set(text)
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_V
		key.physical_keycode = KEY_V
		key.ctrl_pressed = true
		key.pressed = pressed
		test.get_viewport().push_input(key)


## Focuses [param control], types [constant MIXED_TEXT] and returns what
## [param read] (the input's text) reads afterwards.
static func type_mixed_into(
	test: GutTest,
	control: Control,
	read: Callable,
	text: String,
) -> String:
	control.grab_focus()
	await test.wait_process_frames(1)
	type_text(test, text)
	await test.wait_process_frames(2)
	return str(read.call())
