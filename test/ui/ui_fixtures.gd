## Fixture data for the UI tests: the options file redirected away from the
## user's own, a screen-sized holder to open windows in, and the characters,
## inventories and messages the windows are filled with.
extends RefCounted

const ServerHarness: GDScript = preload("res://test/fixtures/server_harness.gd")
const TMP_DIR: String = "user://gut_tmp/ui"
const OPTIONS_PATH: String = "user://gut_tmp/ui/options.cfg"
const QUEST_HELPER_PATH: String = "user://gut_tmp/ui/quest_helper.cfg"
## The project's window (project.godot's viewport size).
const SCREEN := Vector2(1366, 768)

## The resolution the windows are shown at (not project.godot's
## display/resolution, which is the developer's own choice).
const RESOLUTION := Vector2i(1366, 768)

static var _saved_options_path: String = ""
static var _saved_quest_helper_path: String = ""
static var _saved_options: GameOptions
static var _saved_resolution: Vector2i
static var _saved_ui_size: ScreenResolution.UiSize


## Points [GameOptions] and the quest helper's saves at temporary files (never
## the user's options.cfg or quest_helper.cfg) and drops the loaded options, so
## the windows read the defaults; pins the resolution to [constant RESOLUTION]
## at the default UI size.
static func redirect_options() -> void:
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	_saved_options_path = GameOptions.config_path
	_saved_options = GameOptions.instance
	GameOptions.config_path = OPTIONS_PATH
	GameOptions.instance = null
	_saved_quest_helper_path = QuestHelper.save_path
	QuestHelper.save_path = QUEST_HELPER_PATH
	_saved_resolution = ScreenResolution.resolution
	_saved_ui_size = ScreenResolution.ui_size
	ScreenResolution.ui_size = ScreenResolution.UiSize.DEFAULT
	ScreenResolution.use(RESOLUTION)


## Puts [GameOptions] and the resolution back and deletes the temporary
## folder's files.
static func restore_options() -> void:
	GameOptions.config_path = _saved_options_path
	GameOptions.instance = _saved_options
	QuestHelper.save_path = _saved_quest_helper_path
	ScreenResolution.ui_size = _saved_ui_size
	ScreenResolution.use(_saved_resolution)
	remove_tmp()


static func remove_tmp() -> void:
	var dir := DirAccess.open(TMP_DIR)
	if dir == null:
		return
	for file: String in dir.get_files():
		dir.remove(file)
	DirAccess.remove_absolute(TMP_DIR)


## The fixture character's worn items: a sword, a coat, pants, shoes and a hat.
const EQUIPMENT: Array[int] = [1302000, 1040002, 1060002, 1072001, 1002001]
## Its items (id → count) over every tab: potions, arrows, a scroll, etc
## items, a chair and two spare weapons.
const ITEMS: Dictionary[int, int] = {
	1442000: 1,
	1312004: 1,
	2000000: 50,
	2000001: 20,
	2010000: 5,
	2040801: 2,
	2060000: 1000,
	4000000: 12,
	4000001: 3,
	3010000: 1,
}


## The fixture character's base stats: a level 30 Fighter (job 110) with AP
## and SP left, part of its HP / MP and some EXP and mesos.
static func make_base_stats() -> CharacterStats:
	var stats := CharacterStats.new()
	stats.character_name = "Tester"
	stats.level = 30
	stats.job = 110
	stats.strength = 80
	stats.dexterity = 25
	stats.intelligence = 4
	stats.luck = 4
	stats.max_hp = 1200
	stats.max_mp = 300
	stats.hp = 900
	stats.mp = 250
	stats.experience = 12345
	stats.meso = 1234567
	stats.ap = 5
	stats.fame = 7
	stats.skills = { 1000000: 5, 1001000: 3, 1100000: 10, 1101004: 2 }
	stats.sp = { 100: 0, 110: 4 }
	return stats


## The fixture character as the client sees it after joining Henesys in the
## in-memory server: {"stats": [CharacterStats] with its totals worked out,
## "inventory": tab → slot → [item id, count, data], "harness" and "session"
## (the server side, for windows opened by a server message)}.
static func make_character() -> Dictionary:
	var harness: RefCounted = ServerHarness.new()
	var session: ClientSession = harness.join(
		"Tester",
		ServerHarness.HENESYS,
		make_base_stats(),
		EQUIPMENT,
		ITEMS,
	)
	var inventory: Dictionary[int, Dictionary] = { }
	var tabs: Dictionary = session.character.inventory.tabs
	for tab: int in tabs:
		inventory[tab] = (tabs[tab] as Dictionary).duplicate(true)
	var stats := CharacterStats.from_data(session.character.stats.to_data())
	stats.compute_worn(inventory)
	return { "stats": stats, "inventory": inventory, "harness": harness, "session": session }


## Adds [param window] to a new screen-sized holder under [param test]
## (freed after the test) and waits two frames for it to lay out. Returns the
## holder.
static func show(test: GutTest, window: Control) -> Control:
	var screen: Control = test.add_child_autofree(make_screen())
	screen.add_child(window)
	await test.wait_process_frames(2)
	return screen


## The client's EXP table (the one the status bar and stat window read).
static func exp_table() -> ExpTableData:
	return load(ExpTableData.PATH) as ExpTableData


## A screen-sized, mouse-transparent holder (like the HUD's root) to add
## windows to.
static func make_screen() -> Control:
	var screen := Control.new()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.size = SCREEN
	return screen
