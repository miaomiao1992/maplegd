## Weather items (decomp/spec/field.md "Weather" 1-2; cash 512xxxx): the item in the Cash tab slot, alive, not on a
## field-limit bit 14 map, and not within 2000 ms of the map's last weather start; then the item is used up (M) and
## the map gets the weather and its message ("%s's Flowery Message: %s" filled with the name and the text) for
## 30 s, replacing any running one. The server ends it. Every answer clears the client's exclusive request.
class_name ServerWeather
extends RefCounted

## Aliases of [WeatherItems] kept for the tests and files being edited elsewhere.
const DURATION_S: int = WeatherItems.DURATION_S
const MAX_LENGTH: int = WeatherItems.MAX_LENGTH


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
		field == null or entry.is_empty() or int(entry[0]) != item_id or not WeatherItems.is_weather(item)
		or text.is_empty() or text.length() > WeatherItems.MAX_LENGTH or character.stats.hp <= 0
		or (field.data.info != null and field.data.info.field_limit & MapInfoData.FieldLimit.NO_WEATHER != 0)
		or (
			not field.weather.is_empty()
			and server.now_ms - int(field.weather["started_ms"]) < WeatherItems.START_GAP_MS
		)
	)
	if refused:
		GameServer.unlock(session)
		return
	character.inventory.take(ItemData.Tab.CASH, slot, 1)
	var left: Array = character.inventory.tabs[ItemData.Tab.CASH].get(slot, [item_id, 0])
	session.send_to_client(Packet.inventory_operation(ItemData.Tab.CASH, { slot: [item_id, int(left[1])] }, true))
	field.start_weather(item_id, character.stats.character_name, text, server.now_ms)
