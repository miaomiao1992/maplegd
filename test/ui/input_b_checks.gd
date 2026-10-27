## The checks behind test_input_rooms / shops / housing: one LineEdit typed
## and pasted into the way a player does, against the input rule (every text
## input keeps printable ASCII 32-126 only, number inputs the digits 0-9),
## its max_length still holding after filtering.
extends RefCounted

const Typing := preload("res://test/ui/typing_helpers.gd")


## What [param text] keeps under the rule: digits for a number input, else
## printable ASCII.
static func keep(text: String, digits: bool) -> String:
	if not digits:
		return TextFilter.keep_typable(text)
	var kept: String = ""
	for index: int in text.length():
		var code: int = text.unicode_at(index)
		if code >= 48 and code <= 57:
			kept += text[index]
	return kept


## Shows [param control] in its window: each TabContainer above it opens the
## tab that holds it.
static func reveal(control: Control) -> void:
	var child: Node = control
	var parent: Node = control.get_parent()
	while parent != null:
		if parent is TabContainer:
			var tabs: TabContainer = parent
			tabs.current_tab = tabs.get_tab_idx_from_control(child as Control)
		child = parent
		parent = parent.get_parent()


## Types [param text] into [param edit] one character a frame, as a player
## does (LineEdit sends text_changed once a frame, after all of the frame's
## keys); Tab may move the focus away, so the edit takes it back before each
## character. Returns the edit's text.
static func type_into(test: GutTest, edit: LineEdit, text: String) -> String:
	for index: int in text.length():
		if not edit.has_focus():
			edit.grab_focus()
			await test.wait_process_frames(1)
		Typing.type_text(test, text[index])
		await test.wait_process_frames(1)
	await test.wait_process_frames(1)
	return edit.text


## Pastes [param text] into [param edit] with [method Typing.paste_text].
## Headless it inserts at the caret, which (unlike LineEdit's own paste)
## doesn't send text_changed, so that is sent here as the paste would.
static func paste_into(test: GutTest, edit: LineEdit, text: String) -> String:
	Typing.paste_text(test, edit, text)
	if DisplayServer.get_name() == "headless":
		edit.text_changed.emit(edit.text)
	await test.wait_process_frames(2)
	return edit.text


## Types, then pastes, the mixed text into [param edit] and asserts what it
## keeps; then types a run longer than its max_length. [param where] names
## the input (window, field, file:line) for the failure list.
static func check_edit(test: GutTest, edit: LineEdit, where: String, digits: bool) -> void:
	if edit == null or not is_instance_valid(edit):
		test.fail_test("%s: the input wasn't found, so it couldn't be typed into" % where)
		return
	if not edit.is_visible_in_tree() or not edit.editable:
		test.fail_test(
			"%s: the input is hidden or not editable, so it couldn't be typed into" % where
		)
		return
	var rule: String = "digits 0-9" if digits else "printable ASCII 32-126"
	var text: String = Typing.MIXED_NUMBER if digits else Typing.MIXED_TEXT
	var limit: int = edit.max_length
	var wanted: String = keep(text, digits)
	if limit > 0:
		wanted = wanted.left(limit)
	edit.clear()
	var typed: String = await type_into(test, edit, text)
	test.assert_eq(
		typed,
		wanted,
		"%s: typing %s must keep only %s" % [where, var_to_str(text), rule],
	)
	edit.clear()
	var pasted: String = await paste_into(test, edit, text)
	var paste_ok: bool = (
		keep(pasted, digits) == pasted and wanted.begins_with(pasted) and not pasted.is_empty()
	)
	if limit <= 0 or text.length() <= limit:
		paste_ok = pasted == wanted
	test.assert_true(
		paste_ok,
		"%s: pasting %s must keep only %s (expected %s, got %s)"
		% [where, var_to_str(text), rule, var_to_str(wanted), var_to_str(pasted)],
	)
	if limit > 0:
		var run: String = ""
		while keep(run, digits).length() <= limit + 4:
			run += text
		edit.clear()
		var long_typed: String = await type_into(test, edit, run)
		test.assert_eq(
			long_typed,
			keep(run, digits).left(limit),
			"%s: typing a long run keeps the first %d allowed characters (max_length)"
			% [where, limit],
		)
	edit.clear()
