## Character info and fame (characters.md "Fame"; ui-windows.md 35-36): a character's info for the Character Info
## window (only for someone in the same map), and fame up / down: the giver at level 10 or more, once a day, once a
## month per target; the target's fame changes by one, the giver gets the result (0) and the target the notice (5).
## The giver's last fame day and per-target dates live in [member ServerCharacter.social] ("fame_day", "fame_log").
class_name ServerFame
extends RefCounted

## A month, for the once-a-month-per-target rule (30 days, assumed).
const MONTH_SECONDS: int = 30 * 24 * 60 * 60


## An info request ([constant Packet.CHARACTER_INFO_REQUEST]: "character_id") for someone in the same map.
static func request_info(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	var target: ClientSession = _find_in_map(session, int(message.get("character_id", 0)))
	if target == null:
		return
	var stats: CharacterStats = target.character.stats
	var reply: Dictionary = FamePackets.character_info(
		target.character.id,
		stats.character_name,
		stats.level,
		stats.job,
		stats.fame,
		target.character.get_look(),
		_get_equipped(target.character),
		ServerCitizenship.get_text(target.character),
		ServerCitizenship.is_account_citizen(server, target),
		ServerPets.get_info(target.character),
		_get_home_names(server, target),
	)
	# The pet's double-click opens the pet panel (echoed).
	reply["show_pet"] = bool(message.get("show_pet", false))
	session.send_to_client(reply)


## The home name per citizenship record: the house of [param target]'s account, in its town's record (assumed: every
## character of the owning account shows it, like the home town its client is told).
static func _get_home_names(server: GameServer, target: ClientSession) -> Array[String]:
	var house: Dictionary = server.get_housing().get_house(ServerHousing.get_owner_key(target))
	return Citizenship.get_home_names(int(house.get("town", 0)), str(house.get("home_name", "")))


## [param character]'s equipped (not cash) items in slot order, for the item list: their inventory entries ([item id,
## 1, its own stats]), so the tooltips show the real stats.
static func _get_equipped(character: ServerCharacter) -> Array:
	var slots: Dictionary = character.inventory.tabs.get(ItemData.Tab.EQUIP, { })
	var worn: Array = slots.keys().filter(
		func(slot: Variant) -> bool:
			return int(slot) < 0,
	)
	worn.sort_custom(
		func(a: Variant, b: Variant) -> bool:
			return int(a) > int(b),
	)
	return worn.map(
		func(slot: Variant) -> Array:
			return (slots[slot] as Array).duplicate(true),
	)


## A fame request ([constant Packet.FAME]: "character_id", "up").
static func give(session: ClientSession, message: Dictionary) -> void:
	var giver: ServerCharacter = session.character
	var up: bool = bool(message.get("up", true))
	var target: ClientSession = _find_in_map(session, int(message.get("character_id", 0)))
	if target == null or target == session:
		session.send_to_client(FamePackets.fame_result(FamePackets.RESULT_BAD_NAME))
		return
	if giver.stats.level < Fame.MIN_LEVEL:
		session.send_to_client(FamePackets.fame_result(FamePackets.RESULT_LOW_LEVEL))
		return
	var social: Dictionary = ServerBuddies.get_social(giver)
	var today: String = Time.get_date_string_from_system()
	if str(social.get("fame_day", "")) == today:
		session.send_to_client(FamePackets.fame_result(FamePackets.RESULT_TODAY))
		return
	var given: Dictionary = social.get_or_add("fame_log", { })
	var now: int = int(Time.get_unix_time_from_system())
	var key: String = str(target.character.id)
	if given.has(key) and now - int(given[key]) < MONTH_SECONDS:
		session.send_to_client(FamePackets.fame_result(FamePackets.RESULT_THIS_MONTH))
		return
	social["fame_day"] = today
	given[key] = now
	var stats: CharacterStats = target.character.stats
	stats.fame += 1 if up else -1
	target.send_to_client(CharacterPackets.stat_changed(target.character.get_stat_values(["fame"])))
	target.send_to_client(FamePackets.fame_result(FamePackets.RESULT_RECEIVED, giver.stats.character_name, up))
	session.send_to_client(
		FamePackets.fame_result(FamePackets.RESULT_GIVEN, stats.character_name, up, stats.fame, target.character.id)
	)


static func _find_in_map(session: ClientSession, character_id: int) -> ClientSession:
	if session.field == null:
		return null
	for other: ClientSession in session.field.sessions:
		if other.character != null and other.character.id == character_id:
			return other
	return null
