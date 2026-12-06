## The server-side skill effects from CW's skill text (server_passives.gd, mob_debuffs.gd, server_field.gd):
## Axe Mastery's bleed, Claw Mastery's star retrieve, the HP absorbs, MP Eater and Steal's item.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

const AXE: int = 1312000
const CLAW: int = 1472000
const SPEAR: int = 1432000
const STARS: int = 2070000
## Todd's quest, which wants mob 1's drop.
const TODD_QUEST: int = 1005
## Enough attempts that a 25 % (or 12 %) roll both lands and fails.
const TRIES: int = 60

var harness: Harness


func before_each() -> void:
	seed(11)
	harness = Harness.new()


## A character with [param skills] (id → level) and [param job], wearing [param equipment].
func _join(
	character_name: String,
	map_id: int,
	job: int,
	skills: Dictionary,
	equipment: Array[int] = [],
	items: Dictionary[int, int] = { },
) -> ClientSession:
	var stats: CharacterStats = Harness.make_stats(character_name, 30, job)
	for skill_id: int in skills:
		stats.skills[skill_id] = int(skills[skill_id])
	return harness.join(character_name, map_id, stats, equipment, items)


func test_axe_mastery_bleeds_only_with_an_axe() -> void:
	var session: ClientSession = _join("Axer", Helpers.EMPTY_HOUSE, 110, { MobDebuffs.AXE_MASTERY: 20 }, [AXE])
	var mob: ServerMob = Helpers.first_mob(session)
	var bled: int = 0
	for attempt: int in TRIES:
		mob.hp = mob.max_hp
		harness.send(session, Helpers.melee([Helpers.target(mob.id, [1])]))
		for reply: Dictionary in harness.step(session):
			if int(reply["op"]) == Packet.MOB_STAT_SET and not (reply["dots"] as Array).is_empty():
				assert_eq(int(reply["dots"][0]["skill_id"]), MobDebuffs.AXE_MASTERY)
				assert_eq(int(reply["dots"][0]["ticks"]), 3)
				bled += 1
	assert_between(bled, 1, TRIES - 1, "a 25 % roll lands sometimes")
	# Without an axe nothing bleeds.
	var bare: ClientSession = _join("Bare", Helpers.EMPTY_HOUSE, 110, { MobDebuffs.AXE_MASTERY: 20 })
	for attempt: int in TRIES:
		mob.hp = mob.max_hp
		harness.send(bare, Helpers.melee([Helpers.target(mob.id, [1])]))
		for reply: Dictionary in harness.step(bare):
			assert_ne(int(reply["op"]), Packet.MOB_STAT_SET)


func test_claw_mastery_sometimes_keeps_the_stars() -> void:
	var session: ClientSession = _join(
		"Thrower",
		Helpers.EMPTY_HOUSE,
		410,
		{ ServerPassives.CLAW_MASTERY: 20 },
		[CLAW],
		{ STARS: 1000 },
	)
	var mob: ServerMob = Helpers.first_mob(session)
	for attempt: int in TRIES:
		mob.hp = mob.max_hp
		var shot: Dictionary = CombatPackets.attack(
			Packet.SHOOT_ATTACK,
			0,
			0,
			[Helpers.target(mob.id, [1])],
			[1, STARS, 1],
		)
		harness.send(session, shot)
		harness.step(session)
	var used: int = 1000 - session.character.inventory.count_item(STARS)
	assert_between(used, 1, TRIES - 1, "some shots keep their star, most use it")


func test_drain_heals_a_share_of_the_damage() -> void:
	var session: ClientSession = _join("Drainer", Helpers.EMPTY_HOUSE, 410, { ServerPassives.DRAIN: 30 })
	var character: ServerCharacter = session.character
	var healed: Array[int] = []
	for attempt: int in TRIES * 2:
		character.stats.hp = 1
		ServerPassives.on_absorb(harness.server, session, ServerPassives.DRAIN, 30, 100, 5000)
		if character.stats.hp > 1:
			healed.append(character.stats.hp - 1)
	assert_false(healed.is_empty(), "a 12 % roll lands sometimes")
	@warning_ignore("integer_division")
	var quarter: int = character.get_max_hp() / 4
	# 15 % of 100.
	assert_eq(healed[0], mini(15, quarter))
	# Capped at a quarter of max HP.
	character.stats.hp = 1
	var capped: int = 0
	for attempt: int in TRIES * 2:
		character.stats.hp = 1
		ServerPassives.on_absorb(harness.server, session, ServerPassives.DRAIN, 30, 999999, 999999)
		capped = maxi(capped, character.stats.hp - 1)
	assert_eq(capped, quarter)


## The two spear Final Attacks absorb as well, with no roll of their own: their "prop" is the proc that armed the
## skill. The cap is 15 % of max HP, and never more than the mob's own.
func test_the_spear_final_attacks_absorb_every_time() -> void:
	for skill_id: int in [ServerPassives.FINAL_ATTACK_SPEAR, ServerPassives.FINAL_ATTACK_POLEARM]:
		var session: ClientSession = _join("Spear%d" % skill_id, Helpers.EMPTY_HOUSE, 130, { skill_id: 30 })
		var character: ServerCharacter = session.character
		# Damage 100, so the absorbed share is the skill's "x" itself.
		var share: int = Assets.skill(skill_id).get_value(30, "x")
		@warning_ignore("integer_division")
		var cap: int = character.get_max_hp() * 15 / 100
		character.stats.hp = 1
		ServerPassives.on_absorb(harness.server, session, skill_id, 30, 100, 5000)
		assert_eq(character.stats.hp - 1, mini(share, cap), "x % of the damage, with no roll of its own")
		character.stats.hp = 1
		ServerPassives.on_absorb(harness.server, session, skill_id, 30, 999999, 999999)
		assert_eq(character.stats.hp - 1, cap, "at most 15 % of max HP")
		character.stats.hp = 1
		ServerPassives.on_absorb(harness.server, session, skill_id, 30, 999999, 7)
		assert_eq(character.stats.hp - 1, 7, "never more than the mob's max HP")


func test_mp_eater_takes_mob_mp_then_waits() -> void:
	var session: ClientSession = _join("Eater", Helpers.EMPTY_HOUSE, 210, { 2100000: 20 })
	var character: ServerCharacter = session.character
	var mob: ServerMob = Helpers.first_mob(session)
	var ate: bool = false
	for attempt: int in TRIES:
		character.stats.mp = 0
		if ServerPassives.on_magic_hit(harness.server, session, mob):
			ate = true
			break
	assert_true(ate, "a 50 % roll lands")
	# 50 % of 30 max MP, up to the mage's own max.
	assert_eq(character.stats.mp, mini(15, character.get_max_mp()))
	assert_eq(mob.mp, 15)
	# The 5 s lockout: nothing more until it ends.
	for attempt: int in TRIES:
		assert_false(ServerPassives.on_magic_hit(harness.server, session, mob))


## The absorb through a real cast: a spearman whose Final Attack is armed hits a mob with it and is healed.
func test_a_final_attack_cast_heals_its_caster() -> void:
	var skill_id: int = ServerPassives.FINAL_ATTACK_SPEAR
	var session: ClientSession = _join("Spearman", Helpers.MUSHROOM_EAST, 130, { skill_id: 30 }, [SPEAR])
	var character: ServerCharacter = session.character
	var mob: ServerMob = Helpers.first_mob(session)
	character.stats.temporary.set_stat(TemporaryStats.FINAL_ATTACK, skill_id, skill_id, harness.server.now_ms + 60000)
	character.stats.hp = 1
	harness.send(session, CombatPackets.attack(Packet.MELEE_ATTACK, skill_id, 30, [Helpers.target(mob.id, [100])]))
	harness.step(session)
	@warning_ignore("integer_division")
	var cap: int = character.get_max_hp() * 15 / 100
	var share: int = Assets.skill(skill_id).get_value(30, "x")
	assert_eq(character.stats.hp - 1, mini(share, cap), "x % of the 100 damage, under the 15 % cap")


func test_steal_drops_one_item_once() -> void:
	var session: ClientSession = _join("Thief", Helpers.MUSHROOM_EAST, 420, { MobDebuffs.STEAL: 30 })
	# Mob 1's only drop is Todd's quest item: it drops while the quest needs it.
	session.character.quests.apply(TODD_QUEST, QuestRecords.State.STARTED, "000")
	var mob: ServerMob = Helpers.first_mob(session)
	var field: ServerField = session.field
	var before: int = field.drops.size()
	for attempt: int in TRIES:
		mob.hp = mob.max_hp
		harness.send(
			session,
			CombatPackets.attack(Packet.MELEE_ATTACK, MobDebuffs.STEAL, 30, [Helpers.target(mob.id, [1])]),
		)
		harness.step(session)
	assert_true(mob.stolen)
	assert_eq(field.drops.size(), before + 1, "one stolen item, only once")
	var stolen: ServerDrop = field.drops.values()[-1]
	assert_eq(stolen.item_id, Helpers.TUTORIAL_DROP)
	assert_eq(stolen.count, 1)
