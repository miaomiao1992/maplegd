## The login screens' text inputs take printable ASCII only (codes 32-126,
## TextFilter; the user's rule of 2026-10-27), typed and pasted, and keep
## their length limits: the title's ID and password boxes and the new
## character's name box. These pin the intended rule: a failure names the
## input that still lets other characters in.
extends "res://test/fixtures/cw_test.gd"

const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")
const Typing := preload("res://test/ui/typing_helpers.gd")
## A printable ASCII run longer than every login box's limit.
const LONG_ASCII: String = (
	"abcdefghijklmnopqrstuvwxyz0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ" + "abcdefghijklmnopqrstuvwxyz"
)
## [constant Typing.MIXED_TEXT] without its tab, for the title's boxes:
## there Tab moves to the other box (login/title_window.gd), so the "b"
## after it would land in the other box.
static var mixed_no_tab: String = Typing.MIXED_TEXT.replace("\t", "")


func before_all() -> void:
	super()
	UiFixtures.redirect_options()


func after_all() -> void:
	UiFixtures.restore_options()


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
## [param edit] (emptied first) and checks only their ASCII stays, then that
## a long ASCII run stops at [param limit]; [param where] names the input in
## the failures.
func _check_ascii(edit: LineEdit, where: String, limit: int, mixed: String) -> void:
	var read := func() -> String:
		return edit.text
	edit.clear()
	var typed: String = await Typing.type_mixed_into(self, edit, read, mixed)
	assert_eq(typed, Typing.MIXED_ASCII, where + ": typing keeps printable ASCII only")
	edit.clear()
	await _paste(edit, Typing.MIXED_TEXT)
	assert_eq(edit.text, Typing.MIXED_ASCII, where + ": pasting keeps printable ASCII only")
	assert_eq(edit.max_length, limit, where + ": its limit")
	edit.clear()
	var long: String = await Typing.type_mixed_into(self, edit, read, LONG_ASCII)
	assert_eq(long, LONG_ASCII.left(limit), where + ": typing stops at the limit")


func _title() -> TitleWindow:
	var title: TitleWindow = TitleWindow.create()
	await UiFixtures.show(self, title)
	return title


func test_title_window_account_accepts_only_ascii() -> void:
	var title: TitleWindow = await _title()
	var edit := title.get_node_or_null(TitleWindow.ACCOUNT) as LineEdit
	assert_not_null(edit, "TitleWindow Account LineEdit (login/title_window.gd:88) not found")
	if edit != null:
		await _check_ascii(
			edit,
			"TitleWindow ID box (Account, login/title_window.gd:88)",
			TitleWindow.ACCOUNT_MAX,
			mixed_no_tab,
		)


func test_title_window_password_accepts_only_ascii() -> void:
	var title: TitleWindow = await _title()
	var edit := title.get_node_or_null(TitleWindow.PASSWORD) as LineEdit
	assert_not_null(edit, "TitleWindow Password LineEdit (login/title_window.gd:88) not found")
	if edit != null:
		await _check_ascii(
			edit,
			"TitleWindow password box (Password, login/title_window.gd:88)",
			TitleWindow.PASSWORD_MAX,
			mixed_no_tab,
		)


func test_new_char_window_name_accepts_only_ascii() -> void:
	# Its looks and stats roll on the global generator.
	seed(7)
	var window: NewCharWindow = NewCharWindow.create()
	await UiFixtures.show(self, window)
	var edit := window.get_node_or_null(NewCharWindow.NAME) as LineEdit
	assert_not_null(edit, "NewCharWindow Name LineEdit (login/new_char_window.gd:141) not found")
	if edit != null:
		await _check_ascii(
			edit,
			"NewCharWindow name box (Name, login/new_char_window.gd:141)",
			CreationRules.NAME_MAX_LENGTH,
			Typing.MIXED_TEXT,
		)
