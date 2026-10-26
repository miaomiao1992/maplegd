## Weather items' shared rules (decomp/spec/field.md "Weather" 1-2; cash 512xxxx): which items are weather items,
## how long a weather lasts and waits after the last start, the message's longest text and the message shown. The
## weather itself is the server's ([ServerWeather]).
class_name WeatherItems
extends RefCounted

const FAMILY: int = 512
const PATH_PREFIX: String = "Map/MapHelper.img/weather/"
const DURATION_S: int = 30
## A new weather waits this long after the last start.
const START_GAP_MS: int = 2000
## The attached message's longest text (0-35 characters, field.md "Weather" 1; M on characters vs bytes).
const MAX_LENGTH: int = 35


## Whether [param item] is a weather item.
static func is_weather(item: ItemData) -> bool:
	@warning_ignore("integer_division")
	return item != null and item.id / 10000 == FAMILY and str(item.info.get("path", "")).begins_with(PATH_PREFIX)


## The message weather item [param item] shows for [param character_name]'s [param text].
static func get_message(item: ItemData, character_name: String, text: String) -> String:
	if item == null or item.message.count("%s") != 2:
		return "%s : %s" % [character_name, text]
	return item.message % [character_name, text]
