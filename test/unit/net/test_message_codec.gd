## MessageCodec (net/message_codec.gd): the wire encoding of messages, the network round trip and
## the check that refuses objects, callables, signals and RIDs (Phase 5 step 2).
extends "res://test/fixtures/cw_test.gd"


func make_message() -> Dictionary:
	var typed: Array[int] = [1, 2, 3]
	return {
		"op": 12,
		"text": "hello",
		"ratio": 0.25,
		"flag": true,
		"nothing": null,
		"at": Vector2i(-4, 9),
		"aim": Vector2(1.5, -2.5),
		"list": [1, "two", [3.0]],
		"typed": typed,
		"bytes": PackedByteArray([0, 255, 7]),
		"names": PackedStringArray(["a", "b"]),
		"nested": { 5: { "deep": [{ "x": 1 }] } },
	}


func test_encode_is_var_to_bytes() -> void:
	var message: Dictionary = make_message()
	assert_eq(MessageCodec.encode(message), var_to_bytes(message))


func test_decode_restores_plain_values() -> void:
	var message: Dictionary = make_message()
	var decoded: Dictionary = MessageCodec.decode(MessageCodec.encode(message))
	assert_eq(decoded, message)
	assert_typeof(decoded["at"], TYPE_VECTOR2I)
	assert_typeof(decoded["ratio"], TYPE_FLOAT)
	assert_typeof(decoded["bytes"], TYPE_PACKED_BYTE_ARRAY)
	assert_true(decoded.has("nothing") and decoded["nothing"] == null)
	assert_eq(decoded["nested"][5]["deep"][0]["x"], 1, "int keys stay ints")


func test_round_trip_keeps_plain_messages() -> void:
	var message: Dictionary = make_message()
	var travelled: Dictionary = MessageCodec.round_trip(message)
	assert_eq(travelled, message)
	assert_ne(is_same(travelled, message), true, "the trip makes a copy")
	travelled["list"].append(4)
	assert_eq((message["list"] as Array).size(), 3, "the copy is deep")


func test_round_trip_keeps_typed_containers() -> void:
	var typed: Array[int] = [7, 8]
	var by_id: Dictionary[int, int] = { 1: 2 }
	var travelled: Dictionary = MessageCodec.round_trip({ "op": 1, "a": typed, "d": by_id })
	assert_eq(travelled["a"], [7, 8])
	assert_eq(travelled["d"], { 1: 2 })
	assert_eq(var_to_str(travelled["a"]), var_to_str(typed), "the element type travels")


func test_decode_of_garbage_is_empty() -> void:
	assert_eq(MessageCodec.decode(PackedByteArray()), { })
	assert_eq(MessageCodec.decode(PackedByteArray([1, 2, 3])), { })
	assert_eq(MessageCodec.decode(PackedByteArray([255, 255, 255, 255, 9, 9, 9, 9])), { })
	for error: Variant in get_errors():
		error.handled = true


func test_decode_of_a_non_dictionary_is_empty() -> void:
	assert_eq(MessageCodec.decode(var_to_bytes([1, 2])), { })
	assert_eq(MessageCodec.decode(var_to_bytes("text")), { })
	assert_eq(MessageCodec.decode(var_to_bytes(42)), { })


func test_find_untransferable_accepts_plain_values() -> void:
	assert_eq(MessageCodec.find_untransferable(make_message()), "")
	assert_eq(MessageCodec.find_untransferable(3), "")
	assert_eq(MessageCodec.find_untransferable(null), "")


func test_find_untransferable_names_the_path() -> void:
	var node := RefCounted.new()
	assert_eq(MessageCodec.find_untransferable({ "op": 1, "who": node }), "/who")
	assert_eq(MessageCodec.find_untransferable({ "a": { "b": [1, 2, node] } }), "/a/b/2")
	assert_eq(MessageCodec.find_untransferable([0, [node]]), "/1/0")
	assert_eq(MessageCodec.find_untransferable({ 7: node }), "/7")


func test_find_untransferable_without_a_path_names_the_message() -> void:
	assert_eq(MessageCodec.find_untransferable(RefCounted.new()), "the message")


func test_find_untransferable_refuses_callables_signals_and_rids() -> void:
	assert_eq(MessageCodec.find_untransferable({ "f": make_message }), "/f")
	assert_eq(MessageCodec.find_untransferable({ "s": Signal(self, &"ready") }), "/s")
	assert_eq(MessageCodec.find_untransferable({ "r": RID() }), "/r")


func test_find_untransferable_reports_the_first_bad_value() -> void:
	var first := RefCounted.new()
	var message: Dictionary = { "a": 1, "b": first, "c": RefCounted.new() }
	assert_eq(MessageCodec.find_untransferable(message), "/b")


## In debug builds the trip reports an object with the message's op. The object never arrives:
## without full objects, var_to_bytes sends its instance id, which decodes as an EncodedObjectAsID.
func test_round_trip_reports_objects_and_sends_only_their_id() -> void:
	var sent := RefCounted.new()
	var travelled: Dictionary = MessageCodec.round_trip({ "op": 77, "who": sent })
	if OS.is_debug_build():
		assert_push_error("Message op 77 carries /who")
	var arrived: Variant = travelled.get("who")
	assert_true(arrived is EncodedObjectAsID, "only the id travels")
	assert_eq((arrived as EncodedObjectAsID).object_id, sent.get_instance_id())
