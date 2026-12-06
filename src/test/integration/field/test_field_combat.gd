## Mobs and combat on the server (server_field.gd, server_mob.gd): mob control and moves, attack
## damage lines, kills, EXP sharing and level ups, skill costs and ammo, and respawning.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

## Three Snails (beginner): 3 MP and one Snail Shell per cast.
const THREE_SNAILS: int = 1000
const SNAIL_SHELL: int = 4000001
## Bronze arrows for a shot.
const ARROWS: int = 2060000
const STARS: int = 2070000

var harness: Harness


func before_each() -> void:
	seed(11)
	harness = Harness.new()


func test_attack_lowers_mob_hp_and_sends_the_indicator() -> void:
	var session: ClientSession = harness.join("Fighter", Helpers.EMPTY_HOUSE)
	var mob: ServerMob = Helpers.first_mob(session)
	harness.send(session, Helpers.melee([Helpers.target(mob.id, [20, 30])]))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(mob.hp, 92)
	assert_eq(mob.damage_by, { session.character.id: 50 } as Dictionary[int, int])
	# 92 / 142 = 64 %.
	assert_eq(replies, [MobPackets.mob_hp_indicator(mob.id, 64)] as Array[Dictionary])
	assert_true(mob.aggro, "the controller's hit provokes the mob")


func test_attack_with_no_lines_sends_no_indicator() -> void:
	var session: ClientSession = harness.join("Whiff", Helpers.EMPTY_HOUSE)
	var mob: ServerMob = Helpers.first_mob(session)
	harness.send(session, Helpers.melee([Helpers.target(mob.id, [])]))
	assert_eq(harness.step(session), [] as Array[Dictionary])
	assert_eq(mob.hp, mob.max_hp)


## A miss shows no HP bar or name until the attacker has hit the mob (live).
func test_miss_sends_no_indicator_until_a_hit() -> void:
	var session: ClientSession = harness.join("Misser", Helpers.EMPTY_HOUSE)
	var mob: ServerMob = Helpers.first_mob(session)
	harness.send(session, Helpers.melee([Helpers.target(mob.id, [0])]))
	assert_eq(harness.step(session), [] as Array[Dictionary], "a first miss")
	harness.send(session, Helpers.melee([Helpers.target(mob.id, [50])]))
	assert_eq(harness.step(session), [MobPackets.mob_hp_indicator(mob.id, 64)] as Array[Dictionary], "a hit")
	harness.send(session, Helpers.melee([Helpers.target(mob.id, [0])]))
	assert_eq(harness.step(session), [MobPackets.mob_hp_indicator(mob.id, 64)] as Array[Dictionary], "a later miss")


func test_attack_on_a_missing_mob_is_ignored() -> void:
	var session: ClientSession = harness.join("Ghost", Helpers.EMPTY_HOUSE)
	harness.send(session, Helpers.melee([Helpers.target(999, [50])]))
	assert_eq(harness.step(session), [] as Array[Dictionary])


func test_negative_damage_heals_nothing() -> void:
	var session: ClientSession = harness.join("Cheat", Helpers.EMPTY_HOUSE)
	var mob: ServerMob = Helpers.first_mob(session)
	harness.send(session, Helpers.melee([Helpers.target(mob.id, [-500])]))
	harness.step(session)
	assert_eq(mob.hp, mob.max_hp)


func test_attack_is_relayed_to_the_others() -> void:
	var attacker: ClientSession = harness.join("Swinger", Helpers.EMPTY_HOUSE)
	var watcher: ClientSession = harness.join("Watcher", Helpers.EMPTY_HOUSE)
	harness.step(attacker)
	var mob: ServerMob = Helpers.first_mob(attacker)
	var attack: Dictionary = Helpers.melee([Helpers.target(mob.id, [10])])
	harness.send(attacker, attack)
	harness.tick()
	var seen: Array[Dictionary] = Harness.take(watcher)
	assert_eq(Harness.ops(seen), [Packet.USER_ATTACK] as Array[int])
	assert_eq(seen[0], UserPackets.user_attack(attacker.character.id, MessageCodec.round_trip(attack)))


func test_kill_removes_the_mob_and_gives_exp_with_a_level_up() -> void:
	var session: ClientSession = harness.join("Killer", Helpers.EMPTY_HOUSE)
	var mob: ServerMob = Helpers.first_mob(session)
	var replies: Array[Dictionary] = Helpers.kill(harness, session, mob)
	assert_false(session.field.mobs.has(mob.id))
	var stats: CharacterStats = session.character.stats
	# 15 EXP is exactly level 1's need: level 2 with 0 EXP left, HP and MP refilled.
	assert_eq(stats.level, 2)
	assert_eq(stats.experience, 0)
	assert_eq(stats.hp, session.character.get_max_hp())
	assert_eq(stats.mp, session.character.get_max_mp())
	assert_eq(
		Harness.first_op(replies, Packet.MOB_LEAVE_FIELD),
		MobPackets.mob_leave_field(mob.id, MobPackets.DEAD_KILLED),
	)
	assert_eq(Harness.first_op(replies, Packet.MESSAGE), MessagePackets.inc_exp(15, true, false, 0))
	var changes: Array[Dictionary] = Harness.with_op(replies, Packet.STAT_CHANGED)
	assert_eq(changes.size(), 1)
	assert_snapshot("field/combat_level_up_stats", changes[0])
	# The field's growth relay runs in the same tick: the level-up screenshot.
	assert_true(CharacterPackets.auto_screenshot(ServerField.LEVEL_UP_SHOT_MS) in replies)


func test_kill_snapshot_of_the_whole_reply() -> void:
	var session: ClientSession = harness.join("Snap", Helpers.EMPTY_HOUSE)
	var replies: Array[Dictionary] = Helpers.kill(harness, session, Helpers.first_mob(session))
	assert_snapshot("field/combat_kill_replies", Harness.ops(replies))


func test_level_up_is_shown_to_the_others() -> void:
	var killer: ClientSession = harness.join("Riser", Helpers.EMPTY_HOUSE)
	var watcher: ClientSession = harness.join("Clapper", Helpers.EMPTY_HOUSE)
	harness.step(killer)
	Helpers.kill(harness, killer, Helpers.first_mob(killer))
	harness.tick()
	var seen: Array[Dictionary] = Harness.take(watcher)
	var effect: Dictionary = RemoteEffectPackets.user_effect_remote(killer.character.id, RemoteEffectPackets.LEVEL_UP)
	assert_true(effect in seen)


func test_kill_frees_the_point_for_the_cooldown() -> void:
	var session: ClientSession = harness.join("Clearer", Helpers.EMPTY_HOUSE)
	var mob: ServerMob = Helpers.first_mob(session)
	var point: ServerField.SpawnPoint = session.field.points[mob.spawn_point]
	Helpers.kill(harness, session, mob)
	assert_eq(point.mob_id, 0)
	assert_eq(point.ready_ms, harness.server.now_ms + ServerField.POINT_COOLDOWN_MS)


func test_exp_is_shared_by_damage_between_two_attackers() -> void:
	var first: ClientSession = harness.join("Half", Helpers.EMPTY_HOUSE)
	var second: ClientSession = harness.join("Other", Helpers.EMPTY_HOUSE)
	harness.step(first)
	var mob: ServerMob = Helpers.first_mob(first)
	harness.send(second, Helpers.melee([Helpers.target(mob.id, [42])]))
	harness.tick()
	harness.send(first, Helpers.melee([Helpers.target(mob.id, [100])]))
	harness.tick()
	# Each is a party of one: 15 × 100 / 142 = 10.56 → 11 (the best attacker), 15 × 42 / 142 → 4.
	var to_first: Array[Dictionary] = Harness.take(first)
	var to_second: Array[Dictionary] = Harness.take(second)
	assert_eq(Harness.first_op(to_first, Packet.MESSAGE), MessagePackets.inc_exp(11, true, false, 0))
	assert_eq(Harness.first_op(to_second, Packet.MESSAGE), MessagePackets.inc_exp(4, false, false, 0))
	assert_eq(first.character.stats.experience, 11)
	assert_eq(second.character.stats.experience, 4)


func test_dead_attacker_gets_no_exp() -> void:
	var first: ClientSession = harness.join("Alive", Helpers.EMPTY_HOUSE)
	var second: ClientSession = harness.join("Fallen", Helpers.EMPTY_HOUSE)
	harness.step(first)
	var mob: ServerMob = Helpers.first_mob(first)
	harness.send(second, Helpers.melee([Helpers.target(mob.id, [42])]))
	harness.tick()
	second.character.stats.hp = 0
	harness.send(first, Helpers.melee([Helpers.target(mob.id, [100])]))
	harness.tick()
	assert_eq(second.character.stats.experience, 0)
	assert_eq(first.character.stats.experience, 11)


func test_exp_rate_and_no_exp_switches() -> void:
	var session: ClientSession = harness.join("Rated", Helpers.SNAIL_GROUND)
	session.character.dev.exp_rate = 3.0
	Helpers.kill(harness, session, Helpers.first_mob(session))
	assert_eq(session.character.stats.experience, 6, "2 EXP × 3")
	session.character.dev.no_exp = true
	Helpers.kill(harness, session, Helpers.first_mob(session))
	assert_eq(session.character.stats.experience, 6, "/toggleexp stops EXP")


func test_curse_halves_the_exp() -> void:
	var session: ClientSession = harness.join("Cursed", Helpers.EMPTY_HOUSE)
	session.character.stats.temporary.set_stat(TemporaryStats.CURSE, 1, 124, 600000)
	Helpers.kill(harness, session, Helpers.first_mob(session))
	assert_eq(session.character.stats.experience, 7, "15 / 2")


func test_mob_move_is_relayed_and_acknowledged() -> void:
	var controller: ClientSession = harness.join("Driver", Helpers.EMPTY_HOUSE)
	var other: ClientSession = harness.join("Rider", Helpers.EMPTY_HOUSE)
	harness.step(controller)
	var mob: ServerMob = Helpers.first_mob(controller)
	var path: Array = [[0, mob.x + 5, mob.y, 0, 0, 2, mob.foothold_id, 0, 30]]
	harness.send(controller, MobPackets.mob_move(mob.id, -1, 0, false, mob.x + 5, mob.y, mob.foothold_id, path))
	harness.tick()
	assert_eq(mob.x, int(path[0][1]))
	assert_eq(Harness.take(other), [MobPackets.mob_moved(mob.id, -1, path)] as Array[Dictionary])
	var ack: Dictionary = MobPackets.mob_ctrl_ack(mob.id, false, mob.mp, 0, 0)
	assert_eq(Harness.take(controller), [ack] as Array[Dictionary])


func test_mob_move_from_a_non_controller_is_ignored() -> void:
	harness.join("Driver", Helpers.EMPTY_HOUSE)
	var other: ClientSession = harness.join("Pretender", Helpers.EMPTY_HOUSE)
	harness.step(other)
	var mob: ServerMob = Helpers.first_mob(other)
	var x: int = mob.x
	harness.send(other, MobPackets.mob_move(mob.id, -1, 0, false, x + 50, mob.y, mob.foothold_id))
	assert_eq(harness.step(other), [] as Array[Dictionary])
	assert_eq(mob.x, x)


func test_provoked_mob_may_attack() -> void:
	var session: ClientSession = harness.join("Provoker", Helpers.EMPTY_HOUSE)
	var mob: ServerMob = Helpers.first_mob(session)
	harness.send(session, Helpers.melee([Helpers.target(mob.id, [1])]))
	harness.step(session)
	harness.send(session, MobPackets.mob_move(mob.id, -1, 0, true, mob.x, mob.y, mob.foothold_id))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(replies, [MobPackets.mob_ctrl_ack(mob.id, true, mob.mp, 0, 0)] as Array[Dictionary])


func test_skill_attack_spends_mp_and_its_item() -> void:
	var stats: CharacterStats = Helpers.make_stats("Snailer")
	stats.skills[THREE_SNAILS] = 1
	var session: ClientSession = harness.join("Snailer", Helpers.EMPTY_HOUSE, stats, [], { SNAIL_SHELL: 3 })
	var mob: ServerMob = Helpers.first_mob(session)
	var attack: Dictionary = CombatPackets.attack(Packet.MELEE_ATTACK, THREE_SNAILS, 1, [Helpers.target(mob.id, [10])])
	harness.send(session, attack)
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(session.character.stats.mp, 2, "5 MP − 3")
	assert_eq(session.character.inventory.count_item(SNAIL_SHELL), 2)
	var expected: Array[Dictionary] = [
		CharacterPackets.stat_changed({ "hp": 50, "mp": 2 }),
		InventoryPackets.inventory_operation(ItemData.Tab.ETC, { 1: [SNAIL_SHELL, 2] }),
		MobPackets.mob_hp_indicator(mob.id, 92),
	]
	assert_eq(replies, expected)


func test_shot_takes_its_ammunition() -> void:
	var session: ClientSession = harness.join("Archer", Helpers.EMPTY_HOUSE, null, [], { ARROWS: 100 })
	var mob: ServerMob = Helpers.first_mob(session)
	var shot: Dictionary = CombatPackets.attack(
		Packet.SHOOT_ATTACK,
		0,
		0,
		[Helpers.target(mob.id, [5])],
		[1, ARROWS, 1],
	)
	harness.send(session, shot)
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(session.character.inventory.count_item(ARROWS), 99)
	assert_eq(replies[0], InventoryPackets.inventory_operation(ItemData.Tab.USE, { 1: [ARROWS, 99] }))
	# A shot naming the wrong item takes nothing.
	shot = CombatPackets.attack(Packet.SHOOT_ATTACK, 0, 0, [Helpers.target(mob.id, [5])], [1, 2061000, 1])
	harness.send(session, shot)
	harness.step(session)
	assert_eq(session.character.inventory.count_item(ARROWS), 99)


## Throwing the last star leaves the stack behind at 0, which is what a shop recharges (items.md "Ammo" 4). The
## last arrow, which is not rechargeable, clears its slot.
func test_the_last_star_keeps_its_slot_and_the_last_arrow_does_not() -> void:
	var session: ClientSession = harness.join("Thrower", Helpers.EMPTY_HOUSE, null, [], { STARS: 1, ARROWS: 1 })
	var mob: ServerMob = Helpers.first_mob(session)
	var slots: Dictionary = session.character.inventory.tabs[ItemData.Tab.USE]
	for ammo: int in [STARS, ARROWS]:
		var slot: int = (slots.keys() as Array).filter(
			func(index: int) -> bool:
				return int(slots[index][0]) == ammo,
		)[0]
		harness.send(
			session,
			CombatPackets.attack(Packet.SHOOT_ATTACK, 0, 0, [Helpers.target(mob.id, [1])], [slot, ammo, 1]),
		)
		var replies: Array[Dictionary] = harness.step(session)
		var kept: bool = ammo == STARS
		assert_eq(
			replies[0],
			InventoryPackets.inventory_operation(ItemData.Tab.USE, { slot: [ammo, 0] if kept else [] }),
			"the emptied stack stays" if kept else "the emptied slot is cleared",
		)
		assert_eq(slots.has(slot), kept)


func test_soul_arrow_shots_use_no_ammunition() -> void:
	var session: ClientSession = harness.join("Soul", Helpers.EMPTY_HOUSE, null, [], { ARROWS: 100 })
	session.character.stats.temporary.set_stat(TemporaryStats.SOUL_ARROW, 1, 3101004, 600000)
	var mob: ServerMob = Helpers.first_mob(session)
	harness.send(
		session,
		CombatPackets.attack(Packet.SHOOT_ATTACK, 0, 0, [Helpers.target(mob.id, [5])], [1, ARROWS, 1]),
	)
	harness.step(session)
	assert_eq(session.character.inventory.count_item(ARROWS), 100)


func test_killed_mob_respawns_on_the_next_wave() -> void:
	var session: ClientSession = harness.join("Farmer", Helpers.EMPTY_HOUSE)
	var before: int = session.field.mobs.size()
	Helpers.kill(harness, session, Helpers.first_mob(session))
	assert_eq(session.field.mobs.size(), before - 1)
	# The first wave is WAVE_MS after the first arrival.
	harness.tick(ServerField.WAVE_MS)
	var replies: Array[Dictionary] = Harness.take(session)
	var spawned: Array[Dictionary] = Harness.with_op(replies, Packet.MOB_ENTER_FIELD)
	assert_eq(spawned.size(), 1)
	assert_eq(int(spawned[0]["appear_type"]), MobPackets.APPEAR_REGEN)
	assert_eq(session.field.mobs.size(), before)
	assert_eq(Harness.with_op(replies, Packet.MOB_CHANGE_CONTROLLER).size(), 1)


func test_capacity_grows_with_more_characters() -> void:
	var first: ClientSession = harness.join("One", Helpers.SNAIL_GROUND)
	# The map's area and mob rate give 18 mobs (of its 40 points) for one character.
	assert_eq(first.field.base_capacity, 18)
	assert_eq(first.field.mobs.size(), 18)
	for index: int in 5:
		harness.join("More%d" % index, Helpers.SNAIL_GROUND)
	harness.tick(ServerField.WAVE_MS)
	assert_eq(first.field.mobs.size(), 18, "up to six characters share one's capacity")
	for index: int in 5:
		harness.join("Extra%d" % index, Helpers.SNAIL_GROUND)
	harness.tick(ServerField.WAVE_MS)
	# Eleven characters: 18 + floor(0.75 × 6) = 22.
	assert_eq(first.field.mobs.size(), 22)


## The capacities MeowDB's spawn model lists (cw-systems.md §18), at the mob rates it lists them with.
func test_base_capacity_matches_the_spawn_model() -> void:
	var listed: Dictionary[int, Array] = {
		10005053: [0.7, 18], # Sleepy Dungeon IV
		10003093: [1.0, 40], # Dangerous Croko I
		10001010: [0.9, 18], # Henesys Hunting Ground I
		10001011: [1.3, 15], # Henesys Hunting Ground II
		10003080: [0.5, 17], # Construction Site North of Kerning City
		10005062: [0.5, 21], # Ant Tunnel III (before CW v2.1.0 raised its rate to 0.6)
	}
	for map_id: int in listed:
		var map: MapData = Assets.map(map_id).duplicate()
		map.info = map.info.duplicate()
		map.info.mob_rate = listed[map_id][0]
		assert_eq(ServerField.get_base_capacity(map), listed[map_id][1], str(map_id))


## A new mob waits while another one stands within 100 px of its point.
func test_a_point_waits_while_a_mob_stands_close() -> void:
	var session: ClientSession = harness.join("Crowd", Helpers.EMPTY_HOUSE)
	var victim: ServerMob = Helpers.first_mob(session)
	var point: ServerField.SpawnPoint = session.field.points[victim.spawn_point]
	var other: ServerMob = session.field.mobs.values()[1]
	Helpers.kill(harness, session, victim)
	other.x = point.life.x + 60
	other.y = point.life.cy
	harness.tick(ServerField.WAVE_MS * 2)
	assert_eq(point.mob_id, 0, "a mob 60 px away holds it")
	other.x = point.life.x + 160
	harness.tick(ServerField.WAVE_MS)
	assert_ne(point.mob_id, 0, "refilled once it moved off")


func test_respawn_override_brings_mobs_back_at_once() -> void:
	var session: ClientSession = harness.join("Admin", Helpers.EMPTY_HOUSE)
	session.character.dev.respawn_ms = 0
	Helpers.kill(harness, session, Helpers.first_mob(session))
	harness.tick()
	assert_eq(session.field.mobs.size(), 6)


func test_mob_spawns_snapshot_for_a_seeded_world() -> void:
	var session: ClientSession = harness.join("Seeded", Helpers.SNAIL_GROUND)
	var positions: Array = []
	for mob_id: int in Helpers.mob_ids(session):
		var mob: ServerMob = session.field.mobs[mob_id]
		positions.append([mob.id, mob.data.id, mob.spawn_point, mob.x, mob.y])
	assert_snapshot("field/combat_snail_ground_spawns", positions)
