## The Field handles the messages the login stage held after character select before the connection's own (the
## user, 2026-10-30: the buddy list sent on entering was dropped, so it showed 50 slots after a login).
extends "res://test/fixtures/cw_test.gd"


class FakeConnection:
	extends ServerConnection

	var queued: Array[Dictionary] = []


	func join(_stats: CharacterStats, _equipment: Array[int], _items: Dictionary[int, int]) -> void:
		pass


	func send(_message: Dictionary) -> void:
		pass


	func receive() -> Array[Dictionary]:
		var messages: Array[Dictionary] = queued
		queued = []
		return messages


	func tick(_elapsed_ms: int) -> void:
		pass


	func close() -> void:
		pass


func test_held_messages_come_first_and_once() -> void:
	var field := Field.new()
	var connection := FakeConnection.new()
	connection.queued = [{ "op": 2 }]
	field.connection = connection
	field.held_messages = [{ "op": 1 }]
	assert_eq(field.call(&"_receive"), [{ "op": 1 }, { "op": 2 }] as Array[Dictionary])
	assert_eq(field.call(&"_receive"), [] as Array[Dictionary])
	field.free()
