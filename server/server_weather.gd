## Weather items (decomp/spec/field.md "Weather" 1-2; cash 512xxxx): the item in the Cash tab slot, alive, not on a
## field-limit bit 14 map, and not within 2000 ms of the map's last weather start; then the item is used up (M) and
## the map gets the weather and its message ("%s's Flowery Message: %s" filled with the name and the text) for
## 30 s, replacing any running one. The server ends it. Every answer clears the client's exclusive request.
class_name ServerWeather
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


## A weather item use from [param session] ([constant Packet.WEATHER_USE]: "slot", "item_id", "text").
static func use(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	var character: ServerCharacter = session.character
	var field: ServerField = session.field
	var slot: int = int(message.get("slot", 0))
	var item_id: int = int(message.get("item_id", 0))
	var entry: Array = character.inventory.tabs.get(ItemData.Tab.CASH, { }).get(slot, [])
	var item: ItemData = Assets.item(item_id)
	var text: String = TextFilter.keep_typable(str(message.get("text", ""))).strip_edges()
	var refused: bool = (
		field == null or entry.is_empty() or int(entry[0]) != item_id or not is_weather(item)
		or text.is_empty() or text.length() > MAX_LENGTH or character.stats.hp <= 0
		or (field.data.info != null and field.data.info.field_limit & MapInfoData.FieldLimit.NO_WEATHER != 0)
		or (not field.weather.is_empty() and server.now_ms - int(field.weather["started_ms"]) < START_GAP_MS)
	)
	if refused:
		session.send_to_client(Packet.stat_changed({ }, true))
		return
	character.inventory.take(ItemData.Tab.CASH, slot, 1)
	var left: Array = character.inventory.tabs[ItemData.Tab.CASH].get(slot, [item_id, 0])
	session.send_to_client(Packet.inventory_operation(ItemData.Tab.CASH, { slot: [item_id, int(left[1])] }, true))
	field.start_weather(item_id, character.stats.character_name, text, server.now_ms)
