## ServerRules (server/server_rules.gd): the switchable HP / MP roll rule ([hp_mp] randomize):
## rolled in the range when on, the range's highest value when off or without a generator.
extends "res://test/fixtures/cw_test.gd"

var _randomize: bool


func before_each() -> void:
	_randomize = ServerRules.randomize_hp_mp


func after_each() -> void:
	ServerRules.randomize_hp_mp = _randomize


func test_rule_on_rolls_in_the_range() -> void:
	ServerRules.randomize_hp_mp = true
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var rolls: Array[int] = []
	for index: int in 40:
		var roll: int = ServerRules.roll_hp_mp(random, 10, 14)
		assert_between(roll, 10, 14)
		rolls.append(roll)
	assert_gt(rolls.count(10) + rolls.count(11), 0, "not always the top")
	var again := RandomNumberGenerator.new()
	again.seed = 11
	assert_eq(ServerRules.roll_hp_mp(again, 10, 14), rolls[0], "rolled with the given generator")
	assert_snapshot("server/roll_hp_mp_seed11", rolls)


func test_rule_off_takes_the_highest() -> void:
	ServerRules.randomize_hp_mp = false
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var state: int = random.state
	assert_eq(ServerRules.roll_hp_mp(random, 10, 14), 14)
	assert_eq(random.state, state, "no roll is drawn")


func test_no_generator_takes_the_highest() -> void:
	ServerRules.randomize_hp_mp = true
	assert_eq(ServerRules.roll_hp_mp(null, 3, 9), 9)


func test_rules_file_location() -> void:
	assert_eq(ServerRules.RULES_FILE, "res://server_rules.cfg")
