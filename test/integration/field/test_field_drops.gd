## Drops on the ground (server_field.gd, server_drop.gd): mob loot (seeded GameServer.random),
## quest-item drops, owner rules, pickups, meso and item drops from the inventory, and expiry.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

## Todd's How-to-Hunt (Mushroom Town): 3 kills of mob 1 and 3 of its quest item 4000000.
const TODD_QUEST: int = 1005
const SNAIL_SHELL: int = 4000001
const SUBI: int = 2070000
const RED_POTION: int = 2000000

var harness: Harness


func before_each() -> void:
	seed(5)
	harness = Harness.new()


## [param session]'s character with Todd's quest started (its item wanted).
func _start_todd(session: ClientSession) -> void:
	session.character.quests.apply(TODD_QUEST, QuestRecords.State.STARTED, "000")


## The one drop of [param session]'s field.
func _only_drop(session: ClientSession) -> ServerDrop:
	assert_eq(session.field.drops.size(), 1)
	return session.field.drops.values()[0]


func test_quest_item_does_not_drop_without_the_quest() -> void:
	var session: ClientSession = harness.join("Plain", Helpers.MUSHROOM_EAST)
	var replies: Array[Dictionary] = Helpers.kill(harness, session, Helpers.first_mob(session))
	assert_eq(Harness.with_op(replies, Packet.DROP_ENTER_FIELD).size(), 0)
	assert_true(session.field.drops.is_empty())


func test_quest_item_drops_for_its_quest_owner() -> void:
	var session: ClientSession = harness.join("Quester", Helpers.MUSHROOM_EAST)
	_start_todd(session)
	var mob: ServerMob = Helpers.first_mob(session)
	harness.send(session, Helpers.melee([Helpers.target(mob.id, [10, 10, 10])]))
	var replies: Array[Dictionary] = harness.step(session)
	var drop: ServerDrop = _only_drop(session)
	assert_eq(drop.item_id, Helpers.TUTORIAL_DROP)
	assert_eq(drop.count, 1)
	assert_eq(drop.own_type, DropPackets.OWN_OWNER)
	assert_eq(drop.owner_id, session.character.id)
	assert_eq(drop.source_id, mob.id)
	assert_eq(drop.x, mob.x, "the first drop lands under the mob")
	# The last line lands 200 ms in: the drop is ready then, and expires 3 minutes later.
	assert_eq(drop.ready_ms, harness.server.now_ms + 200)
	assert_eq(drop.expire_ms, drop.ready_ms + ServerField.DROP_EXPIRE_MS)
	var shown: Dictionary = Harness.first_op(replies, Packet.DROP_ENTER_FIELD)
	var expected: Dictionary = DropPackets.drop_enter_field(
		DropPackets.ENTER_NEW,
		drop.id,
		drop.item_id,
		0,
		session.character.id,
		DropPackets.OWN_OWNER,
		drop.x,
		drop.y,
		mob.id,
		mob.x,
		mob.y,
		200,
	)
	assert_eq(shown, expected)
	# The kill counts for the quest.
	assert_eq(session.character.quests.started[TODD_QUEST], "001")


func test_pickup_before_the_drop_lands_is_refused() -> void:
	var session: ClientSession = harness.join("Eager", Helpers.MUSHROOM_EAST)
	_start_todd(session)
	var mob: ServerMob = Helpers.first_mob(session)
	harness.send(session, Helpers.melee([Helpers.target(mob.id, [10, 10, 10])]))
	harness.step(session)
	var drop: ServerDrop = _only_drop(session)
	harness.send(session, DropPackets.drop_pickup(drop.id, drop.x, drop.y))
	var expected: Array[Dictionary] = [
		MessagePackets.pickup_result(MessagePackets.PICKUP_UNAVAILABLE),
		CharacterPackets.stat_changed({ }, true),
	]
	assert_eq(harness.step(session), expected)
	assert_true(session.field.drops.has(drop.id))


func test_pickup_gives_the_item_and_removes_the_drop() -> void:
	var session: ClientSession = harness.join("Picker", Helpers.MUSHROOM_EAST)
	var watcher: ClientSession = harness.join("Watcher", Helpers.MUSHROOM_EAST)
	_start_todd(session)
	Helpers.kill(harness, session, Helpers.first_mob(session))
	var drop: ServerDrop = _only_drop(session)
	Harness.take(watcher)
	harness.send(session, DropPackets.drop_pickup(drop.id, drop.x, drop.y))
	var replies: Array[Dictionary] = harness.step(session)
	var leave: Dictionary = DropPackets.drop_leave_field(drop.id, DropPackets.LEAVE_PICKED_UP, session.character.id)
	var expected: Array[Dictionary] = [
		InventoryPackets.inventory_operation(ItemData.Tab.ETC, { 1: [Helpers.TUTORIAL_DROP, 1] }, true),
		MessagePackets.pickup_result(MessagePackets.PICKUP_ITEM, Helpers.TUTORIAL_DROP, 1),
		leave,
	]
	assert_eq(replies, expected)
	assert_eq(session.character.inventory.count_item(Helpers.TUTORIAL_DROP), 1)
	assert_true(session.field.drops.is_empty())
	assert_true(leave in Harness.take(watcher), "everyone sees it go")


func test_pickup_out_of_reach_only_unlocks() -> void:
	var session: ClientSession = harness.join("Reacher", Helpers.MUSHROOM_EAST)
	_start_todd(session)
	Helpers.kill(harness, session, Helpers.first_mob(session))
	var drop: ServerDrop = _only_drop(session)
	harness.send(session, DropPackets.drop_pickup(drop.id, drop.x + ServerField.PICKUP_REACH + 1, drop.y))
	assert_eq(harness.step(session), [CharacterPackets.stat_changed({ }, true)] as Array[Dictionary])
	assert_true(session.field.drops.has(drop.id))


func test_another_character_cannot_take_an_owned_drop() -> void:
	var looter: ClientSession = harness.join("Looter", Helpers.MUSHROOM_EAST)
	var thief: ClientSession = harness.join("Thief", Helpers.MUSHROOM_EAST)
	_start_todd(looter)
	_start_todd(thief)
	harness.step(thief)
	Helpers.kill(harness, looter, Helpers.first_mob(looter))
	var drop: ServerDrop = _only_drop(looter)
	Harness.take(thief)
	harness.send(thief, DropPackets.drop_pickup(drop.id, drop.x, drop.y))
	harness.tick()
	var expected: Array[Dictionary] = [
		MessagePackets.pickup_result(MessagePackets.PICKUP_UNAVAILABLE),
		CharacterPackets.stat_changed({ }, true),
	]
	assert_eq(Harness.take(thief), expected)


func test_quest_item_no_longer_needed_cannot_be_picked_up() -> void:
	var session: ClientSession = harness.join("Full", Helpers.MUSHROOM_EAST)
	_start_todd(session)
	Helpers.kill(harness, session, Helpers.first_mob(session))
	var drop: ServerDrop = _only_drop(session)
	Helpers.give(session, Helpers.TUTORIAL_DROP, 3)
	harness.send(session, DropPackets.drop_pickup(drop.id, drop.x, drop.y))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(replies[0], MessagePackets.pickup_result(MessagePackets.PICKUP_UNAVAILABLE))
	assert_eq(session.character.inventory.count_item(Helpers.TUTORIAL_DROP), 3)


func test_quest_item_stops_dropping_once_held_in_full() -> void:
	var session: ClientSession = harness.join("Enough", Helpers.MUSHROOM_EAST)
	_start_todd(session)
	Helpers.give(session, Helpers.TUTORIAL_DROP, 3)
	Helpers.kill(harness, session, Helpers.first_mob(session))
	assert_true(session.field.drops.is_empty())


func test_meso_drop_and_pickup_by_another_character() -> void:
	var dropper: ClientSession = harness.join("Rich", Helpers.HENESYS, Helpers.make_stats("Rich", 1, 0, 500))
	var finder: ClientSession = harness.join("Finder", Helpers.HENESYS)
	harness.step(dropper)
	harness.send(dropper, InventoryPackets.meso_drop(100, 50, 0))
	var replies: Array[Dictionary] = harness.step(dropper)
	assert_eq(dropper.character.stats.meso, 400)
	assert_eq(replies[0], CharacterPackets.stat_changed({ "meso": 400 }, true))
	var drop: ServerDrop = _only_drop(dropper)
	assert_eq(drop.meso, 100)
	assert_eq(drop.item_id, 0)
	assert_eq(drop.own_type, DropPackets.OWN_FREE)
	assert_eq(drop.source_id, 0)
	assert_eq(drop.x, 50)
	Harness.take(finder)
	harness.send(finder, DropPackets.drop_pickup(drop.id, drop.x, drop.y))
	harness.tick()
	var picked: Array[Dictionary] = Harness.take(finder)
	assert_eq(picked[0], CharacterPackets.stat_changed({ "meso": 100 }, true))
	assert_eq(picked[1], MessagePackets.pickup_result(MessagePackets.PICKUP_MESOS, 0, 100))
	assert_eq(finder.character.stats.meso, 100)


func test_meso_drop_limits() -> void:
	var session: ClientSession = harness.join("Limits", Helpers.HENESYS, Helpers.make_stats("Limits", 1, 0, 50000))
	var refused: Array[Dictionary] = [CharacterPackets.stat_changed({ }, true)]
	harness.send(session, InventoryPackets.meso_drop(ServerField.MESO_DROP_MIN - 1, 0, 0))
	assert_eq(harness.step(session), refused, "below the minimum")
	harness.send(session, InventoryPackets.meso_drop(ServerField.MESO_DROP_MAX + 1, 0, 0))
	assert_eq(harness.step(session), refused, "above the maximum")
	session.character.stats.meso = 20
	harness.send(session, InventoryPackets.meso_drop(21, 0, 0))
	assert_eq(harness.step(session), refused, "more than held")
	session.character.stats.hp = 0
	harness.send(session, InventoryPackets.meso_drop(10, 0, 0))
	assert_eq(harness.step(session), refused, "dead")
	assert_eq(session.character.stats.meso, 20)
	assert_true(session.field.drops.is_empty())


func test_no_drop_map_refuses_meso_and_item_drops() -> void:
	var stats: CharacterStats = Helpers.make_stats("Booth", 1, 0, 1000)
	var session: ClientSession = harness.join("Booth", Helpers.TRUTH_BOOTH, stats, [], { RED_POTION: 5 })
	harness.send(session, InventoryPackets.meso_drop(100, 0, 0))
	assert_eq(harness.step(session), [CharacterPackets.stat_changed({ }, true)] as Array[Dictionary])
	harness.send(session, InventoryPackets.item_move(ItemData.Tab.USE, 1, 0, 1))
	var refused: Dictionary = InventoryPackets.inventory_operation(ItemData.Tab.USE, { }, true)
	assert_eq(harness.step(session), [refused] as Array[Dictionary])
	assert_true(session.field.drops.is_empty())


func test_item_drop_from_the_inventory() -> void:
	var session: ClientSession = harness.join("Litter", Helpers.HENESYS, null, [], { RED_POTION: 5 })
	harness.send(session, InventoryPackets.item_move(ItemData.Tab.USE, 1, 0, 2, 30, 0))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(replies[0], InventoryPackets.inventory_operation(ItemData.Tab.USE, { 1: [RED_POTION, 3] }, true))
	var drop: ServerDrop = _only_drop(session)
	assert_eq([drop.item_id, drop.count, drop.own_type], [RED_POTION, 2, DropPackets.OWN_FREE])
	assert_eq(int(replies[1]["op"]), Packet.DROP_ENTER_FIELD)


func test_star_stack_drops_whole() -> void:
	var session: ClientSession = harness.join("Stars", Helpers.HENESYS, null, [], { SUBI: 500 })
	harness.send(session, InventoryPackets.item_move(ItemData.Tab.USE, 1, 0, 1))
	harness.step(session)
	assert_eq(_only_drop(session).count, 500)
	assert_false(Helpers.slots(session, ItemData.Tab.USE).has(1))


func test_worn_and_cash_items_cannot_be_dropped() -> void:
	var equipment: Array[int] = [1302000]
	var session: ClientSession = harness.join("Keeper", Helpers.HENESYS, null, equipment, { 5130000: 1 })
	harness.send(session, InventoryPackets.item_move(ItemData.Tab.EQUIP, -EquipSlots.WEAPON, 0, 1))
	assert_eq(
		harness.step(session),
		[InventoryPackets.inventory_operation(ItemData.Tab.EQUIP, { }, true)] as Array[Dictionary],
	)
	harness.send(session, InventoryPackets.item_move(ItemData.Tab.CASH, 1, 0, 1))
	assert_eq(
		harness.step(session),
		[InventoryPackets.inventory_operation(ItemData.Tab.CASH, { }, true)] as Array[Dictionary],
	)
	assert_true(session.field.drops.is_empty())


func test_pickup_with_a_full_tab_is_refused() -> void:
	var session: ClientSession = harness.join("Packed", Helpers.HENESYS, null, [], { RED_POTION: 1 })
	harness.send(session, InventoryPackets.item_move(ItemData.Tab.USE, 1, 0, 1))
	harness.step(session)
	var drop: ServerDrop = _only_drop(session)
	for index: int in Inventory.SLOTS_PER_TAB:
		Helpers.give(session, 2000001, 100)
	harness.send(session, DropPackets.drop_pickup(drop.id, drop.x, drop.y))
	var expected: Array[Dictionary] = [
		MessagePackets.pickup_result(MessagePackets.PICKUP_INVENTORY_FULL),
		CharacterPackets.stat_changed({ }, true),
	]
	assert_eq(harness.step(session), expected)
	assert_true(session.field.drops.has(drop.id))


func test_drop_expires_after_three_minutes() -> void:
	var session: ClientSession = harness.join("Waiter", Helpers.HENESYS, Helpers.make_stats("Waiter", 1, 0, 100))
	harness.send(session, InventoryPackets.meso_drop(10, 0, 0))
	harness.step(session)
	var drop: ServerDrop = _only_drop(session)
	harness.tick(ServerField.DROP_EXPIRE_MS - 1)
	assert_true(session.field.drops.has(drop.id))
	var replies: Array[Dictionary] = harness.step(session, 1)
	assert_eq(replies, [DropPackets.drop_leave_field(drop.id, DropPackets.LEAVE_EXPIRE)] as Array[Dictionary])
	assert_true(session.field.drops.is_empty())


func test_newcomer_sees_drops_already_there() -> void:
	var session: ClientSession = harness.join("Early", Helpers.HENESYS, Helpers.make_stats("Early", 1, 0, 100))
	harness.send(session, InventoryPackets.meso_drop(10, 0, 0))
	harness.step(session)
	var drop: ServerDrop = _only_drop(session)
	var late: ClientSession = Helpers.connect_to(harness, "Late")
	var replies: Array[Dictionary] = Helpers.enter(harness, late, Helpers.HENESYS)
	var shown: Dictionary = Harness.first_op(replies, Packet.DROP_ENTER_FIELD)
	assert_eq(int(shown["enter_type"]), DropPackets.ENTER_EXISTING)
	assert_eq(int(shown["id"]), drop.id)
	assert_eq(int(shown["delay_ms"]), 0)


func test_drop_all_switch_drops_every_row() -> void:
	var session: ClientSession = harness.join("Looter", Helpers.EMPTY_HOUSE)
	session.character.dev.drop_all = true
	var mob: ServerMob = Helpers.first_mob(session)
	Helpers.kill(harness, session, mob)
	var loot: Array = []
	var ids: Array = session.field.drops.keys()
	ids.sort()
	for drop_id: int in ids:
		var drop: ServerDrop = session.field.drops[drop_id]
		loot.append([drop.item_id, drop.meso, drop.count, drop.x - mob.x, drop.own_type])
	# Every non-quest row of mob 9 and its mesos (seeded amounts).
	assert_snapshot("field/drops_drop_all_mob_9", loot)
	var quest_items: Array = loot.filter(
		func(entry: Array) -> bool:
			return int(entry[0]) in [4031048],
	)
	assert_eq(quest_items, [], "quest items still only while needed")
	# Drops alternate right and left of the mob, 25 px apart.
	assert_eq(
		loot.slice(0, 4).map(
			func(entry: Array) -> int:
				return entry[3],
		),
		[0, 25, -25, 50],
	)


## Drops never land past the map's left or right edge, the bounds the characters walk within (the user, 2026-10-28).
func test_drops_stay_within_the_map_edges() -> void:
	var session: ClientSession = harness.join("Edger", Helpers.EMPTY_HOUSE)
	session.character.dev.drop_all = true
	var mob: ServerMob = Helpers.first_mob(session)
	var space: PhysicalSpace = session.field.space
	mob.x = space.left
	Helpers.kill(harness, session, mob)
	assert_gt(session.field.drops.size(), 2, "several drops spread out")
	var xs: Array = session.field.drops.values().map(
		func(drop: ServerDrop) -> int:
			return drop.x,
	)
	assert_eq(xs.min(), space.left, "the left ones stop at the edge")
	assert_lte(xs.max(), space.right)


func test_seeded_snail_loot_snapshot() -> void:
	var session: ClientSession = harness.join("Farmer", Helpers.SNAIL_GROUND)
	var loot: Array = []
	for mob_id: int in Helpers.mob_ids(session):
		var mob: ServerMob = session.field.mobs[mob_id]
		Helpers.kill(harness, session, mob)
	var ids: Array = session.field.drops.keys()
	ids.sort()
	for drop_id: int in ids:
		var drop: ServerDrop = session.field.drops[drop_id]
		loot.append([drop.item_id, drop.meso, drop.count])
	assert_snapshot("field/drops_snail_ground_seeded", loot)
	assert_gt(loot.size(), 0)


## The meso cap (499,999,999,999; drops.md 25, 28; d3f83f5): a pickup that
## would pass it is refused with result 5 (SP 4791) and the exclusive request
## freed; the drop stays for others. A pet's refusal is silent.
func test_meso_pickup_past_the_cap_is_refused_and_the_drop_stays() -> void:
	var dropper: ClientSession = harness.join("Rich", Helpers.HENESYS, Helpers.make_stats("Rich", 1, 0, 500))
	var capped: ClientSession = harness.join("Capped", Helpers.HENESYS)
	harness.send(dropper, InventoryPackets.meso_drop(100, 50, 0))
	harness.step(dropper)
	var drop: ServerDrop = _only_drop(dropper)
	capped.character.stats.meso = ServerCharacter.MESO_CAP - 99
	harness.tick(1000)
	Harness.take(capped)
	harness.send(capped, DropPackets.drop_pickup(drop.id, drop.x, drop.y))
	assert_eq(
		harness.step(capped),
		[MessagePackets.pickup_result(MessagePackets.PICKUP_MESO_CAP), CharacterPackets.stat_changed({ }, true)]
		as Array[Dictionary],
	)
	assert_eq(capped.character.stats.meso, ServerCharacter.MESO_CAP - 99)
	assert_true(capped.field.drops.has(drop.id), "the drop stays")
	capped.field.pick_up_for(capped, drop, true)
	assert_eq(Harness.take(capped), [] as Array[Dictionary], "a pet's refusal is silent")
	assert_true(capped.field.drops.has(drop.id))
	capped.character.stats.meso = ServerCharacter.MESO_CAP - 100
	harness.send(capped, DropPackets.drop_pickup(drop.id, drop.x, drop.y))
	harness.step(capped)
	assert_eq(capped.character.stats.meso, ServerCharacter.MESO_CAP, "exactly to the cap is fine")
	assert_false(capped.field.drops.has(drop.id))
