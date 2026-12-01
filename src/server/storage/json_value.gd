## Plain values ([MessageCodec]'s: numbers, strings, bools, vectors, arrays, dictionaries) as readable JSON, for the
## PostgreSQL store's jsonb columns, and back without loss. JSON can't tell an int from a float or a key's type, so:
## - an int is a JSON number; a float is {"@float": x} (every untagged number reads back as an int);
## - a dictionary is a JSON object: an int key is written as its digits, and a String key that looks like an int gets
##   a leading "'" (so "12" and 12 stay apart);
## - a typed array is {"@array": element type, "items": [...]} and a typed dictionary {"@dict": [key type, value
##   type], "items": {...}} (type names as [method @GlobalScope.type_string] gives them), so they load typed again;
## - any other Godot type (Vector2i, packed arrays, …) is {"@native": [JSON.from_native's form]}.
class_name JsonValue
extends RefCounted

const FLOAT_TAG: String = "@float"
const NATIVE_TAG: String = "@native"
const ARRAY_TAG: String = "@array"
const DICTIONARY_TAG: String = "@dict"
const ITEMS_KEY: String = "items"
const STRING_KEY_MARK: String = "'"

static var _int_pattern: RegEx = RegEx.create_from_string("^-?[0-9]+$")


## [param value] as a JSON-ready value (for [method JSON.stringify]).
static func to_json(value: Variant) -> Variant:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return value
		TYPE_STRING_NAME:
			return String(value)
		TYPE_FLOAT:
			return { FLOAT_TAG: value }
		TYPE_ARRAY:
			var array: Array = value
			var items: Array = []
			for item: Variant in array:
				items.append(to_json(item))
			if not array.is_typed():
				return items
			return { ARRAY_TAG: type_string(array.get_typed_builtin()), ITEMS_KEY: items }
		TYPE_DICTIONARY:
			var dictionary: Dictionary = value
			var object: Dictionary = { }
			for key: Variant in dictionary:
				object[_key_to_json(key)] = to_json(dictionary[key])
			if not dictionary.is_typed():
				return object
			var types: Array[String] = [
				type_string(dictionary.get_typed_key_builtin()),
				type_string(dictionary.get_typed_value_builtin()),
			]
			return { DICTIONARY_TAG: types, ITEMS_KEY: object }
	return { NATIVE_TAG: JSON.from_native(value) }


## The value [param json] (parsed JSON, as [method to_json] wrote it) stands for.
static func from_json(json: Variant) -> Variant:
	match typeof(json):
		TYPE_FLOAT:
			return int(json)
		TYPE_ARRAY:
			var items: Array = []
			for item: Variant in json:
				items.append(from_json(item))
			return items
		TYPE_DICTIONARY:
			var object: Dictionary = json
			if object.size() == 1 and object.has(FLOAT_TAG):
				return float(object[FLOAT_TAG])
			if object.size() == 1 and object.has(NATIVE_TAG):
				return JSON.to_native(object[NATIVE_TAG])
			if object.size() == 2 and object.has(ARRAY_TAG) and object.has(ITEMS_KEY):
				return Array(from_json(object[ITEMS_KEY]), _type_of(str(object[ARRAY_TAG])), &"", null)
			if object.size() == 2 and object.has(DICTIONARY_TAG) and object.has(ITEMS_KEY):
				var types: Array = object[DICTIONARY_TAG]
				var items: Dictionary = from_json(object[ITEMS_KEY])
				return Dictionary(
					items, _type_of(str(types[0])), &"", null, _type_of(str(types[1])), &"", null
				)
			var value: Dictionary = { }
			for key: String in object:
				value[_key_from_json(key)] = from_json(object[key])
			return value
	return json


## [param value] as JSON text.
static func stringify(value: Variant) -> String:
	return JSON.stringify(to_json(value))


## The value JSON text [param text] stands for (null when it isn't JSON).
static func parse(text: String) -> Variant:
	var json := JSON.new()
	return from_json(json.data) if json.parse(text) == OK else null


## The Variant type named [param type_name] (TYPE_NIL, i.e. untyped, for "Nil" or an unknown name).
static func _type_of(type_name: String) -> int:
	for type: int in TYPE_MAX:
		if type_string(type) == type_name:
			return type
	return TYPE_NIL


static func _key_to_json(key: Variant) -> String:
	if key is int:
		return str(key)
	var text: String = str(key)
	if _int_pattern.search(text) != null or text.begins_with(STRING_KEY_MARK):
		return STRING_KEY_MARK + text
	return text


static func _key_from_json(key: String) -> Variant:
	if key.begins_with(STRING_KEY_MARK):
		return key.substr(1)
	if _int_pattern.search(key) != null:
		return int(key)
	return key
