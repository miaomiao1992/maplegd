## The status bar's chat input (ui/chat_input.gd; decomp/spec/ui.md 44-47),
## driven by key events through the viewport: typed characters show as one
## text node each, Enter sends the line, keeps the box open and empties it on
## the next frame (since wave 2B; it used to wait for the caret's next blink,
## up to 500 ms), and Enter on an empty line closes it.
extends "res://test/fixtures/cw_test.gd"

const UiHelpers: GDScript = preload("res://test/ui/ui_helpers.gd")

var input: ChatInput


func before_each() -> void:
	var strip: Control = add_child_autofree(Control.new())
	strip.size = Vector2(400, 20)
	input = ChatInput.new()
	input.size = Vector2(300, 14)
	strip.add_child(input)


func press(keycode: Key, unicode: int = 0) -> void:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.physical_keycode = keycode
	key.unicode = unicode
	key.pressed = true
	get_viewport().push_input(key)
	var release: InputEventKey = key.duplicate()
	release.pressed = false
	get_viewport().push_input(release)


func type_text(text: String) -> void:
	for index: int in text.length():
		var code: int = text.unicode_at(index)
		press(OS.find_keycode_from_string(text[index].to_upper()), code)


func test_enter_sends_the_line_and_empties_the_box_on_the_next_frame() -> void:
	watch_signals(input)
	press(KEY_ENTER)
	assert_true(input.typing, "Enter opens the box")
	type_text("hi")
	await wait_process_frames(1)
	assert_eq(input.get_text(), "hi")
	assert_eq(Array(UiHelpers.visible_texts(input)), ["h", "i"])
	press(KEY_ENTER)
	assert_signal_emitted_with_parameters(input, "submitted", ["hi"])
	assert_eq(input.get_text(), "")
	await wait_process_frames(1)
	assert_eq(Array(UiHelpers.visible_texts(input)), [], "empty on the next frame")
	assert_true(input.typing, "the box stays open for the next line")


func test_enter_on_an_empty_line_closes_the_box() -> void:
	press(KEY_ENTER)
	assert_true(input.typing)
	press(KEY_ENTER)
	assert_false(input.typing)


## Up after a send starts from the newest line again, though the box stayed open (the user, 2026-10-29).
func test_up_after_a_send_gives_the_newest_line() -> void:
	press(KEY_ENTER)
	input.call(&"_remember", "one")
	input.call(&"_remember", "two")
	press(KEY_UP)
	press(KEY_UP)
	assert_eq(input.get_text(), "one")
	input.call(&"_remember", "three")
	press(KEY_UP)
	assert_eq(input.get_text(), "three", "the line just sent, not the one before the browsed one")
