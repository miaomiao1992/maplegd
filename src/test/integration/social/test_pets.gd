## Pets (server/server_pets.gd, pets.md): the pet record, summoning and
## putting away, hunger over ticks, food, commands and closeness levels, the
## Item Pouch, Name Tags and skill items, and the HP pouch.
extends "res://test/fixtures/cw_test.gd"

const Social = preload("res://test/integration/social/social_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")
## Brown Kitty: hungry 2, life 30 days, picks up items.
const KITTY: int = 5000000
const PET_FOOD: int = 2120000
const CASH: int = ItemData.Tab.CASH
const EVENT: int = Packet.PET_EVENT

var harness: Harness
var owner_session: ClientSession
var watcher: ClientSession
var pet_slot: int = 0


func before_each() -> void:
	harness = Harness.new()
	var joined: Array[ClientSession] = Social.join_all(harness, ["Owner", "Watcher"])
	owner_session = joined[0]
	watcher = joined[1]
	pet_slot = Social.give(owner_session, KITTY)


func everyone() -> Array[ClientSession]:
	return [owner_session, watcher]


func act(action: int, extra: Dictionary = { }) -> Array:
	return Social.exchange(harness, owner_session, PetPackets.pet(action, extra), everyone())


func summon() -> Array:
	return act(Pets.Action.SUMMON, { "slot": pet_slot })


func pet() -> Dictionary:
	return ServerPets.get_pet(owner_session.character)


func record() -> Dictionary:
	return owner_session.character.inventory.tabs[CASH][pet_slot][2]


func pet_events(messages: Array, action: int) -> Array[Dictionary]:
	return Social.events(messages, EVENT, action)


func test_a_new_pet_record() -> void:
	var made: Dictionary = ServerPets.make_pet(KITTY, 1000)
	assert_eq(made["name"], "Brown Kitty")
	assert_eq(int(made["level"]), 1)
	assert_eq(int(made["closeness"]), 0)
	assert_eq(int(made["fullness"]), 100)
	assert_eq(int(made["expire"]), 1000 + 30 * ServerPets.DAY_MS)
	assert_eq(int(made["skill"]), Pets.SKILL_PICKUP_ITEM)
	assert_false(bool(made["summoned"]))
	assert_true(Pets.is_dead(made, 1000 + 30 * ServerPets.DAY_MS))
	assert_false(Pets.is_dead(made, 999 + 30 * ServerPets.DAY_MS))
	assert_false(Pets.is_dead({ "expire": 0 }, 1), "0 lives forever")


func test_a_pet_given_to_the_inventory_gets_its_record() -> void:
	var entry: Array = owner_session.character.inventory.tabs[CASH][pet_slot]
	assert_eq(entry.size(), 3)
	assert_eq(int(entry[1]), 1)
	assert_eq(str(entry[2]["name"]), "Brown Kitty")


func test_pet_and_food_ids() -> void:
	assert_true(Pets.is_pet(5000000))
	assert_true(Pets.is_pet(5000099))
	assert_false(Pets.is_pet(5000100))
	assert_true(Pets.is_food(2120000))
	assert_true(Pets.is_food(Pets.PREMIUM_FOOD))
	assert_false(Pets.is_food(2000000))
	assert_true(ServerPets.food_fits(Assets.item(PET_FOOD), KITTY))
	assert_false(ServerPets.food_fits(Assets.item(PET_FOOD), 5000099))


func test_closeness_levels_follow_the_table() -> void:
	var levels: Dictionary = { }
	for closeness: int in [0, 1, 2, 3, 5, 6, 13, 14, 100, 1224, 29999, 30000]:
		levels[closeness] = ServerPets.get_level(closeness)
	assert_eq(levels[0], 1)
	assert_eq(levels[1], 2)
	assert_eq(levels[3], 3)
	assert_eq(levels[30000], 30)
	assert_snapshot("social/pet_levels", levels)


func test_summoning_shows_the_pet_to_everyone() -> void:
	var replies: Array = summon()
	assert_eq(owner_session.character.pet_slot, pet_slot)
	var shown: Dictionary = pet_events(replies[0], Pets.Event.SHOWN)[0]
	assert_true(bool(shown["first"]))
	assert_eq(int(shown["slot"]), pet_slot)
	assert_eq(int(shown["item_id"]), KITTY)
	assert_eq(str(shown["pet"]["name"]), "Brown Kitty")
	var seen: Dictionary = pet_events(replies[1], Pets.Event.SHOWN)[0]
	assert_eq(int(seen["character_id"]), owner_session.character.id)
	assert_false(seen.has("pet"), "the others don't get the record")
	assert_true(bool(record()["summoned"]))
	assert_eq(Harness.with_op(replies[0], Packet.STAT_CHANGED), [CharacterPackets.stat_changed({ }, true)])


func test_the_first_summon_of_a_new_pet_opens_cloys_intro() -> void:
	var replies: Array = summon()
	assert_eq(Harness.with_op(replies[0], Packet.NPC_DIALOG).size(), 1)
	ServerPets.put_away(owner_session, Pets.Hidden.SILENT)
	ServerNpcs.stop(owner_session)
	replies = summon()
	assert_false(bool(pet_events(replies[0], Pets.Event.SHOWN)[0]["first"]))
	assert_eq(Harness.with_op(replies[0], Packet.NPC_DIALOG), [] as Array[Dictionary])


func test_summoning_the_pet_again_puts_it_away() -> void:
	summon()
	var replies: Array = summon()
	assert_eq(owner_session.character.pet_slot, 0)
	var hidden: Dictionary = pet_events(replies[1], Pets.Event.HIDDEN)[0]
	assert_eq(int(hidden["reason"]), Pets.Hidden.SILENT)
	assert_false(bool(hidden["expired"]))


func test_summoning_a_non_pet_slot_only_frees_the_client() -> void:
	var replies: Array = act(Pets.Action.SUMMON, { "slot": 20 })
	assert_eq(replies[0], [CharacterPackets.stat_changed({ }, true)])


func test_a_dead_pet_is_a_doll() -> void:
	record()["expire"] = 1
	var replies: Array = summon()
	assert_eq(owner_session.character.pet_slot, 0)
	assert_eq(int(pet_events(replies[0], Pets.Event.HIDDEN)[0]["reason"]), Pets.Hidden.DOLL)


func test_hunger_drops_fullness_every_minute() -> void:
	summon()
	harness.tick(ServerPets.HUNGER_MS - 100)
	assert_eq(int(pet()["fullness"]), 100)
	harness.tick(100)
	assert_eq(int(pet()["fullness"]), 98)
	var operation: Dictionary = Harness.first_op(Harness.take(owner_session), Packet.INVENTORY_OPERATION)
	assert_eq(int(operation["slots"][pet_slot][2]["fullness"]), 98)


func test_a_hungry_pet_goes_home_with_some_fullness() -> void:
	summon()
	record()["fullness"] = 7
	Harness.take(owner_session)
	harness.tick(ServerPets.HUNGER_MS)
	assert_eq(owner_session.character.pet_slot, 0)
	assert_eq(int(record()["fullness"]), ServerPets.HOME_FULLNESS)
	var hidden: Array[Dictionary] = pet_events(Harness.take(owner_session), Pets.Event.HIDDEN)
	assert_eq(int(hidden[0]["reason"]), Pets.Hidden.HUNGER)


func test_an_admin_freeze_stops_hunger() -> void:
	summon()
	owner_session.character.dev.freeze_pet = true
	harness.tick(ServerPets.HUNGER_MS)
	assert_eq(int(pet()["fullness"]), 100)


func test_feeding_a_full_pet_fails() -> void:
	var food_slot: int = Social.give(owner_session, PET_FOOD, 3)
	summon()
	var replies: Array = act(Pets.Action.FEED, { "slot": food_slot, "item_id": PET_FOOD })
	var reaction: Dictionary = pet_events(replies[1], Pets.Event.REACTION)[0]
	assert_false(bool(reaction["success"]))
	assert_eq(int(reaction["kind"]), Pets.Reaction.FOOD)
	assert_eq(owner_session.character.inventory.count_item(PET_FOOD), 2, "eaten anyway")
	assert_eq(int(pet()["closeness"]), 0, "never below 0")


func test_feeding_a_hungry_pet_fills_it_and_raises_closeness() -> void:
	var food_slot: int = Social.give(owner_session, PET_FOOD, 3)
	summon()
	pet()["fullness"] = 50
	var replies: Array = act(Pets.Action.FEED, { "slot": food_slot, "item_id": PET_FOOD })
	assert_eq(int(pet()["fullness"]), 80)
	assert_eq(int(pet()["closeness"]), 1)
	assert_eq(int(pet()["level"]), 2)
	assert_eq(
		pet_events(replies[0], Pets.Event.CLOSENESS),
		[PetPackets.pet_event(Pets.Event.CLOSENESS, { "amount": 1 })],
	)
	assert_eq(pet_events(replies[1], Pets.Event.LEVEL_UP).size(), 1, "everyone sees the level up")


func test_food_needs_a_pet_and_the_right_slot() -> void:
	var food_slot: int = Social.give(owner_session, PET_FOOD, 1)
	var replies: Array = act(Pets.Action.FEED, { "slot": food_slot, "item_id": PET_FOOD })
	assert_eq(replies[0], [CharacterPackets.stat_changed({ }, true)])
	summon()
	replies = act(Pets.Action.FEED, { "slot": food_slot + 1, "item_id": PET_FOOD })
	assert_eq(replies[0], [CharacterPackets.stat_changed({ }, true)])
	assert_eq(owner_session.character.inventory.count_item(PET_FOOD), 1)


func test_premium_food_feeds_even_a_full_pet() -> void:
	var slot: int = Social.give(owner_session, Pets.PREMIUM_FOOD, 1)
	summon()
	act(Pets.Action.FEED, { "slot": slot, "item_id": Pets.PREMIUM_FOOD })
	assert_eq(int(pet()["closeness"]), 100)
	assert_eq(int(pet()["fullness"]), 100)


## Each answered command shows one reaction to everyone, and a success adds
## the entry's "inc" (1). The rolls come from the seeded server generator.
func test_commands_roll_their_chance_and_successes_add_closeness() -> void:
	summon()
	var successes: Array[bool] = []
	for attempt: int in 8:
		var replies: Array = act(Pets.Action.COMMAND, { "index": 0 })
		var reactions: Array[Dictionary] = pet_events(replies[1], Pets.Event.REACTION)
		assert_eq(reactions.size(), 1)
		successes.append(bool(reactions[0]["success"]))
		harness.tick(ServerPets.COMMAND_GAP_MS)
	assert_eq(int(pet()["closeness"]), successes.count(true))
	assert_snapshot("social/pet_command_rolls_seed_1", successes)


func test_a_second_command_within_half_a_second_is_ignored() -> void:
	summon()
	act(Pets.Action.COMMAND, { "index": 0 })
	assert_eq(act(Pets.Action.COMMAND, { "index": 0 })[1], [] as Array[Dictionary])


func test_commands_outside_the_pets_level_range_are_ignored() -> void:
	summon()
	# Entry 1 is for levels 10-19.
	assert_eq(act(Pets.Action.COMMAND, { "index": 1 })[0], [] as Array[Dictionary])


func test_closeness_is_capped_and_levels_up() -> void:
	summon()
	Harness.take(owner_session)
	ServerPets.add_closeness(harness.server, owner_session, 40000)
	assert_eq(int(pet()["closeness"]), ServerPets.MAX_CLOSENESS)
	assert_eq(int(pet()["level"]), ServerPets.MAX_LEVEL)
	ServerPets.add_closeness(harness.server, owner_session, -40000)
	assert_eq(int(pet()["closeness"]), 0)
	assert_eq(int(pet()["level"]), 1)


func test_the_item_pouch_toggle_echoes() -> void:
	var replies: Array = act(Pets.Action.POUCH, { "on": false, "sync": true })
	assert_false(owner_session.character.item_pouch)
	assert_eq(replies[0], [PetPackets.pet_event(Pets.Event.POUCH, { "on": false, "sync": true })])


func test_a_name_tag_renames_the_pet() -> void:
	var tag: int = Social.give(owner_session, Pets.NAME_TAG)
	summon()
	var replies: Array = act(Pets.Action.NAME, { "slot": tag, "name": "  Kit Kat  " })
	assert_eq(str(pet()["name"]), "Kit Kat")
	assert_false(owner_session.character.inventory.has(Pets.NAME_TAG))
	assert_eq(
		pet_events(replies[1], Pets.Event.NAME),
		[PetPackets.pet_event(Pets.Event.NAME, { "character_id": owner_session.character.id, "name": "Kit Kat" })],
	)


func test_bad_pet_names_are_refused() -> void:
	assert_true(Pets.is_valid_name("Kit Kat"))
	assert_false(Pets.is_valid_name(""))
	assert_false(Pets.is_valid_name("a b c"), "two spaces")
	assert_false(Pets.is_valid_name("a".repeat(13)))
	var tag: int = Social.give(owner_session, Pets.NAME_TAG)
	summon()
	var replies: Array = act(Pets.Action.NAME, { "slot": tag, "name": "a b c" })
	assert_eq(pet_events(replies[0], Pets.Event.BAD_NAME).size(), 1)
	assert_true(owner_session.character.inventory.has(Pets.NAME_TAG))


func test_a_skill_item_adds_its_flag_once() -> void:
	var item: int = Social.give(owner_session, 5190000, 2)
	summon()
	var serial: int = int(record()["serial"])
	var replies: Array = act(Pets.Action.SKILL, { "slot": item, "serial": serial })
	assert_eq(int(pet()["skill"]), Pets.SKILL_PICKUP_ITEM | Pets.SKILL_CONSUME_HP)
	assert_eq(
		pet_events(replies[0], Pets.Event.SKILL_ADDED),
		[PetPackets.pet_event(Pets.Event.SKILL_ADDED, { "item_id": 5190000, "name": "Brown Kitty" })],
	)
	replies = act(Pets.Action.SKILL, { "slot": item, "serial": serial })
	assert_eq(pet_events(replies[0], Pets.Event.NO_SKILL_PET).size(), 1)
	assert_eq(owner_session.character.inventory.count_item(5190000), 1)


## The picker offers every Cash-tab pet, summoned or not (pets.md "Commands and food" 2b).
func test_a_skill_item_goes_on_a_pet_that_isnt_out() -> void:
	var item: int = Social.give(owner_session, 5190001)
	var replies: Array = act(Pets.Action.SKILL, { "slot": item, "serial": int(record()["serial"]) })
	assert_eq(int(record()["skill"]), Pets.SKILL_PICKUP_ITEM | Pets.SKILL_CONSUME_MP)
	assert_eq(pet_events(replies[0], Pets.Event.SKILL_ADDED).size(), 1)
	assert_eq(Pets.get_skill_candidates(owner_session.character.inventory.tabs[CASH], Pets.SKILL_CONSUME_MP), [])
	assert_eq(
		Pets.get_skill_candidates(owner_session.character.inventory.tabs[CASH], Pets.SKILL_CONSUME_HP),
		[pet_slot] as Array[int],
	)


func test_the_expanded_auto_move_needs_the_auto_move_first() -> void:
	var item: int = Social.give(owner_session, ServerPets.EXPANDED_AUTO_MOVE_ITEM)
	summon()
	var replies: Array = act(Pets.Action.SKILL, { "slot": item, "serial": int(record()["serial"]) })
	assert_eq(pet_events(replies[0], Pets.Event.NO_SKILL_PET).size(), 1)
	assert_eq(Pets.get_skill_candidates(owner_session.character.inventory.tabs[CASH], Pets.SKILL_LONG_RANGE), [])


func test_the_hp_pouch_uses_a_potion_only_with_the_skill() -> void:
	var potion: int = Social.give(owner_session, Social.RED_POTION, 5)
	summon()
	owner_session.character.stats.hp = 10
	var message: Dictionary = PetPackets.pet(Pets.Action.POTION, { "slot": potion, "item_id": Social.RED_POTION })
	assert_eq(
		Social.exchange(harness, owner_session, message, everyone())[0],
		[CharacterPackets.stat_changed({ }, true)],
	)
	pet()["skill"] = Pets.SKILL_CONSUME_HP
	Social.exchange(harness, owner_session, message, everyone())
	assert_eq(owner_session.character.inventory.count_item(Social.RED_POTION), 4)
	assert_gt(owner_session.character.stats.hp, 10)


func test_moving_the_pet_relays_its_path() -> void:
	summon()
	var element := MovePath.Element.new()
	element.x = 120
	element.y = 45
	var path: Array = [element.to_array()]
	var replies: Array = act(Pets.Action.MOVE, { "path": path })
	assert_eq(owner_session.character.pet_x, 120)
	assert_eq(owner_session.character.pet_y, 45)
	assert_eq(pet_events(replies[1], Pets.Event.MOVED).size(), 1)
	assert_eq(replies[0], [] as Array[Dictionary])


func test_the_pet_comes_along_to_a_new_map() -> void:
	summon()
	harness.server.set_field(owner_session, Social.OTHER_MAP)
	harness.send(owner_session, TransferPackets.enter_field(Social.OTHER_MAP))
	var replies: Array[Dictionary] = harness.step(owner_session)
	var shown: Dictionary = pet_events(replies, Pets.Event.SHOWN)[0]
	assert_false(bool(shown["first"]))
	assert_eq(owner_session.character.pet_slot, pet_slot)
