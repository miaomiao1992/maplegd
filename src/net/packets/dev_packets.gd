## The admin dev tools' messages ([ServerDevTools]; clone-only): the request actions with their fields, and the
## builders.
## The ops stay in [Packet], the op registry.
class_name DevPackets
extends RefCounted

## The request actions and their fields. "settings": the [DevSettings] switches.
const SETTINGS: String = "settings"
## "map_id"; with "x" and "y", the spot of the map to land at (the map viewer's click)
const WARP: String = "warp"
## The map viewer asks who is where (answered with [constant Packet.DEV_PLAYERS])
const PLAYERS: String = "players"
## "npc_id"
const TALK: String = "talk"
## "mob_id", "count"
const SPAWN: String = "spawn"
## "item_id", "count", "best", "drop"
const ITEM: String = "item"
## "character_id", "x", "y", "vx", "vy", "held"
const DRAG: String = "drag"
## "on": the admin takes control of every mob on the map (the client holds them at the cursor)
const VACUUM: String = "vacuum"
## "x", "y": the vacuum's cursor (every mob on the map snaps there)
const VACUUM_AT: String = "vacuum_at"
## "values": base stats by CharacterStats name ("sp": the current job's book)
const STATS: String = "stats"
## "skin", "face", "hair"
const LOOK: String = "look"
## "skill_id", "level"
const BUFF: String = "buff"
## "quest_id", "state" (QuestRecords.State), "value"
const QUEST: String = "quest"
## "slots": inventory tab → slot count, "storage": the storage's slot count
const SLOTS: String = "slots"
## "name", "level", "closeness", "fullness" of the summoned pet
const PET: String = "pet"


## A dev-tool request: [param action] (one of the constants above) with its [param fields].
static func dev(action: String, fields: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": Packet.DEV, "action": action }
	message.merge(fields)
	return message


static func dev_state(admin: bool, settings: Dictionary) -> Dictionary:
	return { "op": Packet.DEV_STATE, "admin": admin, "settings": settings }


static func dev_players(maps: Dictionary) -> Dictionary:
	return { "op": Packet.DEV_PLAYERS, "maps": maps }


static func dev_hold(x: float, y: float, vx: float, vy: float, held: bool) -> Dictionary:
	return { "op": Packet.DEV_HOLD, "x": x, "y": y, "vx": vx, "vy": vy, "held": held }
