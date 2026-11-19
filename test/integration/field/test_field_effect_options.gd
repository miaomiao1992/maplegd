## Effects Settings on the server (server/server_effect_options.gd; avatar.md
## 33a, build note 2026-11-18 "Effects Settings" 1.1-1.2): the request's
## checks (alive, five 0 / 1 values), the answer the sender always gets, the
## broadcast to the map, QuestEx 90013 kept in step, the flags in every look
## the server sends and in what the database keeps.
extends "res://test/fixtures/cw_test.gd"

const Helpers = preload("res://test/integration/field/field_helpers.gd")
const Harness = preload("res://test/fixtures/server_harness.gd")

## wp_normal, wp_jump, wp_particle, cape, cap.
const NO_JUMP: Array = [1, 0, 1, 1, 1]
const NO_JUMP_RECORD: String = "cap=1;cape=1;wp_jump=0;wp_normal=1;wp_particle=1"
const ALL_ON: Array = [1, 1, 1, 1, 1]

var harness: Harness


func before_each() -> void:
	harness = Harness.new()


func _options(values: Array) -> int:
	return EffectOptions.from_values(values)


func test_a_change_answers_the_sender_and_tells_the_map() -> void:
	var changer: ClientSession = harness.join("Changer", Helpers.HENESYS)
	var watcher: ClientSession = harness.join("Watcher", Helpers.HENESYS)
	Harness.take(changer)
	assert_eq(changer.character.get_effect_options(), EffectOptions.ALL_ON, "all on by default")
	harness.send(changer, UserPackets.effect_options_change(NO_JUMP))
	var answer: Dictionary = UserPackets.effect_options(changer.character.id, NO_JUMP)
	# The record first (the client's look rebuilds read it), then the answer.
	assert_eq(
		harness.step(changer),
		[QuestPackets.quest_ex(EffectOptions.RECORD, NO_JUMP_RECORD), answer] as Array[Dictionary],
	)
	assert_eq(Harness.with_op(Harness.take(watcher), Packet.EFFECT_OPTIONS), [answer] as Array[Dictionary])
	assert_eq(changer.character.get_effect_options(), _options(NO_JUMP))
	assert_eq(changer.character.quests.ex[EffectOptions.RECORD], NO_JUMP_RECORD)


func test_the_same_flags_answer_only_the_sender() -> void:
	var changer: ClientSession = harness.join("Changer", Helpers.HENESYS)
	var watcher: ClientSession = harness.join("Watcher", Helpers.HENESYS)
	Harness.take(changer)
	harness.send(changer, UserPackets.effect_options_change(ALL_ON))
	assert_eq(harness.step(changer), [UserPackets.effect_options(changer.character.id, ALL_ON)] as Array[Dictionary])
	assert_eq(Harness.with_op(Harness.take(watcher), Packet.EFFECT_OPTIONS), [] as Array[Dictionary])
	assert_false(changer.character.quests.ex.has(EffectOptions.RECORD), "nothing changed: no record written")


func test_a_dead_character_is_refused_with_its_unchanged_flags() -> void:
	var changer: ClientSession = harness.join("Fallen", Helpers.HENESYS)
	var watcher: ClientSession = harness.join("Watcher", Helpers.HENESYS)
	Harness.take(changer)
	changer.character.stats.hp = 0
	harness.send(changer, UserPackets.effect_options_change(NO_JUMP))
	assert_eq(
		harness.step(changer),
		[UserPackets.effect_options(changer.character.id, ALL_ON)] as Array[Dictionary],
		"the sender is still answered (its exclusive request ends)",
	)
	assert_eq(Harness.with_op(Harness.take(watcher), Packet.EFFECT_OPTIONS), [] as Array[Dictionary])
	assert_eq(changer.character.get_effect_options(), EffectOptions.ALL_ON)


func test_bad_values_are_refused_with_the_unchanged_flags() -> void:
	var changer: ClientSession = harness.join("Changer", Helpers.HENESYS)
	harness.send(changer, UserPackets.effect_options_change(NO_JUMP))
	harness.step(changer)
	var unchanged: Array[Dictionary] = [UserPackets.effect_options(changer.character.id, NO_JUMP)]
	for flags: Variant in [[1, 1, 1, 1], [1, 1, 1, 1, 1, 0], [1, 2, 1, 1, 1], [1, -1, 1, 1, 1], [1, "0", 1, 1, 1], 7]:
		harness.send(changer, { "op": Packet.EFFECT_OPTIONS_CHANGE, "flags": flags })
		assert_eq(harness.step(changer), unchanged, "flags %s" % [flags])
	harness.send(changer, { "op": Packet.EFFECT_OPTIONS_CHANGE })
	assert_eq(harness.step(changer), unchanged, "no flags at all")
	assert_eq(changer.character.get_effect_options(), _options(NO_JUMP))


func test_the_look_others_get_carries_the_flags() -> void:
	var changer: ClientSession = harness.join("Changer", Helpers.HENESYS)
	assert_eq(EffectOptions.get_from_look(changer.character.get_look()), EffectOptions.ALL_ON)
	assert_false(changer.character.get_look().any(EffectOptions.is_look_entry), "all on: the look has no entry")
	harness.send(changer, UserPackets.effect_options_change(NO_JUMP))
	harness.step(changer)
	assert_eq(changer.character.get_look()[-1], [EffectOptions.LOOK_CATEGORY, _options(NO_JUMP)])
	# A character entering the map later sees the flags in the enter message's look.
	var late: ClientSession = Helpers.connect_to(harness, "Late")
	var entered: Array[Dictionary] = Harness.with_op(Helpers.enter(harness, late, Helpers.HENESYS), Packet.USER_ENTER)
	var looks: Array = []
	for message: Dictionary in entered:
		if int(message.get("character_id", 0)) == changer.character.id:
			looks.append(message["look"])
	assert_eq(looks.size(), 1, "the changer is in the enter data")
	if not looks.is_empty():
		assert_eq(EffectOptions.get_from_look(looks[0]), _options(NO_JUMP))
	# Back to all on: the entry goes.
	harness.send(changer, UserPackets.effect_options_change(ALL_ON))
	harness.step(changer)
	assert_eq(EffectOptions.get_from_look(changer.character.get_look()), EffectOptions.ALL_ON)
	assert_eq(changer.character.quests.ex[EffectOptions.RECORD], "cap=1;cape=1;wp_jump=1;wp_normal=1;wp_particle=1")


func test_the_own_client_gets_the_record_with_its_quest_records() -> void:
	var session: ClientSession = Helpers.connect_to(harness, "Saved")
	session.character.quests.ex[EffectOptions.RECORD] = NO_JUMP_RECORD
	var records: Array[Dictionary] = Harness.with_op(
		Helpers.enter(harness, session, Helpers.HENESYS),
		Packet.QUEST_RECORDS,
	)
	assert_eq(records.size(), 1)
	if not records.is_empty():
		assert_eq(str(records[0]["ex"][EffectOptions.RECORD]), NO_JUMP_RECORD)


func test_the_flags_are_saved_with_the_character() -> void:
	var changer: ClientSession = harness.join("Keeper", Helpers.HENESYS)
	harness.send(changer, UserPackets.effect_options_change([0, 1, 1, 0, 1]))
	harness.step(changer)
	var data: Dictionary = changer.character.to_data(Helpers.HENESYS)
	# Through the database's rows and back.
	var rows: Dictionary = CharacterRows.from_character(data.duplicate(true))
	var ex_rows: Array = (
		rows["quest_ex"] as Array
	).filter(
		func(row: Dictionary) -> bool:
			return int(row["quest_id"]) == EffectOptions.RECORD,
	)
	assert_eq(ex_rows.size(), 1)
	if not ex_rows.is_empty():
		assert_eq(str(ex_rows[0]["value"]), "cap=1;cape=0;wp_jump=1;wp_normal=0;wp_particle=1")
	var main: Dictionary = (rows["characters"] as Dictionary).duplicate(true)
	main["name"] = "Keeper"
	var loaded: ServerCharacter = ServerCharacter.from_data(
		changer.character.id,
		CharacterRows.to_character(main, rows),
	)
	assert_eq(loaded.get_effect_options(), _options([0, 1, 1, 0, 1]))
	assert_eq(EffectOptions.get_from_look(loaded.get_look()), _options([0, 1, 1, 0, 1]))
