## The shared window controls from wave 2C: MapleWindow's title-strip drag,
## the DoubleClick clock (500 ms, the same target or within 4 px), UiTab
## strips (chosen(index), looks swapped by the pressed state, silent for
## UiSounds), UiSounds' button hook, and NodeCanvasControl's batched repaint.
extends "res://test/fixtures/cw_test.gd"

const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")


## A NodeCanvasControl that counts its repaints.
class CanvasProbe:
	extends NodeCanvasControl

	var built: int = 0
	var repaints: int = 0


	func _build_canvas() -> void:
		built += 1


	func _repaint() -> void:
		repaints += 1


## A window that records the input its own _gui_input gets.
class InputProbe:
	extends Control

	var events: Array[InputEvent] = []


	func _gui_input(event: InputEvent) -> void:
		events.append(event)


func make_window() -> MapleWindow:
	var screen: Control = add_child_autofree(Control.new())
	screen.size = Vector2(1366, 768)
	var window := MapleWindow.new()
	window.size = Vector2(200, 150)
	window.position = Vector2(400, 300)
	screen.add_child(window)
	return window


func motion(at: Vector2, relative: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.relative = relative
	return event


func click(
	at: Vector2,
	pressed: bool,
	button: MouseButton = MOUSE_BUTTON_LEFT,
) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.position = at
	event.pressed = pressed
	event.button_index = button
	return event


func test_window_drags_only_from_its_title_strip() -> void:
	var window: MapleWindow = make_window()
	assert_eq(window.drag_height, 20.0)
	assert_false(window.placed)
	assert_false(window.try_start_drag(Vector2(50, 20)), "the strip ends at 20 px")
	assert_false(window.is_dragging())
	assert_true(window.try_start_drag(Vector2(50, 19)))
	assert_true(window.is_dragging())
	window.end_drag()
	assert_false(window.is_dragging())
	assert_false(window.drag_to(motion(Vector2(60, 25), Vector2(10, 6))), "not dragged")
	assert_false(window.drag_to(null))
	assert_null(window.get_saved_option())


## Away from the screen edges and other windows, a drag step moves the window
## by the cursor's step.
func test_title_drag_moves_the_window() -> void:
	var window: MapleWindow = make_window()
	window.handle_title_drag(click(Vector2(50, 10), true))
	assert_true(window.is_dragging())
	window.handle_title_drag(motion(Vector2(80, 30), Vector2(30, 20)))
	assert_eq(window.position, Vector2(430, 320))
	window.handle_title_drag(click(Vector2(80, 30), false))
	assert_false(window.is_dragging())
	window.handle_title_drag(click(Vector2(50, 100), true))
	assert_false(window.is_dragging(), "a press below the strip doesn't grab")
	window.handle_title_drag(click(Vector2(50, 10), true, MOUSE_BUTTON_RIGHT))
	assert_false(window.is_dragging(), "only the left button drags")


## A second press on the same target within 500 ms (inclusive) is a
## double-click; a third press starts over.
func test_double_click_clock() -> void:
	var clock := DoubleClick.new()
	assert_false(clock.press(7, 1000))
	assert_true(clock.press(7, 1500), "500 ms counts")
	assert_false(clock.press(7, 1600), "a third press is a first click")
	assert_false(clock.press(7, 2101), "501 ms is too late")
	assert_false(clock.press(8, 2200), "another target")
	assert_false(clock.press(8.0, 2300), "another type is another target")
	clock.record(9, 3000)
	assert_true(clock.is_double(9, 3100))
	clock.reset()
	assert_false(clock.is_double(9, 3100))


## press_at: within 4 px of the last press on each axis (the right and lower
## edges excluded) counts as the same spot.
func test_double_click_box() -> void:
	var clock := DoubleClick.new()
	assert_false(clock.press_at(Vector2(10, 10), 0))
	assert_true(clock.press_at(Vector2(13.9, 6), 100))
	assert_false(clock.press_at(Vector2(10, 10), 200))
	assert_false(clock.press_at(Vector2(14, 10), 300), "4 px right is outside")
	assert_false(clock.press_at(Vector2(14, 10), 801), "too late")


func make_tabs(count: int) -> Array[UiTab]:
	var strip: Control = add_child_autofree(Control.new())
	var tabs: Array[UiTab] = []
	for index: int in count:
		var tab := UiTab.new()
		tab.index = index
		var normal := Control.new()
		normal.name = "Normal"
		var selected := Control.new()
		selected.name = "Selected"
		tab.add_child(normal)
		tab.add_child(selected)
		strip.add_child(tab)
		tabs.append(tab)
	UiTab.group(tabs)
	return tabs


func test_tab_strip_selects_one_and_says_which() -> void:
	var tabs: Array[UiTab] = make_tabs(3)
	assert_true(tabs[0].button_pressed, "the first tab starts selected")
	assert_true(tabs[0].has_meta(UiSounds.META), "tabs get no button sounds")
	assert_eq(tabs[0].action_mode, BaseButton.ACTION_MODE_BUTTON_PRESS)
	watch_signals(tabs[2])
	tabs[2].button_pressed = true
	assert_signal_emitted_with_parameters(tabs[2], "chosen", [2])
	assert_false(tabs[0].button_pressed, "one tab at a time")
	assert_true(tabs[2].get_node("Selected").visible)
	assert_false(tabs[2].get_node("Normal").visible)
	assert_true(tabs[0].get_node("Normal").visible)
	watch_signals(tabs[1])
	tabs[1].show_selected(true)
	assert_signal_not_emitted(tabs[1], "chosen", "show_selected is silent")
	assert_true(tabs[1].get_node("Selected").visible)


## UiSounds hooks a tree once; a button added later gets its sounds (marked
## once), a tab keeps its own mark.
func test_ui_sounds_mark_new_buttons_once() -> void:
	var tree: SceneTree = get_tree()
	var was_watching: bool = tree.node_added.is_connected(UiSounds.add_to)
	UiSounds.watch(tree)
	UiSounds.watch(tree)
	assert_true(tree.node_added.is_connected(UiSounds.add_to))
	var button: Button = add_child_autofree(Button.new())
	assert_true(button.has_meta(UiSounds.META))
	var connections: int = button.pressed.get_connections().size()
	UiSounds.add_to(button)
	assert_eq(button.pressed.get_connections().size(), connections, "only once")
	if not was_watching:
		tree.node_added.disconnect(UiSounds.add_to)


## Any number of changes in a frame repaint once, at the end of the frame; a
## resize repaints too.
func test_node_canvas_control_repaints_once_per_frame() -> void:
	var probe: CanvasProbe = add_child_autofree(CanvasProbe.new())
	assert_eq(probe.built, 1)
	await wait_process_frames(1)
	assert_eq(probe.repaints, 1, "the first look")
	probe.queue_repaint()
	probe.queue_repaint()
	probe.queue_repaint()
	await wait_process_frames(1)
	assert_eq(probe.repaints, 2)
	probe.size = Vector2(50, 20)
	await wait_process_frames(1)
	assert_eq(probe.repaints, 3)


## UiTab.pass_other_input (b57f176): a tab window gets its tabs' mouse motion
## and non-left, non-wheel presses in its own coordinates; the left button and
## the wheel stay with the tab (Godot passes an unused wheel up by itself).
func test_tabs_pass_other_input_to_the_window() -> void:
	var window: InputProbe = add_child_autofree(InputProbe.new())
	window.position = Vector2(100, 50)
	var tab := UiTab.new()
	tab.position = Vector2(30, 20)
	window.add_child(tab)
	UiTab.pass_other_input(window)
	for button: MouseButton in [
		MOUSE_BUTTON_LEFT,
		MOUSE_BUTTON_WHEEL_UP,
		MOUSE_BUTTON_WHEEL_DOWN,
		MOUSE_BUTTON_RIGHT,
		MOUSE_BUTTON_MIDDLE,
	]:
		tab.gui_input.emit(click(Vector2(5, 6), true, button))
	tab.gui_input.emit(motion(Vector2(7, 8), Vector2(1, 1)))
	var got: Array = window.events.map(
		func(event: InputEvent) -> Array:
			var mouse := event as InputEventMouse
			var index: int = 0
			if event is InputEventMouseButton:
				index = (event as InputEventMouseButton).button_index
			return [event.get_class(), index, mouse.position],
	)
	assert_eq(
		got,
		[
			["InputEventMouseButton", MOUSE_BUTTON_RIGHT, Vector2(35, 26)],
			["InputEventMouseButton", MOUSE_BUTTON_MIDDLE, Vector2(35, 26)],
			["InputEventMouseMotion", 0, Vector2(37, 28)],
		],
	)


## ExclusiveGate (B26): one request at a time, the next one 500 ms after the
## last request or answer; its time source is swappable (ExclusiveGate.clock).
func test_exclusive_gate_with_a_fake_clock() -> void:
	var saved: Callable = ExclusiveGate.clock
	var now: Array[int] = [10000]
	ExclusiveGate.clock = func() -> int:
		return now[0]
	var gate := ExclusiveGate.new()
	assert_true(gate.begin(true))
	assert_false(gate.can_send(true), "one request at a time")
	gate.clear()
	assert_false(gate.can_send(true), "500 ms after the answer")
	now[0] += 499
	assert_false(gate.can_send(true))
	now[0] += 1
	assert_true(gate.can_send(true), "at exactly 500 ms")
	assert_false(gate.can_send(false), "never while dead")
	ExclusiveGate.clock = saved


## Screenshots skip quietly with no display to read back (B24's headless
## errors): a key press and an auto shot save nothing and raise no error.
func test_screenshots_skip_quietly_when_headless() -> void:
	UiFixtures.redirect_options()
	GameOptions.get_options().set_value("shot_auto", 1)
	var shots: Screenshots = add_child_autofree(Screenshots.new())
	var folder: String = ProjectSettings.globalize_path(Screenshots.GAME_FOLDER)
	var before: int = count_files(folder)
	watch_signals(shots)
	shots.press(100000)
	shots.take_auto(0)
	await wait_process_frames(2)
	assert_signal_not_emitted(shots, "refused")
	assert_eq(count_files(folder), before, "nothing saved")
	UiFixtures.restore_options()


static func count_files(folder: String) -> int:
	return DirAccess.get_files_at(folder).size() if DirAccess.dir_exists_absolute(folder) else 0
