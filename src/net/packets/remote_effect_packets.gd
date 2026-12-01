## User effects on another player (remote-players.md 4-5): the types and the builder.
## The ops stay in [Packet], the op registry.
class_name RemoteEffectPackets
extends RefCounted

## A level-up (no payload) and a job change ("job").
const LEVEL_UP: int = 0
const JOB_CHANGED: int = 14
## A skill used ("skill_id", "skill_level"): its use effect, pose and Use sound by distance.
const SKILL_USE: int = 1
## A party buff or Heal reached that player ("skill_id").
const AFFECTED: int = 4


static func user_effect_remote(character_id: int, type: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": Packet.USER_EFFECT_REMOTE, "character_id": character_id, "type": type }
	message.merge(extra)
	return message
