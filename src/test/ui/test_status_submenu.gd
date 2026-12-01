## The status bar's Shortcut popup (ui/status_submenu.gd; ui-windows.md 71, v2.0.0): CW's 12 entries with Character
## Info first, Guild hidden with its gap closed (assumed), and the keys skipping it.
extends "res://test/fixtures/cw_test.gd"

const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")

const SHOWN: Array[String] = [
	"CharacterInfo",
	"Item",
	"Equip",
	"Stat",
	"Skill",
	"Party",
	"Quest",
	"Crafting",
	"Messenger",
	"Comm",
	"Mailbox",
]

var bar: StatusBar
var submenu: StatusSubmenu
var chosen: Array[String] = []


func before_each() -> void:
	bar = StatusBar.create()
	await UiFixtures.show(self, bar)
	submenu = bar.submenu
	chosen.clear()
	submenu.entry_chosen.connect(
		func(menu: String, entry: String) -> void:
			chosen.append(menu + "/" + entry),
	)


func entry_button(entry_name: String) -> TextureButton:
	return bar.get_piece("submenu").get_node("shortcut/button_" + entry_name)


func press(keycode: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.pressed = true
	submenu.call(&"_handle_key", key)


func test_the_data_holds_cws_twelve_entries_in_order() -> void:
	var names: Array[String] = []
	for path: String in bar.layout.order:
		if path.begins_with("submenu/shortcut/button:"):
			names.append(path.get_slice(":", 1))
	var expected: Array[String] = SHOWN.duplicate()
	expected.insert(6, "Guild")
	assert_eq(names, expected)


func test_guild_is_hidden_and_the_rest_close_the_gap() -> void:
	assert_true(StatusSubmenu.CLOSE_HIDDEN_ENTRY_GAPS, "the assumed layout")
	submenu.open("shortcut")
	assert_false(entry_button("Guild").is_visible_in_tree(), "guilds are off in CW's client")
	for index: int in SHOWN.size():
		var button: TextureButton = entry_button(SHOWN[index])
		assert_true(button.is_visible_in_tree(), SHOWN[index])
		assert_eq(button.position, Vector2(6, 24 + 26 * index), SHOWN[index])
	var root: Control = bar.get_piece("submenu")
	var bottom: TextureRect = root.get_node(^"Bottom")
	assert_eq(bottom.position.y + bottom.size.y, 26.0 * SHOWN.size() + 37.0, "a pitch shorter than the data's 349")


func test_every_shown_entry_runs_a_menu_function() -> void:
	for entry_name: String in SHOWN:
		assert_has(MenuActions.ENTRY_MENUS, "shortcut/" + entry_name)
	assert_does_not_have(MenuActions.ENTRY_MENUS, "shortcut/Guild")
	assert_eq(MenuActions.ENTRY_MENUS["shortcut/CharacterInfo"], MenuActions.CHARACTER_INFO)


func test_the_keys_skip_the_hidden_entry() -> void:
	submenu.open("shortcut")
	for step: int in 6:
		press(KEY_DOWN)
	press(KEY_ENTER)
	assert_eq(chosen, ["shortcut/Quest"] as Array[String], "Party's next entry is Quest")
	submenu.open("shortcut")
	press(KEY_UP)
	press(KEY_ENTER)
	assert_eq(chosen.back(), "shortcut/Mailbox", "Up wraps to the last entry")
	submenu.open("shortcut")
	for step: int in SHOWN.size():
		press(KEY_DOWN)
	press(KEY_ENTER)
	assert_eq(chosen.back(), "shortcut/CharacterInfo", "a full round: back on the first entry")
	assert_does_not_have(chosen, "shortcut/Guild")


func test_left_and_right_switch_popups_at_the_first_entry() -> void:
	submenu.open("shortcut")
	press(KEY_DOWN)
	press(KEY_LEFT)
	assert_eq(submenu.shown, "menu")
	press(KEY_RIGHT)
	assert_eq(submenu.shown, "shortcut")
	press(KEY_ENTER)
	assert_eq(chosen, ["shortcut/CharacterInfo"] as Array[String])
