## Taking damage, death and reviving (game_server.gd USER_HIT, _on_death, revive), the Safety
## Charm and the no-EXP-loss rules, HP / MP regeneration, seats and chairs, and Poison.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

const SAFETY_CHARM: int = 5130000
const CHAIR: int = 3010000
## Dungeon/Regular Sauna: recovery 2.0.
const SAUNA: int = 10005002
## Henesys Townstreet: An Empty House's return map.
const TOWNSTREET: int = 10001001

var harness: Harness


func before_each() -> void:
	seed(3)
	harness = Harness.new()


## A level-10 character with [param experience] EXP on [param map_id].
func _veteran(character_name: String, map_id: int, experience: int, items: Dictionary[int, int] = { }) -> ClientSession:
	var stats: CharacterStats = Helpers.make_stats(character_name, 10)
	stats.experience = experience
	return harness.join(character_name, map_id, stats, [], items)


## A copy of [param session]'s map whose info has [param field_limit] and [param town].
func _set_map_rules(session: ClientSession, field_limit: int, town: bool) -> void:
	var data: MapData = session.field.data.duplicate()
	var info: MapInfoData = data.info.duplicate()
	info.field_limit = field_limit
	info.town = town
	data.info = info
	session.field.data = data


func test_hit_lowers_hp_and_is_shown_to_the_others() -> void:
	var session: ClientSession = harness.join("Target", Helpers.EMPTY_HOUSE)
	var watcher: ClientSession = harness.join("Watcher", Helpers.EMPTY_HOUSE)
	harness.step(session)
	var hit: Dictionary = CombatPackets.user_hit(12, CombatPackets.HIT_RESULT_HIT, 1, -1)
	harness.send(session, hit)
	assert_eq(harness.step(session), [CharacterPackets.stat_changed({ "hp": 38 })] as Array[Dictionary])
	assert_eq(session.character.stats.hp, 38)
	var seen: Array[Dictionary] = Harness.take(watcher)
	assert_eq(seen, [UserPackets.user_hurt(session.character.id, MessageCodec.round_trip(hit))] as Array[Dictionary])


func test_missed_and_guarded_hits_take_nothing() -> void:
	var session: ClientSession = harness.join("Dodger", Helpers.EMPTY_HOUSE)
	harness.send(session, CombatPackets.user_hit(0, CombatPackets.HIT_RESULT_MISS))
	harness.send(session, CombatPackets.user_hit(0, CombatPackets.HIT_RESULT_GUARD))
	assert_eq(harness.step(session), [] as Array[Dictionary])
	assert_eq(session.character.stats.hp, 50)


func test_god_mode_takes_no_damage() -> void:
	var session: ClientSession = harness.join("God", Helpers.EMPTY_HOUSE)
	session.character.dev.god_mode = true
	harness.send(session, CombatPackets.user_hit(500))
	assert_eq(harness.step(session), [CharacterPackets.stat_changed({ })] as Array[Dictionary])
	assert_eq(session.character.stats.hp, 50)


func test_magic_guard_moves_part_of_the_damage_to_mp() -> void:
	var stats: CharacterStats = Helpers.make_stats("Mage", 10, 200)
	stats.max_mp = 100
	var session: ClientSession = harness.join("Mage", Helpers.EMPTY_HOUSE, stats)
	session.character.stats.temporary.set_stat(TemporaryStats.MAGIC_GUARD, 80, 2001000, TemporaryStats.NO_END)
	var hp: int = session.character.stats.hp
	var mp: int = session.character.stats.mp
	harness.send(session, CombatPackets.user_hit(20))
	var replies: Array[Dictionary] = harness.step(session)
	# 80 % of 20 comes off MP.
	assert_eq(session.character.stats.hp, hp - 4)
	assert_eq(session.character.stats.mp, mp - 16)
	assert_eq(replies, [CharacterPackets.stat_changed({ "hp": hp - 4, "mp": mp - 16 })] as Array[Dictionary])


func test_death_in_a_hunting_map_loses_exp_and_opens_the_dialog() -> void:
	var needed: int = harness.server.exp_table.get_exp_to_next(10)
	var session: ClientSession = _veteran("Unlucky", Helpers.EMPTY_HOUSE, needed - 1)
	session.character.stats.temporary.set_stat(TemporaryStats.SPEED, 10, 1002, 600000)
	harness.send(session, CombatPackets.user_hit(10000))
	var replies: Array[Dictionary] = harness.step(session)
	# floor(EXP to the next level × (5 + 20 / LUK 4) / 100) = 10 % of it.
	var lost: int = int(floorf(needed * 10.0 / 100.0))
	assert_eq(lost, 171, "level 10 needs 1716")
	assert_eq(session.character.stats.hp, 0)
	assert_eq(session.character.stats.experience, needed - 1 - lost)
	var expected: Array[Dictionary] = [
		CharacterPackets.stat_changed({ "hp": 0 }),
		CharacterPackets.stat_changed({ "experience": needed - 1 - lost }),
		CharacterPackets.exp_changed(-lost),
		SkillPackets.temporary_stat_reset({ TemporaryStats.SPEED: [1002] }),
		CharacterPackets.death_dialog(false),
	]
	assert_eq(replies, expected)
	assert_false(session.character.stats.temporary.has_stat(TemporaryStats.SPEED), "death ends every buff")


func test_death_loss_never_goes_below_zero_exp() -> void:
	var session: ClientSession = _veteran("Broke", Helpers.EMPTY_HOUSE, 3)
	harness.send(session, CombatPackets.user_hit(10000))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(session.character.stats.experience, 0)
	assert_true(CharacterPackets.exp_changed(-3) in replies)


func test_death_in_a_town_loses_nothing() -> void:
	var session: ClientSession = _veteran("Townie", Helpers.MUSHROOM_EAST, 100)
	harness.send(session, CombatPackets.user_hit(10000))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(session.character.stats.experience, 100)
	assert_eq(
		replies,
		[CharacterPackets.stat_changed({ "hp": 0 }), CharacterPackets.death_dialog(false)] as Array[Dictionary],
	)


func test_no_exp_loss_field_limit_protects() -> void:
	var session: ClientSession = _veteran("Sheltered", Helpers.EMPTY_HOUSE, 100, { SAFETY_CHARM: 1 })
	_set_map_rules(session, MapInfoData.FieldLimit.NO_EXP_LOSS, false)
	harness.send(session, CombatPackets.user_hit(10000))
	harness.step(session)
	assert_eq(session.character.stats.experience, 100)
	assert_eq(session.character.inventory.count_item(SAFETY_CHARM), 1, "no charm used where nothing is lost")
	assert_false(session.character.charm_used)


func test_safety_charm_saves_the_exp_and_revives_fully() -> void:
	var session: ClientSession = _veteran("Charmed", Helpers.EMPTY_HOUSE, 100, { SAFETY_CHARM: 2 })
	harness.send(session, CombatPackets.user_hit(10000))
	var replies: Array[Dictionary] = harness.step(session)
	var expected: Array[Dictionary] = [
		CharacterPackets.stat_changed({ "hp": 0 }),
		InventoryPackets.inventory_operation(ItemData.Tab.CASH, { 1: [SAFETY_CHARM, 1] }),
		CharacterPackets.safety_charm_used(SAFETY_CHARM),
		CharacterPackets.death_dialog(false),
	]
	assert_eq(replies, expected)
	assert_eq(session.character.stats.experience, 100)
	assert_true(session.character.charm_used)
	harness.send(session, TransferPackets.revive_in_town())
	replies = harness.step(session)
	var max_hp: int = session.character.get_max_hp()
	var max_mp: int = session.character.get_max_mp()
	assert_eq(replies[0], CharacterPackets.stat_changed({ "hp": max_hp, "mp": max_mp }, true))
	assert_eq(replies[1], TransferPackets.set_field(TOWNSTREET, ""))
	assert_false(session.character.charm_used)


func test_revive_goes_to_the_return_map_with_50_hp() -> void:
	var session: ClientSession = _veteran("Revived", Helpers.EMPTY_HOUSE, 0)
	harness.send(session, CombatPackets.user_hit(10000))
	harness.step(session)
	harness.send(session, TransferPackets.revive_in_town())
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(session.character.stats.hp, GameServer.REVIVE_HP)
	var mp: int = session.character.stats.mp
	assert_eq(
		replies,
		[CharacterPackets.stat_changed({ "hp": 50, "mp": mp }, true), TransferPackets.set_field(TOWNSTREET, "")],
	)
	Helpers.follow(harness, session, replies)
	assert_eq(session.field.map_id, TOWNSTREET)


func test_revive_in_a_town_stays_in_the_town() -> void:
	var session: ClientSession = harness.join("Local", Helpers.MUSHROOM_EAST)
	harness.send(session, CombatPackets.user_hit(10000))
	harness.step(session)
	harness.send(session, TransferPackets.revive_in_town())
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(replies[1], TransferPackets.set_field(Helpers.MUSHROOM_EAST, ""))


func test_revive_while_alive_does_nothing() -> void:
	var session: ClientSession = harness.join("Living", Helpers.EMPTY_HOUSE)
	harness.send(session, TransferPackets.revive_in_town())
	assert_eq(harness.step(session), [] as Array[Dictionary])


func test_dead_characters_cannot_be_hit_to_death_twice() -> void:
	var session: ClientSession = _veteran("Twice", Helpers.EMPTY_HOUSE, 100)
	harness.send(session, CombatPackets.user_hit(10000))
	harness.step(session)
	var experience: int = session.character.stats.experience
	harness.send(session, CombatPackets.user_hit(10000))
	assert_eq(harness.step(session), [CharacterPackets.stat_changed({ "hp": 0 })] as Array[Dictionary])
	assert_eq(session.character.stats.experience, experience)


func test_hp_regen_heals_ten_and_shows_the_number() -> void:
	var session: ClientSession = harness.join("Rester", Helpers.EMPTY_HOUSE)
	session.character.stats.hp = 20
	harness.send(session, CharacterPackets.hp_regen(0, 0, 0))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(
		replies,
		[CharacterPackets.stat_changed({ "hp": 30 }), UserEffectPackets.user_effect_heal(10)] as Array[Dictionary],
	)
	# Too soon after the last one: ignored.
	harness.send(session, CharacterPackets.hp_regen(0, 0, 0))
	assert_eq(harness.step(session, GameServer.REGEN_MIN_GAP_MS - 100), [] as Array[Dictionary])
	harness.send(session, CharacterPackets.hp_regen(0, 0, 0))
	assert_eq(harness.step(session, 100)[0], CharacterPackets.stat_changed({ "hp": 40 }))


func test_hp_regen_follows_the_map_recovery_rate() -> void:
	var session: ClientSession = harness.join("Sauna", SAUNA)
	session.character.stats.hp = 20
	harness.send(session, CharacterPackets.hp_regen(0, 0, 0))
	assert_eq(harness.step(session)[0], CharacterPackets.stat_changed({ "hp": 40 }), "10 × 2.0")


func test_hp_regen_at_full_hp_does_nothing() -> void:
	var session: ClientSession = harness.join("Healthy", Helpers.EMPTY_HOUSE)
	harness.send(session, CharacterPackets.hp_regen(0, 0, 0))
	assert_eq(harness.step(session), [] as Array[Dictionary])


## MP regenerates whatever HP is at: the pools are independent, and a character who is hurt and out of MP gets
## both back.
func test_mp_regen_does_not_wait_for_full_hp() -> void:
	var session: ClientSession = harness.join("Thinker", Helpers.EMPTY_HOUSE)
	session.character.stats.mp = 1
	session.character.stats.hp = 49
	harness.send(session, CharacterPackets.mp_regen())
	assert_eq(harness.step(session), [CharacterPackets.stat_changed({ "mp": 4 })] as Array[Dictionary])
	session.character.stats.hp = 50
	session.character.stats.mp = 1
	harness.send(session, CharacterPackets.mp_regen())
	assert_eq(
		harness.step(session, GameServer.REGEN_MIN_GAP_MS),
		[CharacterPackets.stat_changed({ "mp": 4 })] as Array[Dictionary],
	)


func test_dead_characters_do_not_regenerate() -> void:
	var session: ClientSession = harness.join("Corpse", Helpers.EMPTY_HOUSE)
	session.character.stats.hp = 0
	harness.send(session, CharacterPackets.hp_regen(0, 0, 0))
	assert_eq(harness.step(session), [] as Array[Dictionary])


func test_chair_adds_its_recovery_to_the_regen() -> void:
	var session: ClientSession = harness.join("Sitter", Helpers.HENESYS, null, [], { CHAIR: 1 })
	harness.send(session, CharacterPackets.sit(-1, CHAIR))
	assert_eq(harness.step(session), [CharacterPackets.sit_result(-1, CHAIR)] as Array[Dictionary])
	assert_eq(session.character.chair_id, CHAIR)
	session.character.stats.hp = 1
	harness.send(session, CharacterPackets.hp_regen(0, 0, 0))
	assert_eq(harness.step(session)[0], CharacterPackets.stat_changed({ "hp": 41 }), "1 + 10 + 30")


func test_sitting_on_a_map_seat_and_standing_up() -> void:
	var session: ClientSession = harness.join("Seated", Helpers.HENESYS)
	var watcher: ClientSession = harness.join("Seer", Helpers.HENESYS)
	harness.step(session)
	harness.send(session, CharacterPackets.sit(3, 0))
	assert_eq(harness.step(session), [CharacterPackets.sit_result(3, 0)] as Array[Dictionary])
	assert_eq(session.character.seat_id, 3)
	assert_eq(Harness.take(watcher), [UserPackets.user_chair(session.character.id, 3, 0)] as Array[Dictionary])
	harness.send(session, CharacterPackets.sit(-1, 0))
	assert_eq(harness.step(session), [CharacterPackets.sit_result(-1, 0)] as Array[Dictionary])
	assert_eq(session.character.seat_id, -1)
	assert_eq(Harness.take(watcher), [UserPackets.user_chair(session.character.id, -1, 0)] as Array[Dictionary])


func test_unknown_seat_or_unheld_chair_stands_up() -> void:
	var session: ClientSession = harness.join("Standing", Helpers.HENESYS)
	var seats: int = Assets.map(Helpers.HENESYS).seats.size()
	harness.send(session, CharacterPackets.sit(seats, 0))
	assert_eq(harness.step(session), [CharacterPackets.sit_result(-1, 0)] as Array[Dictionary])
	harness.send(session, CharacterPackets.sit(-1, CHAIR))
	assert_eq(harness.step(session), [CharacterPackets.sit_result(-1, 0)] as Array[Dictionary])
	assert_eq(session.character.chair_id, 0)


func test_poison_drains_hp_down_to_one() -> void:
	var session: ClientSession = harness.join("Poisoned", Helpers.EMPTY_HOUSE)
	session.character.stats.temporary.set_stat(TemporaryStats.POISON, 20, 125, 600000)
	session.character.next_poison_ms = harness.server.now_ms
	harness.tick()
	assert_eq(session.character.stats.hp, 30)
	harness.tick(ServerBuffs.POISON_TICK_MS)
	assert_eq(session.character.stats.hp, 10)
	harness.tick(ServerBuffs.POISON_TICK_MS)
	assert_eq(session.character.stats.hp, 1)
	harness.tick(ServerBuffs.POISON_TICK_MS)
	assert_eq(session.character.stats.hp, 1)
