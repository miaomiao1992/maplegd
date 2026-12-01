## ClientRules (core/client_rules.gd): Classic World is the default client and classic_world
## follows the selected one.
extends "res://test/fixtures/cw_test.gd"

var _client: ClientRules.Client


func before_each() -> void:
	_client = ClientRules.client


func after_each() -> void:
	ClientRules.client = _client


func test_classic_world_is_the_default() -> void:
	var script := load("res://core/client_rules.gd") as GDScript
	assert_eq(ClientRules.Client.CLASSIC_WORLD, 0, "the enum's first value is the static default")
	assert_not_null(script)
	assert_true(ClientRules.classic_world, "the base test sets CW")


func test_classic_world_follows_the_client() -> void:
	ClientRules.client = ClientRules.Client.V83
	assert_false(ClientRules.classic_world)
	ClientRules.client = ClientRules.Client.CLASSIC_WORLD
	assert_true(ClientRules.classic_world)
