## The input rule (2026-10-27: every text input keeps printable ASCII 32-126
## only, number inputs the digits 0-9, typed or pasted) on the shops' and
## items' inputs: the player shop "To Sell" dialog's three numbers, the
## Crafting Journal's count, the Cash Shop's three search boxes and its chat,
## and the admin dev tools (its search boxes, the quest value and the pet
## name). These pin the intended rule: an unfiltered input fails, naming
## where it is made.
extends "res://test/fixtures/cw_test.gd"

const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")
const Checks: GDScript = preload("res://test/ui/input_b_checks.gd")
const SELL_MADE: String = "ui/player_shop_sell_dialog.gd:56 (RoomChatLog.make_plain_input)"
const CASH_MADE: String = "ui/cash_shop_stage.gd"
## The dev tools' Character tab's own tabs.
## Where the dev tools' plain edits are made.
const DEV_MADE: String = "ui/dev_tools_window.gd"
const DEV_CHARACTER: String = "Panel/Box/Tabs/Character/Tabs/"

var _character: Dictionary


func before_all() -> void:
	super()
	UiFixtures.redirect_options()


func after_all() -> void:
	UiFixtures.restore_options()


## The "To Sell" dialog for 50 of a stackable item, the bundle check box on
## (so the items-per-bundle edit opens too).
func _open_sell() -> PlayerShopSellDialog:
	var dialog: PlayerShopSellDialog = PlayerShopSellDialog.ask(50, false)
	await UiFixtures.show(self, dialog)
	var check: UiCheckBox = dialog.get_node_or_null(^"Check")
	if check != null:
		check.clicked.emit()
		await wait_process_frames(1)
	return dialog


func _check_sell_edit(edit_name: String) -> void:
	var dialog: PlayerShopSellDialog = await _open_sell()
	var edit: LineEdit = dialog.get_node_or_null(edit_name) as LineEdit
	var where: String = "PlayerShopSellDialog %s, %s" % [edit_name, SELL_MADE]
	await Checks.check_edit(self, edit, where, true)


func test_player_shop_sell_number_accepts_only_digits() -> void:
	await _check_sell_edit("number")


func test_player_shop_sell_price_accepts_only_digits() -> void:
	await _check_sell_edit("price")


func test_player_shop_sell_count_per_bundle_accepts_only_digits() -> void:
	await _check_sell_edit("countPerBundle")


## The count clamps to 1 … the most craftable: plenty of every item and
## mesos lets any 4-digit count stand, so only the filter shows.
func test_crafting_window_count_accepts_only_digits() -> void:
	var window: CraftingWindow = CraftingWindow.create(0)
	window.mesos = 2000000000
	window.count_of = func(_item_id: int) -> int:
		return 1000000
	await UiFixtures.show(self, window)
	var edit: LineEdit = window.get_node_or_null(CraftingWindow.COUNT_EDIT) as LineEdit
	var where: String = "CraftingWindow count, ui/crafting_window.gd:418 (_make_count_edit)"
	await Checks.check_edit(self, edit, where, true)


func _open_cash_shop() -> CashShopStage:
	_character = UiFixtures.make_character()
	var stage: CashShopStage = CashShopStage.create()
	assert_not_null(stage, "the Cash Shop scene exists")
	if stage == null:
		return null
	stage.get_stats = func() -> CharacterStats:
		return _character["stats"]
	stage.get_inventory = func() -> Dictionary:
		return _character["inventory"]
	await UiFixtures.show(self, stage)
	return stage


func _cash_shop_edit(path: NodePath) -> LineEdit:
	var stage: CashShopStage = await _open_cash_shop()
	return stage.get_node_or_null(path) as LineEdit if stage != null else null


func test_cash_shop_catalog_search_accepts_only_ascii() -> void:
	var edit: LineEdit = await _cash_shop_edit(^"context/Search")
	var where: String = "CashShopStage catalog search (context/Search), %s:244" % CASH_MADE
	await Checks.check_edit(self, edit, where, false)


func test_cash_shop_locker_search_accepts_only_ascii() -> void:
	var edit: LineEdit = await _cash_shop_edit(^"cashLocker/Search")
	var where: String = "CashShopStage locker search (cashLocker/Search), %s:355" % CASH_MADE
	await Checks.check_edit(self, edit, where, false)


func test_cash_shop_item_inventory_search_accepts_only_ascii() -> void:
	var edit: LineEdit = await _cash_shop_edit(^"itemInven/Search")
	var where: String = "CashShopStage Item Inventory search (itemInven/Search), %s:355" % CASH_MADE
	await Checks.check_edit(self, edit, where, false)


func test_cash_shop_chat_accepts_only_ascii() -> void:
	var edit: LineEdit = await _cash_shop_edit(^"preview/ChatInput")
	var where: String = "CashShopStage chat (preview/ChatInput), %s:453" % CASH_MADE
	await Checks.check_edit(self, edit, where, false)


func _open_dev_tools() -> DevToolsWindow:
	var window: DevToolsWindow = DevToolsWindow.create()
	await UiFixtures.show(self, window)
	return window


func _dev_edit(window: DevToolsWindow, path: String) -> LineEdit:
	var edit: LineEdit = window.get_node_or_null(DEV_CHARACTER + path) as LineEdit
	if edit != null:
		Checks.reveal(edit)
		await wait_process_frames(2)
	return edit


static func _search_boxes(node: Node, found: Array[DevSearchBox]) -> void:
	for child: Node in node.get_children():
		if child is DevSearchBox:
			found.append(child)
		_search_boxes(child, found)


## Every DevSearchBox of the window (maps, mobs, NPCs, items, the look,
## buffs, quests…): names or ids, so ASCII.
func test_dev_tools_search_boxes_accept_only_ascii() -> void:
	var window: DevToolsWindow = await _open_dev_tools()
	var boxes: Array[DevSearchBox] = []
	_search_boxes(window, boxes)
	assert_gt(boxes.size(), 0, "DevToolsWindow has DevSearchBoxes")
	for box: DevSearchBox in boxes:
		var edit: LineEdit = box.get_node_or_null(^"Edit") as LineEdit
		if edit != null:
			Checks.reveal(edit)
			await wait_process_frames(2)
		var where: String = (
			"DevToolsWindow search box %s Edit, ui/dev_search_box.gd:26 (DevSearchBox.build)" % window.get_path_to(box)
		)
		await Checks.check_edit(self, edit, where, false)


## The quest's record value: a number (mob counts like "003").
func test_dev_tools_quest_value_accepts_only_digits() -> void:
	var window: DevToolsWindow = await _open_dev_tools()
	var edit: LineEdit = await _dev_edit(window, "Quests/List/value")
	var where: String = "DevToolsWindow Character > Quests value, %s:244 (LineEdit.new)" % DEV_MADE
	await Checks.check_edit(self, edit, where, true)


func test_dev_tools_pet_name_accepts_only_ascii() -> void:
	var window: DevToolsWindow = await _open_dev_tools()
	var edit: LineEdit = await _dev_edit(window, "Pet/List/pet_name")
	var where: String = "DevToolsWindow Character > Pet pet_name, %s:255 (LineEdit.new)" % DEV_MADE
	await Checks.check_edit(self, edit, where, false)


## Craft All shows the most craftable at once, and while crafting the count box takes no input but keeps its look
## (editable, so its text isn't grayed; the user, live 2026-10-28).
func test_crafting_count_on_craft_all_and_while_crafting() -> void:
	var window: CraftingWindow = CraftingWindow.create(0)
	window.mesos = 2000000000
	window.levels = { Crafting.get_skill(0): 10 }
	window.count_of = func(_item_id: int) -> int:
		return 1000000
	await UiFixtures.show(self, window)
	window.show_profession(0)
	var edit: LineEdit = window.get_node(CraftingWindow.COUNT_EDIT) as LineEdit
	var asked: Array = []
	window.craft_requested.connect(
		func(_profession: int, _key: int, _additive: bool, count: int) -> void:
			asked.append(count),
	)
	window.call(&"_on_button", "craftAll")
	assert_eq(asked, [-1], "Craft All asks for everything")
	assert_eq(edit.text, str(Crafting.MAX_COUNT), "the box shows the count at once")
	window.crafting = true
	window.refresh()
	assert_true(edit.editable, "not grayed")
	assert_eq(edit.focus_mode, Control.FOCUS_NONE, "no keys")
	assert_eq(edit.mouse_filter, Control.MOUSE_FILTER_IGNORE, "no clicks")
	window.crafting = false
	window.refresh()
	assert_eq(edit.mouse_filter, Control.MOUSE_FILTER_STOP)


## The recipe list's entries show their item's tooltip; the blue result bar doesn't (the user, live 2026-10-29).
func test_crafting_entries_show_item_tooltips() -> void:
	var window: CraftingWindow = CraftingWindow.create(0)
	window.levels = { Crafting.get_skill(0): 1 }
	var layer := Control.new()
	add_child_autofree(layer)
	window.tool_tip_layer = layer
	await UiFixtures.show(self, window)
	window.show_profession(0)
	var first: CraftingEntry = null
	for entry: CraftingEntry in window.find_children("*", "CraftingEntry", true, false):
		if entry.item_id != 0:
			first = entry
			break
	assert_not_null(first, "an entry with an item")
	var over: Vector2 = first.get_global_rect().get_center()
	window.call(&"_update_item_tip", true, over)
	assert_eq(layer.get_child_count(), 1, "the item's tooltip")
	window.call(&"_update_item_tip", true, Vector2(-100, -100))
	assert_eq(
		layer.get_children().filter(
			func(tip: Node) -> bool:
				return not tip.is_queued_for_deletion(),
		).size(),
		0,
	)
