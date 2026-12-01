## The tooltips (ui/item_tool_tip.gd, ui/skill_tool_tip.gd, ui/ui_tool_tip.gd):
## an item tooltip per item kind as the fixture character sees it, the
## inventory's equip comparison pair, skill tooltips at a few levels and a
## plain text tooltip.
extends "res://test/fixtures/cw_test.gd"

const UiHelpers: GDScript = preload("res://test/ui/ui_helpers.gd")
const UiFixtures: GDScript = preload("res://test/ui/ui_fixtures.gd")
## Item → snapshot name: an equip in the inventory, a worn weapon, potions,
## a scroll, arrows, etc items, a chair and a pet.
const ITEM_CASES: Dictionary[int, String] = {
	1442000: "polearm",
	2000000: "red_potion",
	2010000: "apple",
	2040801: "scroll",
	2060000: "arrows",
	4000000: "etc",
	3010000: "chair",
	5000000: "pet",
}

var _character: Dictionary


func before_all() -> void:
	super()
	UiFixtures.redirect_options()
	_character = UiFixtures.make_character()


func after_all() -> void:
	UiFixtures.restore_options()


func _show(tip: Control) -> Control:
	var screen: Control = add_child_autofree(UiFixtures.make_screen())
	screen.add_child(tip)
	await wait_process_frames(2)
	return tip


## The inventory entry [item id, count, data] of [param item_id] in the
## fixture character's inventory (a worn item when [param worn]).
func _entry(item_id: int, worn: bool = false) -> Array:
	var inventory: Dictionary = _character["inventory"]
	for tab: int in inventory:
		for slot: int in inventory[tab]:
			var entry: Array = inventory[tab][slot]
			if int(entry[0]) == item_id and (slot < 0) == worn:
				return entry
	return [item_id, 1, { }]


func test_item_tool_tip_per_kind() -> void:
	for item_id: int in ITEM_CASES:
		var entry: Array = _entry(item_id)
		var data: Dictionary = { }
		if entry.size() > 2:
			data = entry[2]
		var tip: ItemToolTip = ItemToolTip.show_item(Assets.item(item_id), data, _character["stats"])
		await _show(tip)
		assert_gt(tip.size.x, 0.0, "%d has a width" % item_id)
		var summary: String = "size %dx%d\n" % [tip.size.x, tip.size.y]
		assert_snapshot("ui/tool_tips/item_" + ITEM_CASES[item_id], summary + UiHelpers.summarize(tip))


func test_item_tool_tip_names_the_item() -> void:
	var tip: ItemToolTip = ItemToolTip.show_item(Assets.item(2000000), { }, _character["stats"])
	await _show(tip)
	assert_true(UiHelpers.shows_text(tip, Assets.item(2000000).item_name), "the name line")


func test_worn_weapon_tool_tip() -> void:
	var entry: Array = _entry(1302000, true)
	assert_gt(entry.size(), 2, "the worn sword carries its stats")
	var tip: ItemToolTip = ItemToolTip.show_item(Assets.item(1302000), entry[2], _character["stats"])
	await _show(tip)
	assert_snapshot("ui/tool_tips/item_worn_sword", UiHelpers.summarize(tip))


func test_inventory_compare_pair() -> void:
	# An equip hovered in the inventory shows the worn item of its slot to the
	# right (ui-drawing.md 6); here a spare sword against the worn one.
	var screen: Control = add_child_autofree(UiFixtures.make_screen())
	var tips: Array[ItemToolTip] = []
	var spare: Array = [1302000, 1, { }]
	var key: String = ItemToolTip.update_hover(
		screen,
		tips,
		"",
		"spare",
		spare,
		_character["inventory"],
		_character["stats"],
		true,
	)
	await wait_process_frames(2)
	assert_eq(key, "spare")
	assert_eq(tips.size(), 2, "the hovered item and the worn one")
	assert_eq(tips[1].position.x, tips[0].position.x + tips[0].size.x, "side by side")
	assert_snapshot("ui/tool_tips/compare_pair", UiHelpers.summarize(screen))
	ItemToolTip.update_hover(screen, tips, key, "", [], { }, null, false)
	await wait_process_frames(1)
	assert_eq(tips.size(), 0, "an empty entry hides them")


func test_skill_tool_tips() -> void:
	# Iron Body unlearned and learned, and Sword Mastery maxed.
	for case: Array in [[1001000, 0], [1001000, 3], [1100000, 20]]:
		var skill: SkillData = Assets.skill(case[0])
		assert_not_null(skill, "skill %d converted" % case[0])
		var tip: SkillToolTip = SkillToolTip.show_skill(skill, case[1])
		await _show(tip)
		var summary: String = "size %dx%d\n" % [tip.size.x, tip.size.y]
		assert_snapshot("ui/tool_tips/skill_%d_level_%d" % case, summary + UiHelpers.summarize(tip))


func test_buff_skill_tool_tip() -> void:
	# A buff icon's tooltip: the name, icon and description only (Iron Body).
	var tip: SkillToolTip = SkillToolTip.show_skill(Assets.skill(1001000), 0, false)
	await _show(tip)
	assert_false(UiHelpers.shows_text(tip, "Level"), "no level blocks")
	assert_eq(tip.get_node(^"Separator").get_child_count(), 0, "no separator")
	var summary: String = "size %dx%d
" % [tip.size.x, tip.size.y]
	assert_snapshot("ui/tool_tips/skill_buff", summary + UiHelpers.summarize(tip))


func test_text_tool_tip() -> void:
	var tip: UiToolTip = UiToolTip.show_text("Consolidate Items")
	await _show(tip)
	assert_true(UiHelpers.shows_text(tip, "Consolidate Items"))
	var summary: String = "size %dx%d\n" % [tip.size.x, tip.size.y]
	assert_snapshot("ui/tool_tips/text", summary + UiHelpers.summarize(tip))


## The expiry line is a centered header line under the name (ui-drawing.md "Expiry line"), not at the bottom: an
## item's moves its icon block and description down 16 px, an equip's its icon block down a line.
func test_usable_until_is_a_header_line() -> void:
	var expire: Dictionary = { CashShopRules.EXPIRE_KEY: 1_800_000_000_000 }
	for item_id: int in [2000000, 1302000]:
		# The same stats both times (an empty data shows the template's).
		var undated: Dictionary = { CashShopRules.EXPIRE_KEY: 0 }
		var plain: ItemToolTip = await _show(ItemToolTip.show_item(Assets.item(item_id), undated, _character["stats"]))
		var dated: ItemToolTip = await _show(ItemToolTip.show_item(Assets.item(item_id), expire, _character["stats"]))
		var line: String = ""
		for row: String in UiHelpers.summarize(dated).split("\n"):
			if row.contains("Usable Until"):
				line = row
		assert_ne(line, "", "%d shows its expiry" % item_id)
		var y: int = int(line.get_slice(" ", 0).get_slice(",", 1))
		assert_lt(y, 40, "%d: the expiry sits in the header (%s)" % [item_id, line])
		assert_gt(dated.size.y, plain.size.y, "%d: the line adds height" % item_id)


## An NPC shop row's citizenship need adds the footer under the box (ui-drawing.md "Shop item tooltip footer"); an
## equipment row still shows its template's stats.
func test_citizenship_footer() -> void:
	var need: Dictionary = { ItemToolTip.CITIZEN_KEY: [Citizenship.HENESYS, 5] }
	var plain: ItemToolTip = await _show(ItemToolTip.show_item(Assets.item(2040801), { }, _character["stats"]))
	var footed: ItemToolTip = await _show(ItemToolTip.show_item(Assets.item(2040801), need, _character["stats"]))
	var wanted: String = ItemToolTip.CITIZEN_LINE % ["Henesys", Citizenship.get_grade_name(5)]
	assert_true(
		Array(UiHelpers.visible_texts(footed)).any(
			func(text: String) -> bool:
				return wanted.begins_with(text) and text.length() > 10,
		),
		"the requirement line",
	)
	assert_gt(footed.size.y, plain.size.y)
	var bare: ItemToolTip = await _show(ItemToolTip.show_item(Assets.item(1442000), { }, _character["stats"]))
	var equip: ItemToolTip = await _show(ItemToolTip.show_item(Assets.item(1442000), need, _character["stats"]))
	for text: String in UiHelpers.visible_texts(bare):
		if text.begins_with("+"):
			assert_has(UiHelpers.visible_texts(equip), text, "the template's stats stay")


## A text box near the window's edge stays inside it, in a scaled layer too (the HUD's).
func test_text_box_stays_on_screen() -> void:
	var layer: CanvasLayer = add_child_autofree(CanvasLayer.new())
	layer.scale = Vector2(2, 2)
	var host := Control.new()
	layer.add_child(host)
	var tip := TextToolTip.new()
	host.add_child(tip)
	var screen: Rect2 = layer.get_final_transform().affine_inverse() * get_viewport().get_visible_rect()
	# The headless window is small: a short box (26 px at least) still fits it.
	tip.show_name("1", screen.end - Vector2(5, 5), Vector2(20, 0))
	assert_lte(tip.global_position.x + tip.size.x, screen.end.x, "inside on the right")
	assert_lte(tip.global_position.y + tip.size.y, screen.end.y, "inside at the bottom")
	assert_gte(tip.global_position.x, screen.position.x)


## A non-equip item's flags share one comma-separated line (live: Adventurer's Journal - Page 2).
func test_item_flags_share_a_line() -> void:
	var tip: ItemToolTip = await _show(ItemToolTip.show_item(Assets.item(2430048), { }, _character["stats"]))
	var flags: Array = Array(UiHelpers.visible_texts(tip)).filter(
		func(text: String) -> bool:
			return text.contains("Untradable") or text.contains("Quest Item"),
	)
	assert_eq(flags.size(), 1, "one line")
	assert_string_contains(str(flags[0]), ", ")


## A ". , : ;" between digits is no break: "1.5x" stays whole.
func test_wrap_keeps_a_decimal_number_whole() -> void:
	var font: Font = Assets.ui_font(12)
	var text: String = "increased by 1.5x"
	var width: float = font.get_string_size("increased by 1.", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x - 1.0
	var lines: Array[Array] = UiRichText.wrap(text, Color.WHITE, font, 12, width)
	assert_eq(String((lines[-1] as Array)[0][0]), "1.5x")


## In a layer drawn at twice the size (the HUD at 2x UI) a mouse event's window point is brought into the layer's
## own pixels before a text tooltip opens there (else it lands twice as far out).
func test_a_mouse_point_is_brought_into_a_scaled_layer() -> void:
	var layer := CanvasLayer.new()
	layer.scale = Vector2(2, 2)
	add_child_autofree(layer)
	var host := Control.new()
	host.position = Vector2(30, 10)
	layer.add_child(host)
	await wait_process_frames(1)
	assert_eq(TextToolTip.get_cursor(host, Vector2(400, 200)), Vector2(200, 100))
	var plain: Control = add_child_autofree(Control.new())
	assert_eq(TextToolTip.get_cursor(plain, Vector2(400, 200)), Vector2(400, 200), "no scale: the same point")
