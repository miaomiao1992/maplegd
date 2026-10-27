## The social windows' text inputs take printable ASCII only (codes 32-126,
## TextFilter; the user's rule of 2026-10-27), typed and pasted, within their
## limits: the buddy dialog's edits (add, memo, blacklist), the buddy group
## panel's name, the MapleChat input and the trade window's chat. These pin
## the intended rule: a failure names the input that still lets other
## characters in.
extends "res://test/fixtures/cw_test.gd"

const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")
const Typing := preload("res://test/ui/typing_helpers.gd")
## A printable ASCII run longer than every limit here but the memo's.
const LONG_ASCII: String = (
	"abcdefghijklmnopqrstuvwxyz0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
	+ "abcdefghijklmnopqrstuvwxyz0123456789"
)

## [constant Typing.MIXED_TEXT] without its tab, for windows with more than
## one edit: there Tab moves the focus on (Godot's focus_next), so the "b"
## after it would land in the next edit.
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
## a long ASCII run stops at [param limit]; [param where] names the input.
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
	assert_eq(edit.max_length, limit, where + ": its limit")
	edit.clear()
	var long: String = await Typing.type_mixed_into(
		self,
		edit,
		read,
		LONG_ASCII + LONG_ASCII + LONG_ASCII,
	)
	assert_eq(
		long,
		(LONG_ASCII + LONG_ASCII + LONG_ASCII).left(limit),
		where + ": typing stops at the limit",
	)


## Opens a [param kind] buddy dialog and checks its edit [param edit_name].
func _check_buddy(kind: BuddyDialog.Kind, edit_name: String, limit: int, mixed: String) -> void:
	var dialog: BuddyDialog = BuddyDialog.open(kind, ["Default Group"], "Friend")
	await UiFixtures.show(self, dialog)
	var path := NodePath("%s/%s" % [BuddyDialog.KIND_NODES[kind], edit_name])
	var edit := dialog.get_node_or_null(path) as LineEdit
	var where: String = "BuddyDialog %s (ui/buddy_dialog.gd:224)" % path
	assert_not_null(edit, where + ": not found")
	if edit != null:
		await _check_ascii(edit, where, limit, mixed)


func test_buddy_dialog_add_name_accepts_only_ascii() -> void:
	await _check_buddy(BuddyDialog.Kind.ADD, "First", BuddyDialog.NAME_MAX, Typing.MIXED_TEXT)


func test_buddy_dialog_memo_accepts_only_ascii() -> void:
	await _check_buddy(BuddyDialog.Kind.MEMO, "First", BuddyDialog.MEMO_MAX, mixed_no_tab)


func test_buddy_dialog_blacklist_name_accepts_only_ascii() -> void:
	await _check_buddy(BuddyDialog.Kind.BLACKLIST, "First", BuddyDialog.NAME_MAX, mixed_no_tab)


func test_buddy_dialog_blacklist_nickname_accepts_only_ascii() -> void:
	await _check_buddy(BuddyDialog.Kind.BLACKLIST, "Second", BuddyDialog.NAME_MAX, mixed_no_tab)


func test_buddy_group_panel_name_accepts_only_ascii() -> void:
	var panel: BuddyGroupPanel = BuddyGroupPanel.open([], "")
	await UiFixtures.show(self, panel)
	await _check_ascii(
		panel.get_node(^"Edit"),
		"BuddyGroupPanel group name (Edit, ui/buddy_group_panel.gd:71)",
		Buddies.GROUP_NAME_MAX,
	)


func test_maple_chat_window_input_accepts_only_ascii() -> void:
	var window: MapleChatWindow = MapleChatWindow.create()
	await UiFixtures.show(self, window)
	await _check_ascii(
		window.get_node(MapleChatWindow.INPUT),
		"MapleChatWindow input (Input, ui/maple_chat_window.gd:92)",
		MapleChatWindow.INPUT_LIMIT,
	)


func test_trade_window_chat_accepts_only_ascii() -> void:
	var window: TradeWindow = TradeWindow.create()
	await UiFixtures.show(self, window)
	await _check_ascii(
		window.get_node(TradeWindow.INPUT),
		"TradeWindow chat input (Input, ui/trade_window.gd:162)",
		TradeWindow.INPUT_LIMIT,
	)
