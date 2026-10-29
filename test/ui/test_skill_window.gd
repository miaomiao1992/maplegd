## The skill window (ui/skill_window.gd, Skill.tscn) on the fixture Fighter:
## a tab per book (beginner, Swordsman, Fighter), each book's look (icon,
## name, SP left, the listed skills with their levels) and the job's default
## book.
extends "res://test/fixtures/cw_test.gd"

const UiHelpers: GDScript = preload("res://test/ui/ui_helpers.gd")
const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")

var _character: Dictionary


func before_all() -> void:
	super()
	UiFixtures.redirect_options()
	_character = UiFixtures.make_character()


func after_all() -> void:
	UiFixtures.restore_options()


func _open() -> SkillWindow:
	var window: SkillWindow = SkillWindow.create()
	window.stats = _character["stats"]
	# Added hidden and then shown, as the HUD does.
	window.visible = false
	await UiFixtures.show(self, window)
	window.visible = true
	window.refresh()
	await wait_process_frames(1)
	return window


func test_opens_on_the_job_book() -> void:
	var window: SkillWindow = await _open()
	# book −1 (unset) goes to the last book: the Fighter's.
	assert_eq(window.book, 110)
	assert_true(UiHelpers.shows_text(window, "4"), "the Fighter book's 4 SP")


func test_every_book_look() -> void:
	var window: SkillWindow = await _open()
	for book: int in CharacterGrowth.get_books(110):
		window.book = book
		window.refresh()
		await wait_process_frames(1)
		assert_snapshot("ui/skill_window/book_%d" % book, UiHelpers.summarize(window))


func test_beginner_book_sp_from_level() -> void:
	# The beginner book's SP: min(level, 10) − 1 less the beginner skills
	# spent (none): 9 at level 30.
	var window: SkillWindow = await _open()
	window.book = 0
	window.refresh()
	await wait_process_frames(1)
	assert_true(UiHelpers.shows_text(window, "9"), "nine beginner SP")


func test_centered_on_first_show() -> void:
	var window: SkillWindow = await _open()
	assert_eq(window.position, ((UiFixtures.SCREEN - window.size) / 2.0).floor())


func test_cycle_tab_wraps() -> void:
	var window: SkillWindow = await _open()
	window.cycle_tab(1)
	await wait_process_frames(1)
	assert_eq(window.book, 0, "after the last book comes the first")


## Click to pick up, click to drop: a second press on the window drops the carried skill instead of picking up
## another (the user, 2026-10-29).
func test_a_press_while_carrying_drops_the_skill() -> void:
	var window: SkillWindow = await _open()
	var rows: Array = []
	for row: int in window.get_node(SkillWindow.ENTRIES).get_child_count():
		var skill: SkillData = window._get_row_skill(row)
		if skill != null and KeyDrag.is_bindable_skill(skill.id):
			window.stats.skills[skill.id] = maxi(int(window.stats.skills.get(skill.id, 0)), 1)
			rows.append(row)
	assert_gt(rows.size(), 1, "two bindable skills in the book")
	window.refresh()
	var points: Array[Vector2] = []
	for row: int in rows.slice(0, 2):
		var entry: Control = window.get_node(SkillWindow.ENTRIES).get_child(row)
		points.append(entry.position + Vector2(window.layout.get_vector(SkillWindow.ICON_AT)) + Vector2(4, 4))
	for at: Vector2 in [points[0], points[1]]:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = at
		window._gui_input(press)
		var release: InputEventMouseButton = press.duplicate()
		release.pressed = false
		window._gui_input(release)
		if at == points[0]:
			assert_true(KeyDrag.is_carrying(), "the first press picks the skill up")
	assert_false(KeyDrag.is_carrying(), "the second press drops it")
	KeyDrag.clear()
