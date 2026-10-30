## The small dialogs the HUD opens: the notice and yes / no boxes, the number
## and name prompts, the megaphone and item megaphone dialogs, the buddy
## dialogs, the crate dialog, the revive window, the field timer, and the
## fading request / quest-complete notices (texts only: their fade follows the
## clock).
extends "res://test/fixtures/cw_test.gd"

const UiHelpers: GDScript = preload("res://test/ui/ui_helpers.gd")
const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")


func before_all() -> void:
	super()
	UiFixtures.redirect_options()


func after_all() -> void:
	UiFixtures.restore_options()


## Shows [param dialog] and pins its size and summary as [param snapshot_name].
func _pin(snapshot_name: String, dialog: Control) -> void:
	await UiFixtures.show(self, dialog)
	var summary: String = "size %dx%d\n" % [dialog.size.x, dialog.size.y]
	assert_snapshot("ui/dialogs/" + snapshot_name, summary + UiHelpers.summarize(dialog))


func test_notice_dialog() -> void:
	var dialog: NoticeDialog = NoticeDialog.show_text("You don't have enough Mesos.")
	await _pin("notice", dialog)
	assert_true(UiHelpers.shows_text(dialog, "You don't have enough Mesos."))


func test_notice_dialog_two_lines() -> void:
	await _pin("notice_two_lines", NoticeDialog.show_text(ItemWindow.EQUIP_JOB_FAILED))


func test_yes_no_dialog() -> void:
	var dialog: NoticeDialog = NoticeDialog.ask_yes_no(ItemWindow.SETUP_ITEM_QUESTION)
	await _pin("yes_no", dialog)
	assert_eq(UiHelpers.button_states(dialog).size(), 2, "Yes and No")


func test_number_dialog() -> void:
	var dialog: NumberDialog = NumberDialog.ask(ItemWindow.DROP_COUNT_PROMPT, 50, 1, 50)
	await _pin("number", dialog)
	assert_true(UiHelpers.shows_text(dialog, ItemWindow.DROP_COUNT_PROMPT))


func test_meso_drop_number_dialog() -> void:
	await _pin("number_meso_drop", NumberDialog.ask(ItemWindow.MESO_DROP_PROMPT, 10, 10, 10000))


func test_name_prompt() -> void:
	await _pin("name_prompt", NamePromptDialog.ask("Enter the name of the character to whisper to."))


func test_megaphone_dialogs() -> void:
	await _pin("megaphone", MegaphoneDialog.ask(false))
	await _pin("super_megaphone", MegaphoneDialog.ask(true))


func test_item_megaphone_dialogs() -> void:
	await _pin("item_megaphone", ItemMegaphoneDialog.create(false))
	await _pin("item_megaphone_double", ItemMegaphoneDialog.create(true))


func test_buddy_dialogs() -> void:
	await _pin("buddy_add", BuddyDialog.open(BuddyDialog.Kind.ADD, ["Default Group", "Guild"], "Friend"))
	await _pin("buddy_memo", BuddyDialog.open(BuddyDialog.Kind.MEMO, [], "Friend"))
	await _pin("blacklist_add", BuddyDialog.open(BuddyDialog.Kind.BLACKLIST, [], "Rude"))


func test_crate_use_dialog() -> void:
	await _pin("crate_use", CrateUseDialog.create())


func test_revive_windows() -> void:
	# On the spot (with a Safety Charm-like choice) and the plain one.
	await _pin("revive_on_the_spot", ReviveWindow.create(true))
	await _pin("revive_town", ReviveWindow.create(false))


func test_field_timer() -> void:
	var timer: FieldTimer = FieldTimer.create()
	timer.get_now = func() -> int:
		return 1000000
	await UiFixtures.show(self, timer)
	timer.start(125)
	await wait_process_frames(1)
	var screen_center: float = floorf(UiFixtures.SCREEN.x / 2.0)
	assert_eq(timer.position.x + timer.size.x / 2.0, screen_center, "top-center")
	assert_snapshot("ui/dialogs/field_timer_2_05", UiHelpers.summarize(timer))


func test_request_notice_texts() -> void:
	var notice: RequestNotice = RequestNotice.create(
		"Party invitation from",
		"Friend",
		RequestNotice.PARTY_ICON,
		UiFixtures.SCREEN,
		0,
	)
	await UiFixtures.show(self, notice)
	assert_true(UiHelpers.shows_text(notice, "Party invitation from"))
	assert_true(UiHelpers.shows_text(notice, "Friend"))
	assert_eq(UiHelpers.button_states(notice).size(), 2, "accept and decline")


func test_quest_complete_notice_texts() -> void:
	var notice: QuestCompleteNotice = QuestCompleteNotice.create("Olaf's First Training", UiFixtures.SCREEN, 0)
	await UiFixtures.show(self, notice)
	# The quest's name is cut with "..." to fit the box.
	var texts: PackedStringArray = UiHelpers.visible_texts(notice)
	assert_has(texts, "Olaf's First Traini...")
	assert_has(texts, "Quest Complete!")


## A second notice sits above the first, not over it (the user, live 2026-10-30).
func test_fade_notices_stack_above_each_other() -> void:
	var first: QuestCompleteNotice = QuestCompleteNotice.create("A", UiFixtures.SCREEN, 0)
	var second: QuestCompleteNotice = QuestCompleteNotice.create("B", UiFixtures.SCREEN, 1)
	await UiFixtures.show(self, first)
	await UiFixtures.show(self, second)
	assert_lte(second.position.y + second.size.y, first.position.y, "no overlap")


## Enter held past the key repeat delay as a yes / no popup appears answers Yes on the next frame (the user, live
## 2026-10-29); one pressed just now leaves it open (the user, 2026-10-30: a short press closed two notices).
func test_held_enter_answers_a_question_after_the_repeat_delay() -> void:
	assert_eq(await _answers_with_enter_held_for(KeyRouter.REPEAT_DELAY_MS + 100), [true], "held long: answered Yes")
	assert_eq(await _answers_with_enter_held_for(0), [], "just pressed: still open")


## The answers a yes / no popup gets within two frames while Enter has been held [param held_ms].
func _answers_with_enter_held_for(held_ms: int) -> Array:
	var held := InputEventKey.new()
	held.keycode = KEY_ENTER
	held.physical_keycode = KEY_ENTER
	held.pressed = true
	Input.parse_input_event(held)
	Input.flush_buffered_events()
	await wait_process_frames(1)
	var scaler: ScreenScalerNode = ScreenScalerNode.of(self)
	scaler.enter_down_ms = Time.get_ticks_msec() - held_ms
	var dialog: NoticeDialog = NoticeDialog.ask_yes_no(ShopWindow.SELL_CONFIRM)
	var answers: Array = []
	dialog.answered.connect(answers.append)
	add_child_autofree(dialog)
	await wait_process_frames(2)
	var released: InputEventKey = held.duplicate()
	released.pressed = false
	Input.parse_input_event(released)
	Input.flush_buffered_events()
	await wait_process_frames(1)
	return answers
