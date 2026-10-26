## Character growth and skills on the server: AP and SP requests (character_growth.gd), key
## bindings, and buff skills (server_buffs.gd: costs, cooldowns, toggles, cancel, expiry, Recovery).
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

## Beginner skills: Recovery (REGEN 4 HP per 5 s for 30 s, 5 MP, 120 s cooldown), Nimble Feet
## (speed +10 for 10 s, 4 MP, 180 s cooldown).
const RECOVERY: int = 1001
const NIMBLE_FEET: int = 1002
## Warrior: Iron Body (PDD rate +20 % for 300 s at level 1, 15 MP).
const IRON_BODY: int = 1001000
const WARRIOR_BASE_SKILL: int = 1000000
## Magician: Magic Guard (a toggle).
const MAGIC_GUARD: int = 2001000

var harness: Harness


func before_each() -> void:
	seed(17)
	harness = Harness.new()


## A character who learned [param skills] (id → level), with [param max_mp].
func _caster(
	character_name: String,
	skills: Dictionary,
	job: int = 0,
	max_mp: int = 50,
) -> ClientSession:
	var stats: CharacterStats = Helpers.make_stats(character_name, 10, job)
	stats.max_mp = max_mp
	for skill_id: int in skills:
		stats.skills[skill_id] = int(skills[skill_id])
	return harness.join(character_name, Helpers.HENESYS, stats)


func test_ap_raises_a_basic_stat() -> void:
	var stats: CharacterStats = Helpers.make_stats("Grower")
	stats.ap = 5
	var session: ClientSession = harness.join("Grower", Helpers.HENESYS, stats)
	harness.send(session, CharacterPackets.ability_up("strength", 2))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(
		replies,
		[CharacterPackets.stat_changed({ "ap": 3, "strength": 14 }, true)] as Array[Dictionary],
	)


func test_ap_refusals_still_answer() -> void:
	var stats: CharacterStats = Helpers.make_stats("Broke")
	stats.ap = 1
	var session: ClientSession = harness.join("Broke", Helpers.HENESYS, stats)
	var answer: Array[Dictionary] = [CharacterPackets.stat_changed({ "ap": 1 }, true)]
	harness.send(session, CharacterPackets.ability_up("strength", 2))
	assert_eq(harness.step(session), answer, "more than held")
	harness.send(session, CharacterPackets.ability_up("level", 1))
	assert_eq(harness.step(session), answer, "not an AP stat")
	session.character.stats.hp = 0
	harness.send(session, CharacterPackets.ability_up("strength", 1))
	assert_eq(harness.step(session), answer, "dead")
	assert_eq(session.character.stats.strength, 12)


func test_ap_on_max_hp_rolls_seeded() -> void:
	var stats: CharacterStats = Helpers.make_stats("Tank")
	stats.ap = 5
	var session: ClientSession = harness.join("Tank", Helpers.HENESYS, stats)
	var rolls: Array = []
	for index: int in 5:
		harness.send(session, CharacterPackets.ability_up("max_hp", 1))
		harness.step(session)
		rolls.append(session.character.stats.max_hp)
	assert_snapshot("field/skills_max_hp_ap_rolls", rolls)
	assert_eq(session.character.stats.hp_mp_ap, 5)
	assert_eq(session.character.stats.ap_max_hp, session.character.stats.max_hp - 50)


func test_sp_raises_a_job_skill() -> void:
	var stats: CharacterStats = Helpers.make_stats("Learner", 10, 100)
	stats.sp[100] = 3
	var session: ClientSession = harness.join("Learner", Helpers.HENESYS, stats)
	harness.send(session, SkillPackets.skill_up(WARRIOR_BASE_SKILL, 1))
	var replies: Array[Dictionary] = harness.step(session)
	var sp: Dictionary[int, int] = { 100: 2 }
	var expected: Array[Dictionary] = [
		CharacterPackets.stat_changed({ "sp": sp }),
		SkillPackets.skill_changed({ WARRIOR_BASE_SKILL: 1 }, true),
	]
	assert_eq(replies, expected)
	assert_eq(session.character.stats.get_skill_level(WARRIOR_BASE_SKILL), 1)


func test_sp_refused_for_another_job_or_without_sp() -> void:
	var stats: CharacterStats = Helpers.make_stats("Wrong", 10, 100)
	stats.sp[100] = 3
	var session: ClientSession = harness.join("Wrong", Helpers.HENESYS, stats)
	harness.send(session, SkillPackets.skill_up(MAGIC_GUARD, 1))
	assert_eq(harness.step(session), [SkillPackets.skill_changed({ }, true)] as Array[Dictionary])
	harness.send(session, SkillPackets.skill_up(WARRIOR_BASE_SKILL, 4))
	assert_eq(
		harness.step(session),
		[SkillPackets.skill_changed({ }, true)] as Array[Dictionary],
		"only 3 SP",
	)


func test_key_binding_changes_and_unbinds() -> void:
	var session: ClientSession = harness.join("Binder", Helpers.HENESYS)
	var bindings: Dictionary = session.character.key_settings.presets[0].bindings
	harness.send(
		session,
		KeyMapPackets.change_key_map(0, { 2: [KeyMapData.Type.SKILL, RECOVERY], 3: [0, 0] }),
	)
	assert_eq(harness.step(session), [] as Array[Dictionary], "no answer")
	assert_eq(bindings[2], [KeyMapData.Type.SKILL, RECOVERY])
	assert_false(bindings.has(3))
	# A right-hand alias and an unknown code are ignored, as is a preset that doesn't exist.
	harness.send(session, KeyMapPackets.change_key_map(0, { ScanCodes.RIGHT_SHIFT: [1, 1], 9999: [1, 1] }))
	harness.send(session, KeyMapPackets.change_key_map(KeySettingsData.PRESETS + 1, { 2: [1, 1] }))
	harness.step(session)
	assert_false(bindings.has(ScanCodes.RIGHT_SHIFT))
	assert_false(bindings.has(9999))
	assert_eq(bindings[2], [KeyMapData.Type.SKILL, RECOVERY])


func test_key_preset_selection() -> void:
	var session: ClientSession = harness.join("Presets", Helpers.HENESYS)
	harness.send(session, KeyMapPackets.select_key_preset(2))
	assert_eq(harness.step(session), [KeyMapPackets.key_preset(2)] as Array[Dictionary])
	assert_eq(session.character.key_settings.active, 2)
	harness.send(session, KeyMapPackets.select_key_preset(KeySettingsData.PRESETS))
	assert_eq(harness.step(session), [] as Array[Dictionary])
	assert_eq(session.character.key_settings.active, 2)


func test_quick_slot_keys_need_the_full_set() -> void:
	var session: ClientSession = harness.join("Quick", Helpers.HENESYS)
	var keys: Array[int] = []
	for index: int in KeyMapData.CLASSIC_QUICK_SLOTS.size():
		keys.append(59 + index)
	harness.send(session, KeyMapPackets.change_quick_slot_keys(keys))
	harness.step(session)
	assert_eq(session.character.key_settings.quick_slot_keys, keys)
	var short: Array[int] = [2, 3]
	harness.send(session, KeyMapPackets.change_quick_slot_keys(short))
	harness.step(session)
	assert_eq(session.character.key_settings.quick_slot_keys, keys)


func test_buff_skill_spends_mp_sets_the_stat_and_cooldown() -> void:
	var session: ClientSession = _caster("Nimble", { NIMBLE_FEET: 1 })
	var watcher: ClientSession = harness.join("Watcher", Helpers.HENESYS)
	harness.step(session)
	harness.send(session, SkillPackets.skill_use(NIMBLE_FEET, 1, 0, 0))
	var replies: Array[Dictionary] = harness.step(session)
	var expected: Array[Dictionary] = [
		SkillPackets.temporary_stat_set({ TemporaryStats.SPEED: [10, NIMBLE_FEET, 10000] }, { }),
		SkillPackets.skill_cooldown(NIMBLE_FEET, 180000),
		CharacterPackets.stat_changed({ "hp": 50, "mp": 46 }, true),
	]
	assert_eq(replies, expected)
	assert_eq(session.character.skill_cooldowns[NIMBLE_FEET], harness.server.now_ms + 180000)
	var seen: Array[Dictionary] = Harness.take(watcher)
	var cast: Dictionary = RemoteEffectPackets.user_effect_remote(
		session.character.id,
		RemoteEffectPackets.SKILL_USE,
		{ "skill_id": NIMBLE_FEET, "skill_level": 1 },
	)
	var speed: Dictionary = UserPackets.user_temporary_set(
		session.character.id,
		{ TemporaryStats.SPEED: [10, NIMBLE_FEET] },
	)
	assert_eq(seen, [cast, speed] as Array[Dictionary])


func test_buff_expires_and_the_cooldown_ends() -> void:
	var session: ClientSession = _caster("Expiring", { NIMBLE_FEET: 1 })
	harness.send(session, SkillPackets.skill_use(NIMBLE_FEET, 1, 0, 0))
	harness.step(session)
	# The buff ends on the update at its end time (20116d6).
	harness.tick(10000 - Harness.TICK_MS)
	assert_true(session.character.stats.temporary.has_stat(TemporaryStats.SPEED))
	var replies: Array[Dictionary] = harness.step(session)
	assert_eq(
		replies,
		[SkillPackets.temporary_stat_reset({ TemporaryStats.SPEED: [NIMBLE_FEET] })] as Array[Dictionary],
	)
	harness.tick(180000 - 10000 - Harness.TICK_MS)
	assert_true(session.character.skill_cooldowns.has(NIMBLE_FEET))
	assert_eq(harness.step(session), [SkillPackets.skill_cooldown(NIMBLE_FEET, 0)] as Array[Dictionary])
	assert_false(session.character.skill_cooldowns.has(NIMBLE_FEET))


func test_buff_skill_refusals() -> void:
	var refused: Array[Dictionary] = [CharacterPackets.stat_changed({ }, true)]
	var session: ClientSession = _caster("Refused", { NIMBLE_FEET: 1 }, 0, 3)
	harness.send(session, SkillPackets.skill_use(RECOVERY, 1, 0, 0))
	assert_eq(harness.step(session), refused, "not learned")
	harness.send(session, SkillPackets.skill_use(NIMBLE_FEET, 2, 0, 0))
	assert_eq(harness.step(session), refused, "the wrong level")
	harness.send(session, SkillPackets.skill_use(NIMBLE_FEET, 1, 0, 0))
	assert_eq(harness.step(session), refused, "3 MP for a 4 MP skill")
	session.character.stats.max_mp = 50
	session.character.stats.mp = 50
	session.character.skill_cooldowns[NIMBLE_FEET] = harness.server.now_ms + 100000
	harness.send(session, SkillPackets.skill_use(NIMBLE_FEET, 1, 0, 0))
	assert_eq(harness.step(session), refused, "cooling down")
	assert_false(session.character.stats.temporary.has_stat(TemporaryStats.SPEED))


func test_attack_skill_is_not_a_buff() -> void:
	var session: ClientSession = _caster("Attacker", { 1000: 1 })
	harness.send(session, SkillPackets.skill_use(1000, 1, 0, 0))
	assert_eq(harness.step(session), [CharacterPackets.stat_changed({ }, true)] as Array[Dictionary])


func test_recovery_heals_every_five_seconds() -> void:
	var session: ClientSession = _caster("Recovering", { RECOVERY: 1 })
	session.character.stats.hp = 10
	harness.send(session, SkillPackets.skill_use(RECOVERY, 1, 0, 0))
	harness.step(session)
	assert_eq(session.character.stats.temporary.get_n(TemporaryStats.REGEN), 4)
	harness.tick(ServerBuffs.RECOVERY_TICK_MS - 1)
	assert_eq(session.character.stats.hp, 10)
	var replies: Array[Dictionary] = harness.step(session, 1)
	assert_eq(
		replies,
		[UserEffectPackets.user_effect_heal(4), CharacterPackets.stat_changed({ "hp": 14 })] as Array[Dictionary],
	)
	harness.tick(ServerBuffs.RECOVERY_TICK_MS)
	assert_eq(session.character.stats.hp, 18)


func test_toggle_skill_second_use_cancels() -> void:
	var session: ClientSession = _caster("Guard", { MAGIC_GUARD: 1 }, 200)
	harness.send(session, SkillPackets.skill_use(MAGIC_GUARD, 1, 0, 0))
	var first: Array[Dictionary] = harness.step(session)
	var guard: Dictionary = Harness.first_op(first, Packet.TEMPORARY_STAT_SET)
	assert_eq(
		guard["regular"][TemporaryStats.MAGIC_GUARD],
		[30, MAGIC_GUARD, TemporaryStats.NO_END],
	)
	var mp: int = session.character.stats.mp
	harness.send(session, SkillPackets.skill_use(MAGIC_GUARD, 1, 0, 0))
	var second: Array[Dictionary] = harness.step(session)
	var expected: Array[Dictionary] = [
		SkillPackets.temporary_stat_reset({ TemporaryStats.MAGIC_GUARD: [MAGIC_GUARD] }),
		CharacterPackets.stat_changed({ }, true),
	]
	assert_eq(second, expected)
	assert_eq(session.character.stats.mp, mp, "turning it off is free")


func test_cancel_request_removes_the_buff() -> void:
	var session: ClientSession = _caster("Canceler", { IRON_BODY: 1 }, 100)
	harness.send(session, SkillPackets.skill_use(IRON_BODY, 1, 0, 0))
	harness.step(session)
	assert_true(
		session.character.stats.temporary.has_stat(TemporaryStats.INDIE_PDDR),
		"Iron Body is the indie PDD rate (stat 12)",
	)
	harness.send(session, SkillPackets.skill_cancel(IRON_BODY))
	assert_eq(
		harness.step(session),
		[SkillPackets.temporary_stat_reset({ TemporaryStats.INDIE_PDDR: [IRON_BODY] })],
	)
	harness.send(session, SkillPackets.skill_cancel(IRON_BODY))
	assert_eq(harness.step(session), [] as Array[Dictionary], "nothing left to cancel")
