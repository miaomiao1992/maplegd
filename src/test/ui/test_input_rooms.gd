## The input rule (2026-10-27: every text input keeps printable ASCII 32-126
## only, typed or pasted) on the rooms' inputs: the mini-game create popup's
## title and password (both games), the mini-game window's chat and the
## player shop window's chat. These pin the intended rule: an unfiltered
## input fails, naming where it is made.
extends "res://test/fixtures/cw_test.gd"

const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")
## How the plain (unfiltered) edits are made.
const PLAIN: String = " (RoomChatLog.make_plain_input)"
const Checks: GDScript = preload("res://test/ui/input_b_checks.gd")
const CREATE_MADE: String = "ui/minigame_create_dialog.gd:125 _make_edit" + PLAIN


func before_all() -> void:
	super()
	UiFixtures.redirect_options()


func after_all() -> void:
	UiFixtures.restore_options()


func _open_create(kind: int) -> MinigameCreateDialog:
	var dialog: MinigameCreateDialog = MinigameCreateDialog.ask(kind)
	await UiFixtures.show(self, dialog)
	return dialog


func _create_edit(dialog: MinigameCreateDialog, kind: int, edit_name: String) -> LineEdit:
	var holder: Node = dialog.get_node_or_null(MinigameCreateDialog.KIND_NODES[kind])
	if holder == null:
		return null
	return holder.get_node_or_null(edit_name) as LineEdit


## The password edit opens with the private check box.
func _open_password(dialog: MinigameCreateDialog, kind: int) -> LineEdit:
	var holder: Node = dialog.get_node_or_null(MinigameCreateDialog.KIND_NODES[kind])
	if holder == null:
		return null
	var check: UiCheckBox = holder.get_node_or_null(^"Check")
	if check != null:
		check.clicked.emit()
		await wait_process_frames(1)
	return holder.get_node_or_null(^"Password") as LineEdit


func test_minigame_create_omok_title_accepts_only_ascii() -> void:
	var dialog: MinigameCreateDialog = await _open_create(MiniRoomPackets.OMOK)
	var edit: LineEdit = _create_edit(dialog, MiniRoomPackets.OMOK, "Title")
	await Checks.check_edit(self, edit, "MinigameCreateDialog (Omok) Title, " + CREATE_MADE, false)


func test_minigame_create_omok_password_accepts_only_ascii() -> void:
	var dialog: MinigameCreateDialog = await _open_create(MiniRoomPackets.OMOK)
	var edit: LineEdit = await _open_password(dialog, MiniRoomPackets.OMOK)
	await Checks.check_edit(
		self,
		edit,
		"MinigameCreateDialog (Omok) Password, " + CREATE_MADE,
		false,
	)


func test_minigame_create_match_cards_title_accepts_only_ascii() -> void:
	var dialog: MinigameCreateDialog = await _open_create(MiniRoomPackets.MATCH_CARDS)
	var edit: LineEdit = _create_edit(dialog, MiniRoomPackets.MATCH_CARDS, "Title")
	await Checks.check_edit(
		self,
		edit,
		"MinigameCreateDialog (Match Cards) Title, " + CREATE_MADE,
		false,
	)


func test_minigame_create_match_cards_password_accepts_only_ascii() -> void:
	var dialog: MinigameCreateDialog = await _open_create(MiniRoomPackets.MATCH_CARDS)
	var edit: LineEdit = await _open_password(dialog, MiniRoomPackets.MATCH_CARDS)
	await Checks.check_edit(
		self,
		edit,
		"MinigameCreateDialog (Match Cards) Password, " + CREATE_MADE,
		false,
	)


func test_minigame_window_chat_accepts_only_ascii() -> void:
	var window: MinigameWindow = MinigameWindow.create()
	await UiFixtures.show(self, window)
	var edit: LineEdit = window.get_node_or_null(MinigameWindow.INPUT) as LineEdit
	var where: String = "MinigameWindow chat Input, ui/minigame_window.gd:176" + PLAIN
	await Checks.check_edit(self, edit, where, false)


func test_player_shop_window_chat_accepts_only_ascii() -> void:
	var window: PlayerShopWindow = PlayerShopWindow.create()
	await UiFixtures.show(self, window)
	var edit: LineEdit = window.get_node_or_null(PlayerShopWindow.INPUT) as LineEdit
	var where: String = "PlayerShopWindow chat Input, ui/player_shop_window.gd:145" + PLAIN
	await Checks.check_edit(self, edit, where, false)
