## The HUD after its split (wave 3b, 15355b9 ... 0afc493): the saved scene's
## layers in draw order, one ModalBlocker per modal dialog with
## DialogHost.top_modal_changed telling dialogs which is on top, the Esc stack's
## order, and MenuActions' button and entry tables.
extends "res://test/fixtures/cw_test.gd"

const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")
const LAYERS: Array[String] = [
	"FieldOverlay",
	"StatusBarSlot",
	"Windows",
	"Notices",
	"Modals",
	"Menus",
	"Popups",
]


## A dialog that records what DialogHost tells it.
class TopProbe:
	extends Control

	var tops: Array = []


	func on_top_modal_changed(top: Control) -> void:
		tops.append(top)


func before_all() -> void:
	super()
	UiFixtures.redirect_options()


func after_all() -> void:
	UiFixtures.restore_options()


func make_hud() -> Hud:
	var hud: Hud = Hud.create()
	# The field gives the buff tray the character's stats before it first
	# repaints; without them BuffTray._repaint raises a typed-dictionary error
	# (ui/buff_tray.gd:151, reported).
	hud.buff_tray.temporary = TemporaryStats.new()
	add_child_autofree(hud)
	await wait_process_frames(2)
	return hud


func test_layers_in_draw_order() -> void:
	var hud: Hud = await make_hud()
	var root: Node = hud.get_node(^"Root")
	var names: Array = root.get_children().map(
		func(child: Node) -> String:
			return String(child.name),
	)
	assert_eq(names, LAYERS)
	assert_eq(hud.layer, 10, "above the world view")


## Each modal dialog gets its own blocker on the Modals layer; the dialogs that
## listen hear which one is on top as modals open and close.
func test_one_blocker_per_modal_and_the_top_is_announced() -> void:
	var hud: Hud = await make_hud()
	var modals: Control = hud.get_node(^"Root/Modals")
	var first := TopProbe.new()
	first.size = Vector2(100, 50)
	var second := TopProbe.new()
	second.size = Vector2(80, 40)
	hud.dialogs.show_modal(first)
	assert_true(hud.dialogs.is_modal_open())
	assert_eq(
		modals.get_children().filter(
			func(n: Node) -> bool:
				return n is ModalBlocker,
		).size(),
		1,
	)
	assert_eq(first.tops, [first], "it hears it is on top")
	hud.dialogs.show_modal(second)
	assert_eq(modals.get_child_count(), 2, "one blocker each")
	assert_eq(first.tops, [first, second])
	assert_eq(hud.dialogs.get_top_dialog(), second)
	second.queue_free()
	await wait_process_frames(2)
	assert_eq(first.tops[-1], first, "the first is on top again")
	assert_eq(modals.get_child_count(), 1, "the blocker went with its dialog")
	first.queue_free()
	await wait_process_frames(2)
	assert_false(hud.dialogs.is_modal_open())
	assert_eq(modals.get_child_count(), 0)


## A centered modal sits in the middle of the blocker (floored).
func test_modal_is_centered() -> void:
	var hud: Hud = await make_hud()
	var dialog := Control.new()
	dialog.size = Vector2(101, 51)
	hud.dialogs.show_modal(dialog)
	await wait_process_frames(1)
	var blocker := dialog.get_parent() as ModalBlocker
	assert_eq(dialog.position, ((blocker.size - dialog.size) / 2.0).floor())
	dialog.queue_free()
	await wait_process_frames(1)


## Esc closes the most recently opened window first; clicking doesn't reorder.
func test_escape_stack_order() -> void:
	var holder: Control = add_child_autofree(Control.new())
	var stack := EscapeStack.new(holder)
	var closed: Array[String] = []
	var windows: Array[Control] = []
	for window_name: String in ["A", "B", "C"]:
		var window := Control.new()
		window.name = window_name
		window.visible = false
		holder.add_child(window)
		stack.track(
			window,
			func() -> void:
				closed.append(window_name)
				window.visible = false,
		)
		windows.append(window)
	assert_true(stack.is_empty())
	windows[1].visible = true
	windows[0].visible = true
	windows[2].visible = true
	assert_eq(stack.get_top(), windows[2])
	assert_true(stack.close_top())
	assert_eq(closed, ["C"])
	windows[1].visible = false
	assert_eq(stack.get_top(), windows[0], "a hidden window leaves the stack")
	windows[1].visible = true
	assert_eq(stack.get_top(), windows[1], "showing again puts it on top")
	stack.close_all()
	assert_eq(closed, ["C", "B", "A"])
	assert_false(stack.close_top(), "nothing left")


func test_pushed_room_leaves_the_stack_with_the_tree() -> void:
	var holder: Control = add_child_autofree(Control.new())
	var stack := EscapeStack.new(holder)
	var room := Control.new()
	holder.add_child(room)
	var escaped: Array[bool] = [false]
	stack.push(
		room,
		func() -> void:
			escaped[0] = true,
	)
	assert_eq(stack.get_top(), room)
	stack.close_top()
	assert_true(escaped[0])
	room.queue_free()
	await wait_process_frames(1)
	assert_true(stack.is_empty())


## The status bar's buttons and the Menu / Shortcut entries open these key
## functions (ui.md 36).
func test_menu_tables() -> void:
	assert_snapshot("ui/hud/button_menus", MenuActions.BUTTON_MENUS)
	assert_snapshot("ui/hud/entry_menus", MenuActions.ENTRY_MENUS)
	assert_eq(MenuActions.BUTTON_MENUS["Inven"], KeyMapData.MENU_ITEM)
	assert_eq(MenuActions.ENTRY_MENUS["menu/Channel"], KeyMapData.MENU_CHANNEL)
	assert_eq(MenuActions.ENTRY_MENUS["menu/Quit"], MenuActions.QUIT)
