## Shared helpers for the social and economy server tests: characters joined
## into one map with their pending messages drained, items and mesos granted
## server-side, and message filters. Load with
## const Social: GDScript = preload("res://test/integration/social/social_helpers.gd")
extends RefCounted

const ServerHarness = preload("res://test/fixtures/server_harness.gd")

## A second map next to Henesys (any map other than the test's own).
const OTHER_MAP: int = 10000000
## Etc items any tests can trade (Snail Shell, Blue Snail Shell: slotMax 200).
const SNAIL_SHELL: int = 4000001
const BLUE_SHELL: int = 4000002
## Use items (Red Potion: no slotMax, so 100 per slot).
const RED_POTION: int = 2000000
const ORANGE_POTION: int = 2000001
## An equip (one per slot).
const SWORD: int = 1302000
## A tradable one-of-a-kind equip (Zakum Helmet: "only").
const ZAKUM_HELMET: int = 1002180
## A quest item (CW marks Snail Shell 4000000 "quest").
const QUEST_SHELL: int = 4000000
## A trade-blocked Use item.
const BLOCKED_USE: int = 2010000
## Throwing stars (rechargeable).
const SUBI: int = 2070000


## Starting stats named [param character_name] at [param level] with [param meso].
static func stats(character_name: String, level: int = 10, meso: int = 0) -> CharacterStats:
	var made: CharacterStats = ServerHarness.make_stats(character_name, level)
	made.meso = meso
	return made


## Joins one character per name into [param map_id] (each with [param meso])
## and drains every session's queue, so the next take sees only new replies.
static func join_all(
	harness: ServerHarness,
	names: Array[String],
	map_id: int = ServerHarness.HENESYS,
	meso: int = 0,
	channel: int = 0,
) -> Array[ClientSession]:
	var sessions: Array[ClientSession] = []
	for character_name: String in names:
		var made: CharacterStats = stats(character_name, 10, meso)
		sessions.append(harness.join(character_name, map_id, made, [], { }, channel))
	drain(harness, sessions)
	return sessions


## Runs one tick and throws away what every session got.
static func drain(harness: ServerHarness, sessions: Array[ClientSession]) -> void:
	harness.tick()
	for session: ClientSession in sessions:
		session.take_from_server()


## Puts [param count] of [param item_id] in [param session]'s inventory (no
## message); returns the first slot it changed, 0 when it didn't fit.
static func give(session: ClientSession, item_id: int, count: int = 1) -> int:
	var item: ItemData = Assets.item(item_id)
	var changed: Dictionary = session.character.inventory.add(item_id, count, item.get_slot_max())
	if changed.is_empty():
		return 0
	var slots: Array = changed.keys()
	slots.sort()
	return int(slots[0])


## Fills every free slot of [param tab] with single [param item_id]s.
static func fill_tab(session: ClientSession, tab: int, item_id: int) -> void:
	var inventory: Inventory = session.character.inventory
	for slot: int in range(1, inventory.get_slot_count(tab) + 1):
		if not inventory.tabs[tab].has(slot):
			inventory.tabs[tab][slot] = [item_id, 1]


## The messages with [param op] (and, when given, "action" [param action]).
static func events(messages: Array[Dictionary], op: int, action: int = -1) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for message: Dictionary in ServerHarness.with_op(messages, op):
		if action < 0 or int(message.get("action", -1)) == action:
			found.append(message)
	return found


## The first message with [param op] and [param action], or {}.
static func event(messages: Array[Dictionary], op: int, action: int) -> Dictionary:
	var found: Array[Dictionary] = events(messages, op, action)
	return found[0] if not found.is_empty() else { }


## Sends [param message] from [param from], runs one tick and returns what
## each of [param sessions] got (in order).
static func exchange(
	harness: ServerHarness,
	from: ClientSession,
	message: Dictionary,
	sessions: Array[ClientSession],
) -> Array:
	harness.send(from, message)
	harness.tick()
	var replies: Array = []
	for session: ClientSession in sessions:
		replies.append(ServerHarness.take(session))
	return replies


## The keys whose values are character ids.
const CHARACTER_ID_KEYS: Array[String] = [
	"character_id",
	"id",
	"leader_id",
	"inviter_id",
	"resident_id",
]


## [param value] with every character id of [param sessions] replaced by
## "<P0>", "<P1>"... under [constant CHARACTER_ID_KEYS], so snapshots don't
## depend on how many characters earlier tests made (character ids are
## process-wide). Other ids (rooms, shops, trades) are left alone.
static func scrub(value: Variant, sessions: Array[ClientSession]) -> Variant:
	var ids: Dictionary = { }
	for index: int in sessions.size():
		ids[sessions[index].character.id] = "<P%d>" % index
	return _scrub_value(value, ids, false)


static func _scrub_value(value: Variant, ids: Dictionary, id_key: bool) -> Variant:
	if value is Dictionary:
		var result: Dictionary = { }
		for key: Variant in value:
			result[key] = _scrub_value(value[key], ids, str(key) in CHARACTER_ID_KEYS)
		return result
	if value is Array:
		var items: Array = []
		for entry: Variant in value:
			items.append(_scrub_value(entry, ids, id_key))
		return items
	if id_key and (value is int) and ids.has(value):
		return ids[value]
	return value
