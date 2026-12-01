extends "res://test/fixtures/cw_test.gd"


func test_join_enters_henesys() -> void:
	var harness = ServerHarness.new()
	var session: ClientSession = harness.join("Tester")
	assert_not_null(session.field)
	assert_eq(session.field.map_id, ServerHarness.HENESYS)
	assert_eq(session.character.stats.level, 1)
