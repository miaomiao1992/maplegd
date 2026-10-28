## The client Field's drops: another character's meso drop and a kill's loot show as DropViews
## in field.drops; the client's pickup (the real pick-up action, or its request) gives the mesos
## or the item, and a drop that leaves (picked up by the client or by someone else) leaves
## field.drops at once but stays in the tree for its pickup flight, then frees itself.
extends "res://test/fixtures/cw_test.gd"

const ClientFixture := preload("res://test/integration/client/client_helpers.gd")
const World := preload("res://test/integration/client/world_helpers.gd")
const UiHelpers := preload("res://test/ui/ui_helpers.gd")

var client: ClientFixture


func before_each() -> void:
	client = ClientFixture.new(self)


func after_each() -> void:
	client.free_field()


## Bob (in Henesys with 1000 mesos) drops [param amount] mesos at ([param x], [param y]) and
## the client sees it; returns Bob's session.
func _bob_drops_mesos(amount: int, x: int, y: int) -> ClientSession:
	var stats: CharacterStats = ServerHarness.make_stats("Bob")
	stats.meso = 1000
	var bob: ClientSession = client.harness.join("Bob", World.HENESYS, stats)
	client.step(2)
	client.harness.send(bob, InventoryPackets.meso_drop(amount, x, y))
	client.step(2)
	return bob


## Steps (and draws frames) until [param drop] is freed; returns the ticks it took, or -1.
func _ticks_until_freed(drop: DropView, max_ticks: int = 200) -> int:
	for tick: int in max_ticks:
		if not is_instance_valid(drop):
			return tick
		assert_true(drop.is_inside_tree(), "a leaving drop stays in the tree until freed")
		client.step()
		await wait_process_frames(1)
	return -1


## The pick-up action key (the HUD's key router hands it to the field) asks for the drop at
## the character's feet; the mesos arrive and the drop flies off, then frees itself.
func test_a_meso_drop_at_the_feet_is_picked_up_with_the_pickup_action() -> void:
	await client.start("Hero", World.HENESYS)
	var field: Field = client.field
	var feet := Vector2i(int(field.player.controller.x), int(field.player.controller.y))
	_bob_drops_mesos(50, feet.x, feet.y)
	var server: ServerField = World.server_field(client)
	assert_eq(field.drops.keys(), server.drops.keys(), "the drop shows")
	var drop: DropView = field.drops.values()[0]
	assert_eq(drop.meso, 50)
	assert_eq(drop.landing, feet, "it lands at the feet")
	assert_true(drop.is_inside_tree())
	assert_false(drop.is_pickable(), "not while it falls")
	assert_true(client.step_until(drop.is_pickable, 100), "it lands")
	field.hud.key_router.action_handler.call(KeyMapData.ACTION_PICK_UP, false)
	assert_eq(
		client.sent_with_op(Packet.DROP_PICKUP),
		[DropPackets.drop_pickup(drop.id, feet.x, feet.y)] as Array[Dictionary],
	)
	client.step(2)
	assert_eq(field.player_stats.meso, 50, "the mesos arrived")
	assert_true(field.drops.is_empty(), "the drop left field.drops")
	assert_eq(drop.state, DropView.State.LEAVING)
	await wait_process_frames(2)
	assert_true(UiHelpers.shows_text(field.hud.side_messages, "You have gained mesos (+50)"), "the pickup line")
	var ticks: int = await _ticks_until_freed(drop)
	assert_gt(ticks, 15, "it flies for about 700 ms first")
	assert_lt(ticks, 40, "then frees itself")


## A kill's loot (the client's own kill of an Empty House mob; seeded: 19 mesos and an item)
## falls after the death; the client's pickup requests give the mesos and put the item in the
## inventory the item window shows.
func test_a_kills_loot_is_picked_up_into_the_item_window() -> void:
	await client.start("Hero", World.EMPTY_HOUSE)
	var field: Field = client.field
	var server: ServerField = World.server_field(client)
	var victim: ServerMob = server.mobs[1]
	client.connection.send(World.melee(victim.id, victim.hp))
	client.step(3)
	assert_false(server.mobs.has(victim.id), "the client killed it")
	client.step(60)
	assert_eq(field.drops.keys(), server.drops.keys(), "the loot shows")
	var loot: Array = []
	for drop: DropView in field.drops.values():
		assert_eq(drop.source_id, victim.id)
		assert_eq(drop.owner_id, client.connection.character_id, "the killer owns it")
		assert_true(drop.is_pickable(), "landed")
		loot.append([drop.item_id, drop.meso])
	assert_snapshot("client/world/empty_house_kill_loot", loot)
	var views: Array[DropView] = field.drops.values()
	for drop: DropView in views:
		client.connection.send(DropPackets.drop_pickup(drop.id, drop.landing.x, drop.landing.y))
		client.step(3)
		assert_false(field.drops.has(drop.id), "drop %d left field.drops" % drop.id)
	var item_drop: DropView = views[0] if views[0].meso == 0 else views[1]
	var meso_drop: DropView = views[1] if views[0].meso == 0 else views[0]
	assert_eq(field.player_stats.meso, meso_drop.meso, "the mesos arrived")
	var tab: int = ItemData.get_tab(item_drop.item_id)
	var slots: Dictionary = field.hud.item_window.inventory[tab]
	assert_eq(slots.size(), 1, "one slot filled")
	var slot: Array = slots.values()[0]
	assert_eq(int(slot[0]), item_drop.item_id, "[item id, count, ...]")
	assert_eq(field.inventory, field.hud.item_window.inventory, "the window shows the field's")
	var item: ItemData = Assets.item(item_drop.item_id)
	await wait_process_frames(2)
	var shown: PackedStringArray = UiHelpers.visible_texts(field.hud.side_messages)
	assert_has(shown, "%s x%d earned." % [item.item_name, int(slot[1])])
	assert_has(shown, "You have gained mesos (+%d)" % meso_drop.meso)
	for drop: DropView in views:
		assert_ne(await _ticks_until_freed(drop), -1, "the flying drop frees itself")


## Bob takes his own mesos: the client's drop leaves field.drops, flies to Bob's character
## (still in the tree) and frees itself; the client's mesos don't change.
func test_a_drop_taken_by_someone_else_leaves_and_frees_itself() -> void:
	await client.start("Hero", World.HENESYS)
	var field: Field = client.field
	var feet := Vector2i(int(field.player.controller.x), int(field.player.controller.y))
	var bob: ClientSession = _bob_drops_mesos(30, feet.x + 100, feet.y)
	assert_eq(field.drops.size(), 1)
	var drop: DropView = field.drops.values()[0]
	assert_true(client.step_until(drop.is_pickable, 100))
	client.harness.send(bob, DropPackets.drop_pickup(drop.id, drop.landing.x, drop.landing.y))
	client.step(2)
	assert_eq(bob.character.stats.meso, 1000, "Bob got his 30 back")
	assert_true(field.drops.is_empty(), "it left field.drops")
	assert_eq(drop.state, DropView.State.LEAVING, "flying to Bob")
	assert_eq(field.player_stats.meso, 0)
	var ticks: int = await _ticks_until_freed(drop)
	assert_gt(ticks, 15)
	assert_lt(ticks, 40)
	assert_eq(client.sent_with_op(Packet.DROP_PICKUP), [] as Array[Dictionary])


## The pickup gap counts 30 ms from the last request, not from its answer (drops.md 10): a key repeat right as the
## answer arrives goes out at once (the user, 2026-10-28: holding the key picked up at about half the repeat rate).
func test_a_pickup_goes_out_as_soon_as_the_last_one_is_answered() -> void:
	await client.start("Picker", World.HENESYS)
	var feet := Vector2i(int(client.field.player.controller.x), int(client.field.player.controller.y))
	for index: int in 3:
		_bob_drops_mesos(10, feet.x, feet.y)
	client.step(40)
	var before: int = client.sent_with_op(Packet.DROP_PICKUP).size()
	for repeat: int in 3:
		client.field.call(&"_on_action_key", KeyMapData.ACTION_PICK_UP, true)
		# The answer is back two ticks later; the next repeat comes right then.
		client.step(2)
		assert_false(client.field.hud.exclusive_gate.pending, "answered")
	assert_eq(client.sent_with_op(Packet.DROP_PICKUP).size() - before, 3, "one pickup per answer, no extra wait")
