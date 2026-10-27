## What can be typed (user report, 2026-10-23: CW takes English and symbols only): printable ASCII, codes 32-126.
## Every text input keeps to it and every number input to the digits 0-9 (the user's rule, 2026-10-27), typed or
## pasted: [method guard] holds a LineEdit or TextEdit to it.
class_name TextFilter
extends RefCounted

const FIRST_PRINTABLE: int = 32
const LAST_PRINTABLE: int = 126
const FIRST_DIGIT: int = 48
const LAST_DIGIT: int = 57


static func is_typable(code: int) -> bool:
	return code >= FIRST_PRINTABLE and code <= LAST_PRINTABLE


static func is_digit(code: int) -> bool:
	return code >= FIRST_DIGIT and code <= LAST_DIGIT


## Whether an input keeps character [param code]: a digit for a number input ([param digits]), else printable ASCII.
static func is_allowed(code: int, digits: bool = false) -> bool:
	return is_digit(code) if digits else is_typable(code)


## [param text] without the characters that can't be typed.
static func keep_typable(text: String) -> String:
	return keep_allowed(text)


## [param text] with only what an input keeps (the digits with [param digits], else printable ASCII).
static func keep_allowed(text: String, digits: bool = false) -> String:
	var kept: String = ""
	for index: int in text.length():
		if is_allowed(text.unicode_at(index), digits):
			kept += text[index]
	return kept


## Whether every character of [param text] can be typed.
static func is_all_typable(text: String) -> bool:
	for index: int in text.length():
		if not is_typable(text.unicode_at(index)):
			return false
	return true


## Holds [param edit] (a LineEdit or TextEdit) to the input rule: printable ASCII, or the digits 0-9 with
## [param digits] (a TextEdit keeps its line breaks). A typed key outside it is swallowed; characters that get in any
## other way (a paste) are deleted where they landed, the caret staying with the kept text, and text_changed then
## follows (deferred) with the kept text, so handlers that saw the unfiltered text see the result too.
## It connects at runtime: a saved scene's window calls it from [code]_ready[/code] (a connection made in
## [code]build_extras[/code] isn't saved). Calling it again on the same edit does nothing.
static func guard(edit: Control, digits: bool = false) -> void:
	for connection: Dictionary in edit.gui_input.get_connections():
		if (connection["callable"] as Callable).get_method() == &"_swallow_key":
			return
	edit.gui_input.connect(_swallow_key.bind(edit, digits))
	if edit is LineEdit:
		(edit as LineEdit).text_changed.connect(_strip_line_edit.bind(edit, digits))
	elif edit is TextEdit:
		(edit as TextEdit).text_changed.connect(_strip_text_edit.bind(edit, digits))


static func _swallow_key(event: InputEvent, edit: Control, digits: bool) -> void:
	var key := event as InputEventKey
	# Control characters (Tab, Enter…) aren't typed text: the edit and focus handle them.
	if key == null or not key.pressed or key.unicode < FIRST_PRINTABLE:
		return
	if not is_allowed(key.unicode, digits):
		edit.accept_event()


static func _strip_line_edit(_typed: String, edit: LineEdit, digits: bool) -> void:
	var text: String = edit.text
	var stripped: bool = false
	for index: int in range(text.length() - 1, -1, -1):
		if not is_allowed(text.unicode_at(index), digits):
			edit.delete_text(index, index + 1)
			stripped = true
	if stripped:
		_announce.bind(edit).call_deferred()


static func _strip_text_edit(edit: TextEdit, digits: bool) -> void:
	var stripped: bool = false
	for line: int in range(edit.get_line_count() - 1, -1, -1):
		var text: String = edit.get_line(line)
		for column: int in range(text.length() - 1, -1, -1):
			if not is_allowed(text.unicode_at(column), digits):
				edit.remove_text(line, column, line, column + 1)
				stripped = true
	if stripped:
		_announce.bind(edit).call_deferred()


## Sends [param edit]'s text_changed again once its text is filtered.
static func _announce(edit: Control) -> void:
	if not is_instance_valid(edit):
		return
	if edit is LineEdit:
		var line_edit: LineEdit = edit
		line_edit.text_changed.emit(line_edit.text)
	elif edit is TextEdit:
		(edit as TextEdit).text_changed.emit()
