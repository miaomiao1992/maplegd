## The inventory on the server: item moves and merges, Gather / Sort, equipping and unequipping
## (server_equipment.gd) and scrolling (server_scrolls.gd, global randi seeded).
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

const RED_POTION: int = 2000000
const ORANGE_POTION: int = 2000001
const SWORD: int = 1302000
const HELMET: int = 1002001
const SHIELD: int = 1092000
const TOP: int = 1040002
const BOTTOM: int = 1060002
const OVERALL: int = 1050000
const TWO_HANDED_SWORD: int = 1402000
## Helmet scrolls: HP +10 at 100 %, accuracy +2 at 60 %; a one-handed sword scroll.
const HELMET_HP_SCROLL: int = 2040004
const HELMET_ACC_SCROLL: int = 2040001
const SWORD_SCROLL: int = 2043001
## A GM job: every equip's requirements pass.
const GM_JOB: int = 900

var harness: Harness


func before_each() -> void:
	seed(13)
	harness = Harness.new()


func _move(session: ClientSession, tab: int, source: int, destination: int) -> Array[Dictionary]:
	harness.send(session, InventoryPackets.item_move(tab, source, destination, -1))
	return harness.step(session)


func test_move_to_an_empty_slot() -> void:
	var session: ClientSession = harness.join("Mover", Helpers.HENESYS, null, [], { RED_POTION: 5 })
	var replies: Array[Dictionary] = _move(session, ItemData.Tab.USE, 1, 4)
	var changed: Dictionary = { 1: [RED_POTION, 0], 4: [RED_POTION, 5] }
	assert_eq(replies, [InventoryPackets.inventory_operation(ItemData.Tab.USE, changed, true)] as Array[Dictionary])
	assert_eq(Helpers.slots(session, ItemData.Tab.USE), { 4: [RED_POTION, 5] })


func test_move_onto_another_item_swaps() -> void:
	var session: ClientSession = harness.join("Swapper", Helpers.HENESYS, null, [], { RED_POTION: 5, ORANGE_POTION: 7 })
	var replies: Array[Dictionary] = _move(session, ItemData.Tab.USE, 1, 2)
	var changed: Dictionary = { 1: [ORANGE_POTION, 7], 2: [RED_POTION, 5] }
	assert_eq(replies, [InventoryPackets.inventory_operation(ItemData.Tab.USE, changed, true)] as Array[Dictionary])


func test_move_onto_the_same_item_merges_up_to_the_stack_size() -> void:
	var session: ClientSession = harness.join("Merger", Helpers.HENESYS)
	var use: Dictionary = Helpers.slots(session, ItemData.Tab.USE)
	use[1] = [RED_POTION, 70]
	use[2] = [RED_POTION, 60]
	var replies: Array[Dictionary] = _move(session, ItemData.Tab.USE, 1, 2)
	var changed: Dictionary = { 1: [RED_POTION, 30], 2: [RED_POTION, 100] }
	assert_eq(replies, [InventoryPackets.inventory_operation(ItemData.Tab.USE, changed, true)] as Array[Dictionary])
	assert_eq(use, { 1: [RED_POTION, 30], 2: [RED_POTION, 100] })


func test_invalid_moves_answer_with_an_empty_operation() -> void:
	var session: ClientSession = harness.join("Invalid", Helpers.HENESYS, null, [], { RED_POTION: 5 })
	var empty: Array[Dictionary] = [InventoryPackets.inventory_operation(ItemData.Tab.USE, { }, true)]
	assert_eq(_move(session, ItemData.Tab.USE, 1, Inventory.SLOTS_PER_TAB + 1), empty, "past the last slot")
	assert_eq(_move(session, ItemData.Tab.USE, 3, 4), empty, "an empty source")
	assert_eq(_move(session, ItemData.Tab.USE, 1, 1), empty, "onto itself")
	session.character.stats.hp = 0
	assert_eq(_move(session, ItemData.Tab.USE, 1, 4), empty, "dead")
	assert_eq(Helpers.slots(session, ItemData.Tab.USE), { 1: [RED_POTION, 5] })


func test_gather_merges_and_packs_in_slot_order() -> void:
	var session: ClientSession = harness.join("Gatherer", Helpers.HENESYS)
	var use: Dictionary = Helpers.slots(session, ItemData.Tab.USE)
	use[3] = [ORANGE_POTION, 10]
	use[5] = [RED_POTION, 60]
	use[9] = [RED_POTION, 70]
	harness.send(session, InventoryPackets.arrange_items(Packet.GATHER_ITEMS, ItemData.Tab.USE))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(use, { 1: [ORANGE_POTION, 10], 2: [RED_POTION, 100], 3: [RED_POTION, 30] })
	assert_snapshot("field/inventory_gather_operation", replies)


func test_sort_orders_by_item_id() -> void:
	var session: ClientSession = harness.join("Sorter", Helpers.HENESYS)
	var use: Dictionary = Helpers.slots(session, ItemData.Tab.USE)
	use[2] = [ORANGE_POTION, 10]
	use[4] = [RED_POTION, 5]
	harness.send(session, InventoryPackets.arrange_items(Packet.SORT_ITEMS, ItemData.Tab.USE))
	harness.step(session)
	assert_eq(use, { 1: [RED_POTION, 5], 2: [ORANGE_POTION, 10] })


func test_arrange_while_dead_changes_nothing() -> void:
	var session: ClientSession = harness.join("Still", Helpers.HENESYS)
	var use: Dictionary = Helpers.slots(session, ItemData.Tab.USE)
	use[4] = [RED_POTION, 5]
	session.character.stats.hp = 0
	harness.send(session, InventoryPackets.arrange_items(Packet.GATHER_ITEMS, ItemData.Tab.USE))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(replies, [InventoryPackets.inventory_operation(ItemData.Tab.USE, { }, true)] as Array[Dictionary])
	assert_eq(use, { 4: [RED_POTION, 5] })


func test_equipping_a_weapon_moves_it_and_shows_the_look() -> void:
	var session: ClientSession = harness.join("Wielder", Helpers.HENESYS)
	var watcher: ClientSession = harness.join("Watcher", Helpers.HENESYS)
	harness.step(session)
	Helpers.give(session, SWORD)
	var entry: Array = Helpers.slots(session, ItemData.Tab.EQUIP)[1]
	var position: int = EquipSlots.get_position(SWORD)
	var replies: Array[Dictionary] = _move(session, ItemData.Tab.EQUIP, 1, position)
	var changed: Dictionary = { 1: [SWORD, 0], position: entry }
	assert_eq(replies, [InventoryPackets.inventory_operation(ItemData.Tab.EQUIP, changed, true)] as Array[Dictionary])
	assert_eq(Helpers.slots(session, ItemData.Tab.EQUIP), { position: entry })
	var look: Dictionary = Harness.first_op(Harness.take(watcher), Packet.USER_LOOK)
	assert_eq(int(look["character_id"]), session.character.id)
	var shown: Array = (look["look"] as Array).filter(
		func(part: Array) -> bool:
			return int(part[1]) == SWORD,
	)
	assert_eq(shown.size(), 1, "the sword is in the new look")


func test_equipping_onto_a_worn_item_swaps_them() -> void:
	var equipment: Array[int] = [SWORD]
	var session: ClientSession = harness.join("Switcher", Helpers.HENESYS, null, equipment)
	Helpers.give(session, SWORD)
	var position: int = EquipSlots.get_position(SWORD)
	var worn: Array = Helpers.slots(session, ItemData.Tab.EQUIP)[position]
	var held: Array = Helpers.slots(session, ItemData.Tab.EQUIP)[1]
	_move(session, ItemData.Tab.EQUIP, 1, position)
	assert_same(Helpers.slots(session, ItemData.Tab.EQUIP)[position], held)
	assert_same(Helpers.slots(session, ItemData.Tab.EQUIP)[1], worn)


func test_equip_refused_below_the_required_level() -> void:
	var session: ClientSession = harness.join("Novice", Helpers.HENESYS)
	Helpers.give(session, HELMET)
	var replies: Array[Dictionary] = _move(session, ItemData.Tab.EQUIP, 1, EquipSlots.get_position(HELMET))
	assert_eq(replies, [InventoryPackets.inventory_operation(ItemData.Tab.EQUIP, { }, true)] as Array[Dictionary])
	assert_true(Helpers.slots(session, ItemData.Tab.EQUIP).has(1))


func test_equip_refused_at_the_wrong_position() -> void:
	var session: ClientSession = harness.join("Clumsy", Helpers.HENESYS)
	Helpers.give(session, SWORD)
	var replies: Array[Dictionary] = _move(session, ItemData.Tab.EQUIP, 1, EquipSlots.get_position(HELMET))
	assert_eq(replies, [InventoryPackets.inventory_operation(ItemData.Tab.EQUIP, { }, true)] as Array[Dictionary])


func test_unequip_into_a_free_slot_only() -> void:
	var equipment: Array[int] = [SWORD]
	var session: ClientSession = harness.join("Unarmed", Helpers.HENESYS, null, equipment, { 1302001: 1 })
	var position: int = EquipSlots.get_position(SWORD)
	var empty: Array[Dictionary] = [InventoryPackets.inventory_operation(ItemData.Tab.EQUIP, { }, true)]
	assert_eq(_move(session, ItemData.Tab.EQUIP, position, 1), empty, "slot 1 is taken")
	var entry: Array = Helpers.slots(session, ItemData.Tab.EQUIP)[position]
	var replies: Array[Dictionary] = _move(session, ItemData.Tab.EQUIP, position, 2)
	var changed: Dictionary = { position: [SWORD, 0], 2: entry }
	assert_eq(replies, [InventoryPackets.inventory_operation(ItemData.Tab.EQUIP, changed, true)] as Array[Dictionary])


func test_overall_pushes_out_the_bottom() -> void:
	var equipment: Array[int] = [TOP, BOTTOM]
	var stats: CharacterStats = Helpers.make_stats("Gm", 1, GM_JOB)
	var session: ClientSession = harness.join("Gm", Helpers.HENESYS, stats, equipment)
	Helpers.give(session, OVERALL)
	var tops: int = EquipSlots.get_position(TOP)
	var bottoms: int = EquipSlots.get_position(BOTTOM)
	assert_eq(EquipSlots.get_position(OVERALL), tops)
	_move(session, ItemData.Tab.EQUIP, 1, tops)
	var slots: Dictionary = Helpers.slots(session, ItemData.Tab.EQUIP)
	assert_eq(int(slots[tops][0]), OVERALL)
	assert_false(slots.has(bottoms))
	assert_eq(int(slots[1][0]), TOP, "the top swaps into the overall's slot")
	assert_eq(int(slots[2][0]), BOTTOM, "the bottom goes to a free slot")


func test_two_handed_weapon_pushes_out_the_shield() -> void:
	var equipment: Array[int] = [SWORD, SHIELD]
	var stats: CharacterStats = Helpers.make_stats("Gm", 1, GM_JOB)
	var session: ClientSession = harness.join("Gm", Helpers.HENESYS, stats, equipment)
	Helpers.give(session, TWO_HANDED_SWORD)
	_move(session, ItemData.Tab.EQUIP, 1, EquipSlots.get_position(TWO_HANDED_SWORD))
	var slots: Dictionary = Helpers.slots(session, ItemData.Tab.EQUIP)
	assert_eq(int(slots[EquipSlots.get_position(SWORD)][0]), TWO_HANDED_SWORD)
	assert_false(slots.has(EquipSlots.get_position(SHIELD)))
	assert_eq(int(slots[1][0]), SWORD)
	assert_eq(int(slots[2][0]), SHIELD)


func test_displaced_item_needs_a_free_slot() -> void:
	var equipment: Array[int] = [TOP, BOTTOM]
	var stats: CharacterStats = Helpers.make_stats("Gm", 1, GM_JOB)
	var session: ClientSession = harness.join("Gm", Helpers.HENESYS, stats, equipment)
	Helpers.give(session, OVERALL)
	for index: int in Inventory.SLOTS_PER_TAB - 1:
		Helpers.give(session, SWORD)
	var replies: Array[Dictionary] = _move(session, ItemData.Tab.EQUIP, 1, EquipSlots.get_position(TOP))
	assert_eq(replies, [InventoryPackets.inventory_operation(ItemData.Tab.EQUIP, { }, true)] as Array[Dictionary])


## A worn helmet and [param scrolls] in the Use tab (slot 1 on).
func _scroller(scrolls: Array[int], level: int = 5) -> ClientSession:
	var equipment: Array[int] = [HELMET]
	var items: Dictionary[int, int] = { }
	for scroll_id: int in scrolls:
		items[scroll_id] = 1
	var stats: CharacterStats = Helpers.make_stats("Scroller", level)
	return harness.join("Scroller", Helpers.HENESYS, stats, equipment, items)


func test_sure_scroll_adds_its_stats_and_uses_a_slot() -> void:
	var session: ClientSession = _scroller([HELMET_HP_SCROLL])
	var watcher: ClientSession = harness.join("Watcher", Helpers.HENESYS)
	harness.step(session)
	var position: int = EquipSlots.get_position(HELMET)
	var stats: Dictionary = Helpers.slots(session, ItemData.Tab.EQUIP)[position][2]
	var slots_before: int = int(stats[EquipSlots.UPGRADE_SLOTS])
	harness.send(session, InventoryPackets.scroll(1, ItemData.Tab.EQUIP, position))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(int(stats[EquipSlots.UPGRADE_SLOTS]), slots_before - 1)
	assert_eq(int(stats[EquipSlots.UPGRADES]), 1)
	assert_eq(int(stats["incMHP"]), 10)
	assert_eq(replies[0], InventoryPackets.inventory_operation(ItemData.Tab.USE, { 1: [HELMET_HP_SCROLL, 0] }))
	var result: Dictionary = InventoryPackets.scroll_result(
		session.character.id,
		Scrolls.Result.SUCCEEDED,
		HELMET_HP_SCROLL,
		HELMET,
	)
	assert_eq(replies[-1], result)
	assert_true(result in Harness.take(watcher), "the whole map sees the result")


func test_scroll_of_another_category_cannot_be_used() -> void:
	var session: ClientSession = _scroller([SWORD_SCROLL])
	harness.send(session, InventoryPackets.scroll(1, ItemData.Tab.EQUIP, EquipSlots.get_position(HELMET)))
	var expected: Array[Dictionary] = [
		InventoryPackets.inventory_operation(ItemData.Tab.USE, { }, true),
		InventoryPackets.scroll_result(session.character.id, Scrolls.Result.CANNOT_USE, 0, 0),
	]
	assert_eq(harness.step(session), expected)
	assert_eq(session.character.inventory.count_item(SWORD_SCROLL), 1)


func test_scroll_needs_a_worn_equip_with_slots_left() -> void:
	var session: ClientSession = _scroller([HELMET_HP_SCROLL])
	var position: int = EquipSlots.get_position(HELMET)
	var stats: Dictionary = Helpers.slots(session, ItemData.Tab.EQUIP)[position][2]
	stats[EquipSlots.UPGRADE_SLOTS] = 0
	harness.send(session, InventoryPackets.scroll(1, ItemData.Tab.EQUIP, position))
	# No slots left: the request is released and nothing else comes (no result, so no effect or line).
	assert_eq(
		harness.step(session),
		[InventoryPackets.inventory_operation(ItemData.Tab.USE, { }, true)] as Array[Dictionary],
	)
	stats[EquipSlots.UPGRADE_SLOTS] = 7
	Helpers.give(session, HELMET)
	harness.send(session, InventoryPackets.scroll(1, ItemData.Tab.EQUIP, 1))
	var result: Dictionary = harness.step(session)[-1]
	assert_eq(int(result["result"]), Scrolls.Result.CANNOT_USE, "not worn")
	assert_eq(session.character.inventory.count_item(HELMET_HP_SCROLL), 1)


func test_sure_scrolls_switch_always_succeeds() -> void:
	var session: ClientSession = _scroller([2040002])
	session.character.dev.sure_scrolls = true
	harness.send(session, InventoryPackets.scroll(1, ItemData.Tab.EQUIP, EquipSlots.get_position(HELMET)))
	assert_eq(int(harness.step(session)[-1]["result"]), Scrolls.Result.SUCCEEDED, "a 10 % scroll")


func test_seeded_scroll_outcomes() -> void:
	var outcomes: Array = []
	for index: int in 10:
		var session: ClientSession = _scroller([HELMET_ACC_SCROLL])
		harness.send(session, InventoryPackets.scroll(1, ItemData.Tab.EQUIP, EquipSlots.get_position(HELMET)))
		outcomes.append(int(harness.step(session)[-1]["result"]))
	assert_snapshot("field/inventory_scroll_outcomes_seeded", outcomes)
	assert_true(Scrolls.Result.DESTROYED not in outcomes, "no cursed rate: never destroyed")


## Rings go in any of the four ring slots: two different rings are worn side by side.
func test_two_rings_wear_side_by_side() -> void:
	var session: ClientSession = harness.join("Ringer", Helpers.HENESYS)
	var deco: int = ItemData.Tab.DECO
	var chat_ring: int = int(Helpers.give(session, 1112108).keys()[0])
	var label_ring: int = int(Helpers.give(session, 1112100).keys()[0])
	var positions: Array[int] = EquipSlots.get_positions(1112108, true)
	_move(session, deco, chat_ring, positions[0])
	_move(session, deco, label_ring, positions[1])
	var slots: Dictionary = Helpers.slots(session, deco)
	assert_eq(int(slots[positions[0]][0]), 1112108)
	assert_eq(int(slots[positions[1]][0]), 1112100, "the second ring slot")
	assert_eq(EquipSlots.pick_position(1112108, true, slots), positions[2], "a double-click takes the next free one")
