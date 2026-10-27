## The PostgreSQL store's JSON form ([JsonValue]) and its URL parsing ([PostgresStore.parse_url]). The store itself
## needs a running PostgreSQL, so it isn't tested here.
extends "res://test/fixtures/cw_test.gd"


func _round_trip(value: Variant) -> Variant:
	return JsonValue.parse(JsonValue.stringify(value))


func test_plain_values_stay_plain_json() -> void:
	assert_eq(
		JsonValue.stringify({ "a": 1, "b": "x", "c": true, "d": null, "e": [1, 2] }),
		'{"a":1,"b":"x","c":true,"d":null,"e":[1,2]}',
	)


func test_ints_floats_and_keys_round_trip() -> void:
	var value: Dictionary = { 1: 2, "1": 3, "'x": 4, "f": 2.0, "g": 2.5, "big": 499999999999, "neg": -7 }
	var back: Variant = _round_trip(value)
	assert_eq(var_to_str(back), var_to_str(value))
	assert_eq(typeof(back["f"]), TYPE_FLOAT)
	assert_eq(typeof(back[1]), TYPE_INT)


func test_typed_containers_come_back_typed() -> void:
	var tabs: Dictionary[int, Dictionary] = { 1: { -11: [1302000, 1] } }
	var mail: Array[Dictionary] = [{ "from": "A" }]
	var back: Dictionary = _round_trip({ "tabs": tabs, "mail": mail })
	assert_true((back["tabs"] as Dictionary).is_typed())
	assert_eq((back["tabs"] as Dictionary).get_typed_key_builtin(), TYPE_INT)
	assert_true((back["mail"] as Array).is_typed())
	assert_eq(var_to_str(back), var_to_str({ "tabs": tabs, "mail": mail }))


func test_other_types_round_trip() -> void:
	var value: Dictionary = { "v": Vector2i(3, -4), "p": PackedByteArray([1, 2, 255]), "n": &"name" }
	var back: Dictionary = _round_trip(value)
	assert_eq(back["v"], Vector2i(3, -4))
	assert_eq(back["p"], PackedByteArray([1, 2, 255]))
	assert_eq(back["n"], "name")


func test_parse_url() -> void:
	assert_eq(
		PostgresStore.parse_url("postgres://maple:p%40ss@db:5433/maplestory"),
		{ "user": "maple", "password": "p@ss", "host": "db", "port": 5433, "database": "maplestory" },
	)
	assert_eq(PostgresStore.parse_url("postgresql://u@localhost/x")["port"], 5432)
	assert_eq(PostgresStore.parse_url("user://maplestory.db"), { })
