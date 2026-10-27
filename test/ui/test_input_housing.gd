## The input rule (2026-10-27: every text input keeps printable ASCII 32-126
## only, number inputs the digits 0-9, typed or pasted) on the housing
## inputs: Home Management's home name, Visit Neighbors' search and the edit
## mode's z box (0-100, a number). These are the only LineEdits of
## HomeManagementWindow.tscn, VisitNeighborsWindow.tscn and
## HouseSelectionPanel.tscn. They pin the intended rule: an unfiltered input
## fails, naming where it is made.
extends "res://test/fixtures/cw_test.gd"

const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")
## How the plain (unfiltered) edits are made.
const PLAIN: String = " (RoomChatLog.make_plain_input)"
const Checks: GDScript = preload("res://test/ui/input_b_checks.gd")
const SCENES: Array[String] = [
	"res://ui/cw/HomeManagementWindow.tscn",
	"res://ui/cw/VisitNeighborsWindow.tscn",
	"res://ui/cw/HouseSelectionPanel.tscn",
]
## The LineEdits the tests below type into, per scene.
const TESTED_EDITS: Array[String] = ["NameEdit", "Search", "Bar/ZEdit"]


func before_all() -> void:
	super()
	UiFixtures.redirect_options()


func after_all() -> void:
	UiFixtures.restore_options()


## Each housing scene's LineEdits are exactly the ones tested here (a new
## edit needs its own test).
func test_housing_scenes_have_only_the_tested_line_edits() -> void:
	for index: int in SCENES.size():
		var scene: Node = autofree((load(SCENES[index]) as PackedScene).instantiate())
		var found: Array[String] = []
		for edit: Node in scene.find_children("*", "LineEdit", true, false):
			found.append(str(scene.get_path_to(edit)))
		assert_eq(found, [TESTED_EDITS[index]] as Array[String], "%s's LineEdits" % SCENES[index])


## The name edit opens with the edit button by the home name.
func test_home_management_name_accepts_only_ascii() -> void:
	var management: Dictionary = {
		"home_name": "",
		"characters": [{ "id": 1, "name": "Tester" }],
		"resident_id": 1,
		"access": Housing.ACCESS_OPEN,
	}
	var window: HomeManagementWindow = HomeManagementWindow.create(management)
	await UiFixtures.show(self, window)
	var button: TextureButton = window.get_node_or_null(^"editHomeName")
	if button != null:
		button.pressed.emit()
		await wait_process_frames(1)
	var edit: LineEdit = window.get_node_or_null(HomeManagementWindow.NAME_EDIT) as LineEdit
	var where: String = "HomeManagementWindow NameEdit, ui/home_management_window.gd:145" + PLAIN
	await Checks.check_edit(self, edit, where, false)


## The search edit shows on the Search tab.
func test_visit_neighbors_search_accepts_only_ascii() -> void:
	var window: VisitNeighborsWindow = VisitNeighborsWindow.create()
	await UiFixtures.show(self, window)
	var tabs: Node = window.get_node_or_null(VisitNeighborsWindow.TAB_GROUP)
	if tabs != null:
		for tab: UiTab in tabs.get_children():
			if tab.index == Housing.LIST_SEARCH:
				tab.chosen.emit(Housing.LIST_SEARCH)
		await wait_process_frames(1)
	var edit: LineEdit = window.get_node_or_null(VisitNeighborsWindow.SEARCH) as LineEdit
	var where: String = "VisitNeighborsWindow Search, ui/visit_neighbors_window.gd:119" + PLAIN
	await Checks.check_edit(self, edit, where, false)


## The z box takes a number (0-100; Enter sends it as an int).
func test_house_selection_panel_z_accepts_only_digits() -> void:
	var panel: HouseSelectionPanel = HouseSelectionPanel.create()
	await UiFixtures.show(self, panel)
	panel.visible = true
	await wait_process_frames(1)
	var edit: LineEdit = panel.get_node_or_null(HouseSelectionPanel.Z_INPUT) as LineEdit
	var where: String = "HouseSelectionPanel Bar/ZEdit, field/house_selection_panel.gd:99" + PLAIN
	await Checks.check_edit(self, edit, where, true)
