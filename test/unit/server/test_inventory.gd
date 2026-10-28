## Inventory (server/inventory.gd; items.md 7, 11, "Equipment" 1): adding with stacks up to
## slot_max, taking by slot and by item, moving (merge / swap), Gather and Sort, worn equipment
## at negative slots and expanded tabs.
extends "res://test/fixtures/cw_test.gd"

const RED_POTION: int = 2000000
const ORANGE_POTION: int = 2000001
const WHITE_POTION: int = 2000002
const SNAIL_SHELL: int = 4000000
const SWORD: int = 1302000
const SHIRT: int = 1040002
const USE: int = ItemData.Tab.USE
const ETC: int = ItemData.Tab.ETC
const EQUIP: int = ItemData.Tab.EQUIP


func slot_max_of(item_id: int) -> int:
	return 200 if item_id == SNAIL_SHELL else 100


## Six empty tabs: 30 slots each, the Cash and Deco tabs every slot (150; the user, live 2026-10-28).
func test_new_inventory_has_six_empty_tabs() -> void:
	var inventory := Inventory.new()
	assert_eq(inventory.tabs.keys(), [1, 2, 3, 4, 5, 6])
	for tab: int in inventory.tabs:
		assert_eq(inventory.tabs[tab], { })
		var full: bool = tab in [ItemData.Tab.CASH, ItemData.Tab.DECO]
		assert_eq(inventory.get_slot_count(tab), 150 if full else 30)
	assert_eq(Inventory.MAX_SLOTS, 150)


func test_add_fills_stacks_then_free_slots() -> void:
	var inventory := Inventory.new()
	assert_eq(inventory.add(RED_POTION, 150, 100), { 1: [RED_POTION, 100], 2: [RED_POTION, 50] })
	assert_eq(inventory.add(RED_POTION, 60, 100), { 2: [RED_POTION, 100], 3: [RED_POTION, 10] })
	assert_eq(inventory.count_item(RED_POTION), 210)
	assert_true(inventory.has(RED_POTION))
	assert_false(inventory.has(ORANGE_POTION))


func test_add_skips_other_items_and_takes_the_lowest_free_slot() -> void:
	var inventory := Inventory.new()
	inventory.add(RED_POTION, 1, 100)
	inventory.add(ORANGE_POTION, 1, 100)
	inventory.take(USE, 1, 1)
	assert_eq(inventory.add(WHITE_POTION, 5, 100), { 1: [WHITE_POTION, 5] })


func test_add_that_does_not_fit_adds_nothing() -> void:
	var inventory := Inventory.new()
	assert_eq(inventory.add(SNAIL_SHELL, 30 * 200 - 10, 200).size(), 30)
	assert_eq(inventory.add(SNAIL_SHELL, 11, 200), { }, "only 10 fit")
	assert_eq(inventory.count_item(SNAIL_SHELL), 30 * 200 - 10)
	assert_eq(inventory.add(SNAIL_SHELL, 10, 200), { 30: [SNAIL_SHELL, 200] })
	assert_eq(inventory.get_free_slot(ETC), 0, "full")


func test_equipment_takes_one_slot_each_with_its_stats() -> void:
	var inventory := Inventory.new()
	var stats: Dictionary = { "incPAD": 17, "tuc": 7 }
	var changed: Dictionary = inventory.add(SWORD, 2, 100, stats)
	assert_eq(changed, { 1: [SWORD, 1, stats], 2: [SWORD, 1, stats] })
	stats["incPAD"] = 99
	assert_eq(inventory.tabs[EQUIP][1][2]["incPAD"], 17, "each slot keeps its own copy")


func test_pets_get_their_own_record() -> void:
	var inventory := Inventory.new()
	var changed: Dictionary = inventory.add(5000000, 1, 1)
	var slot: Array = changed[1]
	assert_eq(slot.size(), 3)
	assert_eq(slot[2]["level"], 1)
	assert_eq(slot[2]["closeness"], 0)
	assert_false(slot[2]["summoned"])


func test_expanded_tab_has_more_slots() -> void:
	var inventory := Inventory.new()
	inventory.slot_counts[ETC] = 35
	assert_eq(inventory.get_slot_count(ETC), 35)
	assert_eq(inventory.add(SNAIL_SHELL, 35 * 200, 200).size(), 35)


func test_take_from_a_slot() -> void:
	var inventory := Inventory.new()
	inventory.add(RED_POTION, 10, 100)
	assert_eq(inventory.take(USE, 1, 3), [RED_POTION, 3])
	assert_eq(inventory.tabs[USE][1], [RED_POTION, 7])
	assert_eq(inventory.take(USE, 1, 0), [RED_POTION, 1], "at least one")
	assert_eq(inventory.take(USE, 1, 50), [RED_POTION, 6], "at most the stack")
	assert_false(inventory.tabs[USE].has(1))
	assert_eq(inventory.take(USE, 1, 1), [], "empty slot")


func test_take_keeps_the_rest_of_a_stacks_data() -> void:
	var inventory := Inventory.new()
	inventory.tabs[USE][4] = [RED_POTION, 5, { "expire": 99 }]
	assert_eq(inventory.take(USE, 4, 2), [RED_POTION, 2])
	assert_eq(inventory.tabs[USE][4], [RED_POTION, 3, { "expire": 99 }])


func test_take_item_takes_lowest_slots_first() -> void:
	var inventory := Inventory.new()
	inventory.add(RED_POTION, 250, 100)
	assert_eq(inventory.take_item(RED_POTION, 120), { 1: [RED_POTION, 0], 2: [RED_POTION, 80] })
	assert_eq(inventory.count_item(RED_POTION), 130)


func test_take_item_takes_nothing_when_short() -> void:
	var inventory := Inventory.new()
	inventory.add(RED_POTION, 5, 100)
	assert_eq(inventory.take_item(RED_POTION, 6), { })
	assert_eq(inventory.take_item(RED_POTION, 0), { })
	assert_eq(inventory.count_item(RED_POTION), 5)


func test_count_item_ignores_worn_equipment() -> void:
	var inventory := Inventory.new()
	inventory.tabs[EQUIP][-11] = [SWORD, 1, { }]
	inventory.tabs[EQUIP][3] = [SWORD, 1, { }]
	assert_eq(inventory.count_item(SWORD), 1)
	assert_true(inventory.has(SWORD))


func test_get_equipped_lists_negative_slots_of_equip_and_deco() -> void:
	var inventory := Inventory.new()
	inventory.tabs[EQUIP][-11] = [SWORD, 1, { }]
	inventory.tabs[EQUIP][-5] = [SHIRT, 1, { }]
	inventory.tabs[EQUIP][2] = [SWORD, 1, { }]
	inventory.tabs[ItemData.Tab.DECO][-101] = [1702000, 1, { }]
	var equipped: Dictionary = inventory.get_equipped()
	var positions: Array = equipped.keys()
	positions.sort()
	assert_eq(positions, [-101, -11, -5])


func test_get_free_slot_skips_taken() -> void:
	var inventory := Inventory.new()
	inventory.add(RED_POTION, 1, 100)
	assert_eq(inventory.get_free_slot(USE), 2)
	assert_eq(inventory.get_free_slot(USE, [2, 3]), 4)


func test_move_to_an_empty_slot() -> void:
	var inventory := Inventory.new()
	inventory.add(RED_POTION, 5, 100)
	assert_eq(inventory.move(USE, 1, 9, 100), { 1: [RED_POTION, 0], 9: [RED_POTION, 5] })
	assert_eq(inventory.tabs[USE], { 9: [RED_POTION, 5] })


func test_move_merges_the_same_item_up_to_slot_max() -> void:
	var inventory := Inventory.new()
	inventory.tabs[USE][1] = [RED_POTION, 70]
	inventory.tabs[USE][2] = [RED_POTION, 50]
	assert_eq(inventory.move(USE, 1, 2, 100), { 1: [RED_POTION, 20], 2: [RED_POTION, 100] })
	assert_eq(inventory.move(USE, 1, 2, 100), { }, "the target is full")
	inventory.tabs[USE][3] = [RED_POTION, 5]
	assert_eq(inventory.move(USE, 3, 1, 100), { 3: [RED_POTION, 0], 1: [RED_POTION, 25] })
	assert_false(inventory.tabs[USE].has(3))


func test_move_swaps_different_items() -> void:
	var inventory := Inventory.new()
	inventory.tabs[USE][1] = [RED_POTION, 7]
	inventory.tabs[USE][2] = [ORANGE_POTION, 3]
	assert_eq(inventory.move(USE, 1, 2, 100), { 1: [ORANGE_POTION, 3], 2: [RED_POTION, 7] })


func test_stacks_with_data_swap_instead_of_merging() -> void:
	var inventory := Inventory.new()
	inventory.tabs[USE][1] = [RED_POTION, 7, { "expire": 5 }]
	inventory.tabs[USE][2] = [RED_POTION, 3]
	var changed: Dictionary = inventory.move(USE, 1, 2, 100)
	assert_eq(changed, { 1: [RED_POTION, 3], 2: [RED_POTION, 7, { "expire": 5 }] })


func test_slot_max_one_never_merges() -> void:
	var inventory := Inventory.new()
	inventory.tabs[USE][1] = [RED_POTION, 1]
	inventory.tabs[USE][2] = [RED_POTION, 1]
	assert_eq(inventory.move(USE, 1, 2, 1), { 1: [RED_POTION, 1], 2: [RED_POTION, 1] }, "a swap")


func test_illegal_moves_change_nothing() -> void:
	var inventory := Inventory.new()
	inventory.add(RED_POTION, 5, 100)
	assert_eq(inventory.move(USE, 1, 1, 100), { }, "same slot")
	assert_eq(inventory.move(USE, 2, 3, 100), { }, "empty source")
	assert_eq(inventory.move(USE, 1, 0, 100), { }, "slot 0 (a drop is the server's job)")
	assert_eq(inventory.move(USE, 1, -11, 100), { }, "negative")
	assert_eq(inventory.move(USE, 1, 31, 100), { }, "past the tab")
	assert_eq(inventory.tabs[USE], { 1: [RED_POTION, 5] })


func make_scattered() -> Inventory:
	var inventory := Inventory.new()
	inventory.tabs[USE][2] = [WHITE_POTION, 30]
	inventory.tabs[USE][5] = [RED_POTION, 80]
	inventory.tabs[USE][7] = [WHITE_POTION, 90]
	inventory.tabs[USE][9] = [RED_POTION, 40]
	inventory.tabs[USE][12] = [ORANGE_POTION, 1, { "expire": 3 }]
	return inventory


## items.md 11: Gather merges stacks (in slot order) and packs them to the lowest slots.
func test_gather_merges_and_packs_in_slot_order() -> void:
	var inventory: Inventory = make_scattered()
	var changed: Dictionary = inventory.arrange(USE, false, slot_max_of)
	assert_eq(
		inventory.tabs[USE],
		{
			1: [WHITE_POTION, 100],
			2: [RED_POTION, 100],
			3: [WHITE_POTION, 20],
			4: [RED_POTION, 20],
			5: [ORANGE_POTION, 1, { "expire": 3 }],
		},
	)
	assert_eq(changed[7], [WHITE_POTION, 0], "emptied slots are reported")
	assert_eq(changed[12], [ORANGE_POTION, 0])
	assert_snapshot("server/inventory_gather", changed)


func test_sort_orders_by_item_id() -> void:
	var inventory: Inventory = make_scattered()
	inventory.arrange(USE, true, slot_max_of)
	assert_eq(
		inventory.tabs[USE],
		{
			1: [RED_POTION, 100],
			2: [RED_POTION, 20],
			3: [ORANGE_POTION, 1, { "expire": 3 }],
			4: [WHITE_POTION, 100],
			5: [WHITE_POTION, 20],
		},
	)


func test_arrange_keeps_worn_equipment() -> void:
	var inventory := Inventory.new()
	inventory.tabs[EQUIP][-11] = [SWORD, 1, { "incPAD": 17 }]
	inventory.tabs[EQUIP][4] = [SHIRT, 1, { }]
	inventory.tabs[EQUIP][2] = [SWORD, 1, { "incPAD": 16 }]
	inventory.arrange(EQUIP, true, slot_max_of)
	assert_eq(
		inventory.tabs[EQUIP],
		{ -11: [SWORD, 1, { "incPAD": 17 }], 1: [SHIRT, 1, { }], 2: [SWORD, 1, { "incPAD": 16 }] },
	)


## Sort is stable (B11): stacks of the same item that can't merge (equips with
## their own stats) keep their slot order.
func test_sort_keeps_equal_items_in_slot_order() -> void:
	var inventory := Inventory.new()
	inventory.tabs[EQUIP][6] = [SWORD, 1, { "incPAD": 18 }]
	inventory.tabs[EQUIP][2] = [SHIRT, 1, { }]
	inventory.tabs[EQUIP][4] = [SWORD, 1, { "incPAD": 16 }]
	inventory.tabs[EQUIP][9] = [SWORD, 1, { "incPAD": 17 }]
	inventory.arrange(EQUIP, true, slot_max_of)
	var pads: Array = []
	for slot: int in [2, 3, 4]:
		pads.append(int(inventory.tabs[EQUIP][slot][2]["incPAD"]))
	assert_eq(inventory.tabs[EQUIP][1][0], SHIRT, "by item id: the shirt first")
	assert_eq(pads, [16, 18, 17], "the swords in their old slot order (4, 6, 9)")
