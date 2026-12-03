## The information windows: the channel window (ChannelWindow.tscn) with a
## world's channels, Character Info (CharacterInfoWindow.tscn) for your own
## and another character, the world map on Henesys, the Crafting Journal on
## each profession and the Cash Shop stage on its first tabs (no avatar
## look, so nothing animates).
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


func _pin(snapshot_name: String, window: Control, masks: Array[Rect2i] = []) -> void:
	var summary: String = "size %dx%d\n" % [window.size.x, window.size.y]
	assert_snapshot("ui/info_windows/" + snapshot_name, summary + UiHelpers.summarize(window, masks))


static func make_channels(count: int) -> Array:
	var channels: Array = []
	for index: int in count:
		channels.append({ "id": index, "name": "Scania-%d" % (index + 1), "load": index * 10 })
	return channels


func test_channel_window() -> void:
	var window: ChannelWindow = ChannelWindow.create()
	await UiFixtures.show(self, window)
	window.show_channels(0, make_channels(6), 2)
	await wait_process_frames(1)
	# A plain dialog: always centered (ui.md 177).
	assert_eq(window.position, ((UiFixtures.SCREEN - window.size) / 2.0).floor())
	assert_true(window.can_pick(0))
	_pin("channels_6", window)


func test_channel_window_grows_with_rows() -> void:
	var window: ChannelWindow = ChannelWindow.create()
	await UiFixtures.show(self, window)
	window.show_channels(0, make_channels(6), 0)
	var six: float = window.size.y
	window.show_channels(0, make_channels(20), 0)
	await wait_process_frames(1)
	assert_gt(window.size.y, six, "more rows, a taller window")
	_pin("channels_20", window)


func _info(own: bool) -> Dictionary:
	return {
		"character_id": 1 if own else 2,
		"name": "Tester" if own else "Friend",
		"level": 30,
		"job": 110,
		"fame": 7,
		"look": [],
		"items": [],
		"citizenship": "",
		"pet": { },
	}


func test_character_info_own_and_other() -> void:
	var window: CharacterInfoWindow = CharacterInfoWindow.create()
	await UiFixtures.show(self, window)
	window.show_info(_info(true), true)
	await wait_process_frames(1)
	assert_true(window.own)
	assert_true(UiHelpers.shows_text(window, "Tester"))
	_pin("character_info_own", window)
	window.show_info(_info(false), false)
	await wait_process_frames(1)
	assert_true(UiHelpers.shows_text(window, "Friend"))
	_pin("character_info_other", window)
	# The avatar animates: its stand frames step on.
	var avatar: Avatar = window.get_node(CharacterInfoWindow.AVATAR)
	var seen: Dictionary[int, bool] = { }
	for step: int in 20:
		window._process(0.1)
		seen[avatar.frame_index] = true
	assert_gt(seen.size(), 1, "the stand animation steps")


func test_world_map_on_henesys() -> void:
	var image: String = WorldMapWindow.find_image(ServerHarness.HENESYS)
	assert_false(image.is_empty(), "Henesys is on a world map")
	var window: WorldMapWindow = WorldMapWindow.create()
	await UiFixtures.show(self, window)
	window.show_map(image, ServerHarness.HENESYS)
	await wait_process_frames(1)
	assert_eq(window.image_name, image)
	# The current spot's ring and arrow animate by the clock: masked.
	_pin("world_map_henesys", window, [Rect2i(270, 340, 60, 90)])


func test_crafting_journal_per_profession() -> void:
	var window: CraftingWindow = CraftingWindow.create(0)
	window.mesos = 1234567
	await UiFixtures.show(self, window)
	# The saved tabs play the tab sound (live).
	for tab: UiTab in window.get_node(CraftingWindow.TABS).get_children():
		assert_true(tab.sound, tab.name)
	for profession: int in Crafting.PROFESSION_NAMES.size():
		window.show_profession(profession)
		await wait_process_frames(1)
		assert_eq(window.profession, profession)
		_pin("crafting_%d" % profession, window)


func test_cash_shop_stage() -> void:
	var stage: CashShopStage = CashShopStage.create()
	assert_not_null(stage, "the Cash Shop scene exists")
	stage.get_stats = func() -> CharacterStats:
		return _character["stats"]
	stage.get_inventory = func() -> Dictionary:
		return _character["inventory"]
	await UiFixtures.show(self, stage)
	stage.set_points(12345)
	await wait_process_frames(1)
	assert_true(UiHelpers.shows_text(stage, TextFormat.group_digits(12345)), "the balance")
	_pin("cash_shop_first_tab", stage)
	stage.select_tab(1)
	await wait_process_frames(1)
	assert_eq(stage.tab, 1)
	_pin("cash_shop_tab_1", stage)


## The item list's rows show their item's tooltip on hover: the row under a point gives its entry, and the tooltip
## shows the equip's own stats.
func test_character_item_list_rows_give_their_items() -> void:
	var list: CharacterItemList = CharacterItemList.create()
	var sword: Array = [1302000, 1, { "PAD": 21, "tuc": 7 }]
	list.items = [sword, 1040002, 1060002, 1072001]
	await UiFixtures.show(self, list)
	var rows: Control = list.get_node(CharacterItemList.ROWS)
	var first: Control = rows.get_child(0)
	var second: Control = rows.get_child(1)
	assert_eq(list.get_entry_at(first.position + Vector2(5, 5)), sword, "with its own stats")
	assert_eq(list.get_entry_at(second.position + Vector2(5, 5)), [1040002, 1])
	assert_eq(list.get_entry_at(Vector2(-10, -10)), [], "nothing outside the rows")
	var tips: Array[ItemToolTip] = []
	var layer: Control = add_child_autofree(UiFixtures.make_screen())
	ItemToolTip.update_hover(layer, tips, "", str(sword), sword, { }, null, false)
	assert_eq(tips.size(), 1, "the equip's tooltip")
	assert_eq(tips[0].instance, sword[2], "showing its real stats")


## The citizenship panel is part of the card: it moves with it, and it and the item list never show together (the
## user, live 2026-10-29).
func test_citizenship_panel_rides_with_the_card() -> void:
	var window: CharacterInfoWindow = CharacterInfoWindow.create()
	await UiFixtures.show(self, window)
	window.show_info(_info(true), true)
	var panel: CitizenshipInfoWindow = CitizenshipInfoWindow.create()
	panel.visible = false
	window.attach_side_panel(panel)
	var asked: Array = [0]
	window.citizenship_requested.connect(
		func() -> void:
			asked[0] += 1
			panel.visible = true,
	)
	var item_list: Control = window.get_node(^"ItemList")
	item_list.visible = true
	window.call(&"_on_button", "showCitizenship")
	assert_eq(asked[0], 1)
	assert_false(item_list.visible, "the item list makes way")
	var before: Vector2 = panel.global_position
	window.position += Vector2(40, 10)
	assert_eq(panel.global_position, before + Vector2(40, 10), "moves with the card")
	window.call(&"_on_button", "toggleItemlist")
	assert_true(item_list.visible)
	assert_false(panel.visible, "the panel makes way")
	window.call(&"_on_button", "showCitizenship")
	window.call(&"_on_button", "showCitizenship")
	assert_false(panel.visible, "the button closes it again")
	window.call(&"_on_button", "showCitizenship")
	window.visible = false
	assert_false(panel.visible, "closing the card (one Esc) closes it too")


## The HOUSE row shows the record's home name, "-" without one, in the town and grade values' font at the data's
## homeName points (characters.md "Citizenship" 6, v2.0.0).
func test_citizenship_panel_shows_the_house_name() -> void:
	var panel: CitizenshipInfoWindow = CitizenshipInfoWindow.create()
	await UiFixtures.show(self, panel)
	var records: Dictionary = {
		Citizenship.HENESYS: { "state": Citizenship.INACTIVE, "grade": 3, "contribution": 10, "home_name": "" },
		Citizenship.KERNING: { "state": Citizenship.ACTIVE, "grade": 2, "contribution": 700, "home_name": "Cozy Den" },
	}
	panel.set_records(records, 30)
	var layout: UiLayoutData = Assets.ui_layout(CitizenshipInfoWindow.UI_NAME)
	var houses: Array[String] = ["Cozy Den", "-"]
	for row: int in 2:
		var house: UiText = panel.get_node("Content/Row%d/Value3" % row)
		var town: UiText = panel.get_node("Content/Row%d/Value0" % row)
		assert_eq(house.text, houses[row], "the active town's row first")
		var at := Vector2(layout.get_vector("Citizenship/%s/vector:homeName" % ["active", "inactive"][row]))
		assert_eq(house.position, at)
		assert_eq(at, Vector2(181, [89, 177][row]))
		assert_eq(house.position.x, town.position.x, "aligned with the town value")
		assert_eq(house.font, town.font)
		assert_eq(house.font_size, town.font_size)
		assert_eq(house.color, town.color)
	_pin("citizenship_house_name", panel)


## The contribution gauge's hover text by state (characters.md "Citizenship" 8 "Gauge tooltip", v2.0.0).
func test_citizenship_gauge_tip_states() -> void:
	var record: Dictionary = { "state": Citizenship.ACTIVE, "grade": 2, "contribution": 1234 }
	var required: int = Citizenship.get_required_contribution(3)
	var level: int = Citizenship.get_required_level(3)
	assert_eq(CitizenshipInfoWindow.get_gauge_tip(record, 99), "1,234 / 3,500", "below the requirement")
	record["contribution"] = required
	assert_eq(
		CitizenshipInfoWindow.get_gauge_tip(record, level - 1),
		"Citizenship Grade can be raised by one Grade by visiting the Town Clerk at Lv. 22 or higher.",
		"the contribution met, the level short",
	)
	assert_false(Citizenship.can_promote(2, level - 1, required), "no grade-up icon with it")
	assert_eq(
		CitizenshipInfoWindow.get_gauge_tip(record, level),
		"Citizenship Grade can be raised by one Grade by visiting the Town Clerk.",
		"both met",
	)
	assert_true(Citizenship.can_promote(2, level, required), "the grade-up icon shows with it")
	record["grade"] = Citizenship.MAX_GRADE
	assert_eq(CitizenshipInfoWindow.get_gauge_tip(record, 99), "Maximum Citizen Grade reached.")
	record["grade"] = 0
	assert_eq(CitizenshipInfoWindow.get_gauge_tip(record, 99), "", "the next grade needs no contribution")
	assert_eq(CitizenshipInfoWindow.get_gauge_tip({ "state": Citizenship.NEVER, "grade": 2 }, 99), "", "never joined")


## Hovering a row's gauge shows the hover box (one line, as wide as its state's text); off the gauges it goes.
func test_citizenship_gauge_hover_shows_the_tip() -> void:
	var panel: CitizenshipInfoWindow = CitizenshipInfoWindow.create()
	await UiFixtures.show(self, panel)
	var records: Dictionary = {
		Citizenship.HENESYS: { "state": Citizenship.ACTIVE, "grade": Citizenship.MAX_GRADE, "contribution": 0 },
		Citizenship.KERNING: { "state": Citizenship.INACTIVE, "grade": 1, "contribution": 20 },
	}
	panel.set_records(records, 30)
	panel.call(&"_update_gauge_tip", Vector2(200, 77))
	var tip: TextToolTip = panel.get(&"_gauge_tip")
	assert_true(is_instance_valid(tip) and tip.visible, "the active row's gauge")
	var max_width: float = tip.size.x
	panel.call(&"_update_gauge_tip", Vector2(200, 165))
	assert_lt(tip.size.x, max_width, "the inactive row's shorter \"20 / 1,500\"")
	panel.call(&"_update_gauge_tip", Vector2(20, 20))
	assert_null(panel.get(&"_gauge_tip"), "off the gauges: no box")


## The context bar's Mesos box shows the character's mesos.
func test_cash_shop_shows_mesos() -> void:
	var stage: CashShopStage = CashShopStage.create()
	stage.get_stats = func() -> CharacterStats:
		return _character["stats"]
	stage.get_inventory = func() -> Dictionary:
		return _character["inventory"]
	await UiFixtures.show(self, stage)
	stage.set_mesos(1234567)
	assert_eq((stage.get_node(^"context/Mesos") as UiText).text, "1,234,567")
	assert_eq((stage.get_node(^"context/MesosLabel") as UiText).text, "Mesos")


## The preview's zoom magnifies the character on both axes: the avatar's own scale is its facing, so the
## magnification rides on the parent ([method CashShopStage._show_zoom]).
func test_cash_shop_zoom_magnifies_both_axes() -> void:
	var stage: CashShopStage = CashShopStage.create()
	stage.get_stats = func() -> CharacterStats:
		return _character["stats"]
	stage.get_inventory = func() -> Dictionary:
		return _character["inventory"]
	await UiFixtures.show(self, stage)
	var preview: Control = stage.get_node(^"preview")
	var magnify: Control = preview.get_node(^"Magnify")
	assert_false(magnify.visible, "the zoom starts closed")
	(preview.get_node(^"button_zoom") as BaseButton).pressed.emit()
	await wait_process_frames(2)
	assert_true(stage.zoomed)
	assert_true(magnify.visible, "the zoom frame opens")
	var copy: Avatar = magnify.get_node(^"Zoom/Avatar")
	assert_eq(absf(copy.scale.x), 1.0, "the avatar keeps its facing scale")
	var magnified: Vector2 = copy.get_global_transform().get_scale().abs()
	assert_almost_eq(magnified.x, magnified.y, 0.01, "square, not stretched on one axis")
	assert_almost_eq(magnified.x, CashShopStage.MAGNIFY_SCALE, 0.01)


## The wheel flips the catalog's pages (live), stopping at the ends.
func test_cash_shop_wheel_flips_pages() -> void:
	var stage: CashShopStage = CashShopStage.create()
	stage.get_stats = func() -> CharacterStats:
		return _character["stats"]
	stage.get_inventory = func() -> Dictionary:
		return _character["inventory"]
	await UiFixtures.show(self, stage)
	assert_gt(stage.get_page_count(), 1, "precondition: more than one page")
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	stage.call(&"_gui_input", wheel)
	assert_eq(stage.page, 1, "down: the next page")
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	stage.call(&"_gui_input", wheel)
	stage.call(&"_gui_input", wheel)
	assert_eq(stage.page, 0, "up: back, stopping at the first")


## The grade update (characters.md 5 "Grade update (71) layout"): no town line, the body from (64, 72), and each badge
## label over its bold value.
func test_grade_update_layout() -> void:
	var window: CitizenshipContractWindow = CitizenshipContractWindow.create(Citizenship.CONTRACT_GRADE_UPDATE)
	window.town = Citizenship.HENESYS
	window.grade = 3
	window.clerk_name = "Arthur"
	await UiFixtures.show(self, window)
	assert_false((window.get_node(^"Content/Town") as CanvasItem).visible)
	var values: Array[String] = []
	for index: int in 3:
		var label: UiText = window.get_node("Content/Grade/Line%d" % index)
		var value: UiText = window.get_node("Content/Grade/Value%d" % index)
		assert_eq(value.position, label.position + Vector2(0, 13))
		values.append(value.text)
	assert_eq(values, ["Henesys", "Arthur", "Helpful Stranger"])
	assert_eq((window.get_node(^"Content/Grade/Line0") as UiText).position, Vector2(155, 180))


## The renunciation's terms run past the 5 rows: the wheel anywhere over the contract and the bar's arrow scroll them.
func test_contract_terms_scroll() -> void:
	var window: CitizenshipContractWindow = CitizenshipContractWindow.create(Citizenship.CONTRACT_RENUNCIATION)
	window.town = Citizenship.HENESYS
	await UiFixtures.show(self, window)
	await wait_seconds(1.5)
	var bar: UiScrollBar = window.get_node(CitizenshipContractWindow.SCROLL)
	assert_true(bar.visible and bar.is_scrollable(), "more terms than rows")
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.position = Vector2(200, 220)
	wheel.global_position = wheel.position
	_push_notch(window, wheel)
	await wait_process_frames(1)
	assert_eq(bar.first, 1, "the wheel over the terms steps a row")
	var first_piece: UiText = window.get_node(^"Content/Terms").get_child(2)
	assert_false(first_piece.visible, "the first row scrolled out")
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	_push_notch(window, wheel)
	await wait_process_frames(1)
	assert_eq(bar.first, 0)
	assert_true(first_piece.visible)
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = bar.get_global_rect().end - Vector2(7, 3)
	click.global_position = click.position
	window.get_viewport().push_input(click)
	click = click.duplicate()
	click.pressed = false
	window.get_viewport().push_input(click)
	await wait_process_frames(1)
	assert_eq(bar.first, 1, "the next arrow steps a row")
	assert_false(first_piece.visible)


## A wheel notch as the OS sends it: the press and its release.
func _push_notch(window: Control, wheel: InputEventMouseButton) -> void:
	window.get_viewport().push_input(wheel)
	var release: InputEventMouseButton = wheel.duplicate()
	release.pressed = false
	window.get_viewport().push_input(release)


## The count edit's rect reaches under the + button; the buttons sit above it, so the whole + takes clicks.
func test_crafting_buttons_sit_above_the_count_edit() -> void:
	var window: CraftingWindow = CraftingWindow.create(0)
	await UiFixtures.show(self, window)
	var edit_index: int = window.get_node(CraftingWindow.COUNT_EDIT).get_index()
	for button_name: String in CraftingWindow.BUTTON_NAMES:
		assert_gt(window.get_node(NodePath(button_name)).get_index(), edit_index, button_name)


## The result's count draws over its icon.
func test_crafting_result_count_draws_over_the_icon() -> void:
	var window: CraftingWindow = CraftingWindow.create(0)
	await UiFixtures.show(self, window)
	var icon_index: int = window.get_node(CraftingWindow.RESULT_ICON).get_index()
	assert_gt(window.get_node(CraftingWindow.RESULT_COUNT).get_index(), icon_index)


## The card's item tooltips check requirements against the viewer's own stats, not none.
func test_character_card_tooltips_use_the_viewer_stats() -> void:
	var window: CharacterInfoWindow = CharacterInfoWindow.create()
	var stats := CharacterStats.new()
	window.stats = stats
	await UiFixtures.show(self, window)
	var list: CharacterItemList = window.get_node(^"ItemList")
	assert_eq(list.stats, stats, "given on opening")
	var other := CharacterStats.new()
	window.stats = other
	assert_eq(list.stats, other, "and on a later change")
