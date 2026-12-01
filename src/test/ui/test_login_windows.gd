## The login screens' windows (login/*.gd on ui/cw/Login*.tscn): the frame
## per step, the title sign-in (its saved-ID box and check masked: they come
## from the local user://login.cfg), the world list, character select
## with two characters, character creation (seeded rolls), and the notices.
## The login stage itself is not run: its _ready opens a connection
## (LocalConnection.open_login() on local.db).
extends "res://test/fixtures/cw_test.gd"

const UiHelpers: GDScript = preload("res://test/ui/ui_helpers.gd")
const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")
## Where the title's account box and the "Save login ID" check are (read from
## login.cfg, so they differ per machine).
const TITLE_SAVED_ID: Array[Rect2i] = [Rect2i(446, 239, 1, 1), Rect2i(420, 325, 1, 1)]


func before_all() -> void:
	super()
	UiFixtures.redirect_options()


func after_all() -> void:
	UiFixtures.restore_options()


## Waits until the login windows' slide and fade-in (100-150 ms) and the
## character board's fade (120 ms) are over.
func _settle() -> void:
	await wait_seconds(0.3)


func _pin(snapshot_name: String, window: Control, masks: Array[Rect2i] = []) -> void:
	var summary: String = "size %dx%d\n" % [window.size.x, window.size.y]
	assert_snapshot("ui/login/" + snapshot_name, summary + UiHelpers.summarize(window, masks))


func test_frame_per_step() -> void:
	var frame: LoginFrame = LoginFrame.create()
	await UiFixtures.show(self, frame)
	for step: String in ["Title", "WorldSelect", "CharSelect", "NewChar"]:
		frame.set_step(step)
		await wait_process_frames(1)
		_pin("frame_" + step.to_snake_case(), frame)


func test_frame_locked() -> void:
	var frame: LoginFrame = LoginFrame.create()
	await UiFixtures.show(self, frame)
	frame.set_step("CharSelect")
	frame.set_locked(true)
	await wait_process_frames(1)
	for line: String in UiHelpers.button_states(frame):
		assert_true(line.ends_with(" disabled"), line)


func test_title() -> void:
	var title: TitleWindow = TitleWindow.create()
	await UiFixtures.show(self, title)
	_pin("title", title, TITLE_SAVED_ID)


func _worlds() -> Array:
	return [
		{ "id": 0, "name": "Scania", "flag": 0, "event_message": "", "channels": [] },
		{ "id": 1, "name": "Bera", "flag": 0, "event_message": "", "channels": [] },
		{ "id": 7, "name": "", "flag": 0, "event_message": "", "channels": [] },
	]


func test_world_list() -> void:
	var window: ServerSelectWindow = ServerSelectWindow.create()
	await UiFixtures.show(self, window)
	window.set_worlds(_worlds())
	await wait_process_frames(2)
	_pin("worlds", window)


func _character(character_id: int, character_name: String, reserved: bool) -> Dictionary:
	var look: Array = LoginArt.make_look(0, 20000, 30000, UiFixtures.EQUIPMENT)
	return {
		"id": character_id,
		"name": character_name,
		"level": 30,
		"job": 110,
		"gender": 0,
		"stats": { "level": 30, "job": 110 },
		"look": look,
		"map_id": ServerHarness.HENESYS,
		"reserved_at": 1 if reserved else 0,
	}


func test_character_select() -> void:
	var window: CharSelectWindow = CharSelectWindow.create()
	await UiFixtures.show(self, window)
	window.set_characters([_character(11, "Tester", false), _character(12, "Second", false)], 12)
	await _settle()
	assert_true(window.has_free_slot())
	_pin("char_select_two", window)


## A GM account's longer list: three per page, flipped by Left / Right past the page's edge and the wheel.
func test_character_select_pages() -> void:
	var window: CharSelectWindow = CharSelectWindow.create()
	window.slots = 15
	await UiFixtures.show(self, window)
	var list: Array = []
	for index: int in 7:
		list.append(_character(20 + index, "Char%d" % index, index == 4))
	window.set_characters(list, 25)
	await _settle()
	assert_true(UiHelpers.shows_text(window, "Char5"), "the preselected one's page")
	assert_false(UiHelpers.shows_text(window, "Char2"))
	assert_eq(_selected_id(window), 25)
	_press(window, KEY_RIGHT)
	assert_eq(_selected_id(window), 26, "Right past the edge: the next page's first")
	assert_true(UiHelpers.shows_text(window, "Char6"))
	_press(window, KEY_RIGHT)
	assert_eq(_selected_id(window), 26, "no page after the last")
	_press(window, KEY_LEFT)
	assert_eq(_selected_id(window), 25, "Left: the previous page's last, past the one waiting for deletion")
	_wheel(window, MOUSE_BUTTON_WHEEL_UP)
	assert_eq(_selected_id(window), 22, "the wheel flips too")
	assert_true(UiHelpers.shows_text(window, "Char0"))
	assert_true(window.has_free_slot())
	window.slots = 7
	assert_false(window.has_free_slot(), "the slots count the whole list")
	await _settle()


func _selected_id(window: CharSelectWindow) -> int:
	return int(window._entries[window._selected]["id"]) if window._selected >= 0 else -1


func _press(window: CharSelectWindow, keycode: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.pressed = true
	window._input(key)


func _wheel(window: CharSelectWindow, button: MouseButton) -> void:
	var wheel := InputEventMouseButton.new()
	wheel.button_index = button
	wheel.pressed = true
	window._input(wheel)


func test_character_select_empty() -> void:
	var window: CharSelectWindow = CharSelectWindow.create()
	await UiFixtures.show(self, window)
	window.set_characters([], -1)
	await wait_process_frames(2)
	_pin("char_select_empty", window)


func test_new_character() -> void:
	# Its looks and stats roll on the global generator.
	seed(7)
	var window: NewCharWindow = NewCharWindow.create()
	await UiFixtures.show(self, window)
	assert_snapshot("ui/login/new_char_choice", window.get_choice())
	_pin("new_char", window)


func test_notices() -> void:
	var notice: LoginNotice = LoginNotice.create("incorrectPassword")
	await UiFixtures.show(self, notice)
	await _settle()
	_pin("notice_incorrect_password", notice)
	var question: LoginNotice = LoginNotice.create("pleaseEnterAccountInformation", true)
	await UiFixtures.show(self, question)
	await _settle()
	_pin("notice_question", question)


func test_status_and_wait() -> void:
	var status: LoginStatusDialog = LoginStatusDialog.create("Connecting to the server...")
	await UiFixtures.show(self, status)
	await _settle()
	_pin("status_connecting", status)
	var wait: LoginWaitNotice = LoginWaitNotice.create()
	await UiFixtures.show(self, wait)
	await _settle()
	_pin("wait", wait)
