## Other players' messages (remote-players.md, field.md "Other players entering and leaving"): entering,
## leaving, movement, looks, chairs, emotes, visible temporary stats, attacks and hits.
## The ops stay in [Packet], the op registry.
class_name UserPackets
extends RefCounted

## The temporary stats other players see ([constant Packet.USER_TEMPORARY_SET]; buffs.md "Remote set").
const REMOTE_TEMPORARY_STATS: Array[int] = [
	TemporaryStats.FINAL_ATTACK,
	TemporaryStats.SPEED,
	TemporaryStats.STUN,
	TemporaryStats.DARKNESS,
	TemporaryStats.SEAL,
	TemporaryStats.WEAKNESS,
	TemporaryStats.CURSE,
	TemporaryStats.SLOW,
	TemporaryStats.POISON,
	TemporaryStats.DARK_SIGHT,
	TemporaryStats.SOUL_ARROW,
	TemporaryStats.MORPH,
]
## The highest expression a remote emote may set (avatar.md 23: 39 slots).
const MAX_EXPRESSION: int = 38


## [param info]: {"character_id", "name", "level", "job", "gender", "look", "x", "y", "action", "foothold"}.
static func user_enter(info: Dictionary) -> Dictionary:
	var message: Dictionary = info.duplicate()
	message["op"] = Packet.USER_ENTER
	return message


static func user_leave(character_id: int) -> Dictionary:
	return { "op": Packet.USER_LEAVE, "character_id": character_id }


## [param path]: the flushed elements ([method MovePath.Element.to_array]).
static func user_move(path: Array) -> Dictionary:
	return { "op": Packet.USER_MOVE, "path": path }


static func user_moved(character_id: int, path: Array) -> Dictionary:
	return { "op": Packet.USER_MOVED, "character_id": character_id, "path": path }


static func user_temporary_set(character_id: int, stats: Dictionary) -> Dictionary:
	return { "op": Packet.USER_TEMPORARY_SET, "character_id": character_id, "stats": stats }


static func user_temporary_reset(character_id: int, stats: Array) -> Dictionary:
	return { "op": Packet.USER_TEMPORARY_RESET, "character_id": character_id, "stats": stats }


static func user_attack(character_id: int, attack_message: Dictionary) -> Dictionary:
	var relayed: Dictionary = attack_message.duplicate(true)
	relayed["type"] = int(attack_message["op"])
	relayed["op"] = Packet.USER_ATTACK
	relayed["character_id"] = character_id
	return relayed


static func user_hurt(character_id: int, hit_message: Dictionary) -> Dictionary:
	return {
		"op": Packet.USER_HURT,
		"character_id": character_id,
		"damage": int(hit_message.get("damage", 0)),
		"result": int(hit_message.get("result", CombatPackets.HIT_RESULT_HIT)),
		"mob_id": int(hit_message.get("mob_id", 0)),
		"attack": int(hit_message.get("attack", -1)),
	}


static func emotion(expression: int, duration_ms: int) -> Dictionary:
	return { "op": Packet.EMOTION, "expression": expression, "duration_ms": duration_ms }


static func user_emotion(character_id: int, expression: int, duration_ms: int) -> Dictionary:
	return {
		"op": Packet.USER_EMOTION,
		"character_id": character_id,
		"expression": expression,
		"duration_ms": duration_ms,
	}


static func user_chair(character_id: int, seat_id: int, chair_id: int) -> Dictionary:
	return { "op": Packet.USER_CHAIR, "character_id": character_id, "seat_id": seat_id, "chair_id": chair_id }


## [param look]: [category, item id] pairs (body, head, face, hair, then the worn items), ending with the character's
## Effects Settings unless all are on ([method EffectOptions.put_in_look]).
## [param rings]: the worn Chat / Label Rings' styles ([method ServerCharacter.get_ring_values]).
static func user_look(character_id: int, look: Array, rings: Dictionary = { }) -> Dictionary:
	return { "op": Packet.USER_LOOK, "character_id": character_id, "look": look, "rings": rings }


## The Effects Settings window's request: the character's five flags as 0 / 1 [param flags]
## ([method EffectOptions.to_values]).
static func effect_options_change(flags: Array) -> Dictionary:
	return { "op": Packet.EFFECT_OPTIONS_CHANGE, "flags": flags }


## Character [param character_id]'s Effects Settings, as 0 / 1 [param flags].
static func effect_options(character_id: int, flags: Array) -> Dictionary:
	return { "op": Packet.EFFECT_OPTIONS, "character_id": character_id, "flags": flags }
