## How messages between the client and the server travel (Phase 5 step 2): each message is a Dictionary of plain
## values (numbers, strings, vectors, arrays, dictionaries) encoded with Godot's [method @GlobalScope.var_to_bytes];
## objects are never allowed, so a decoded message can't instantiate anything. The in-process connection round-trips
## its messages through the same encoding, so offline play fails the same way a network would ([method round_trip]
## refuses a message with an object outright).
class_name MessageCodec
extends RefCounted


## [param message] encoded for the wire.
static func encode(message: Dictionary) -> PackedByteArray:
	return var_to_bytes(message)


## The message [param bytes] holds, or an empty dictionary when they aren't one.
static func decode(bytes: PackedByteArray) -> Dictionary:
	var value: Variant = bytes_to_var(bytes)
	return value if value is Dictionary else { }


## [param message] after the trip a network would give it (encoded and decoded). A message carrying anything that
## can't travel (an object, a callable) is refused in every build: an error names it with the message's op, and an
## empty message arrives instead (as for bytes that aren't a message).
static func round_trip(message: Dictionary) -> Dictionary:
	var bad: String = find_untransferable(message)
	if not bad.is_empty():
		push_error("Message op %s carries %s, which can't be sent over the network." % [message.get("op"), bad])
		return { }
	return decode(encode(message))


## The path of the first value in [param value] that can't be encoded without objects ("" when everything can).
static func find_untransferable(value: Variant, path: String = "") -> String:
	match typeof(value):
		TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID:
			return path if not path.is_empty() else "the message"
		TYPE_DICTIONARY:
			for key: Variant in value:
				var found: String = find_untransferable(value[key], "%s/%s" % [path, key])
				if not found.is_empty():
					return found
		TYPE_ARRAY:
			for index: int in (value as Array).size():
				var found: String = find_untransferable(value[index], "%s/%d" % [path, index])
				if not found.is_empty():
					return found
	return ""
