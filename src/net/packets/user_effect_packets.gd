## User effects on the character (CW UserEffect types; buffs.md, quests.md, characters.md "Citizenship"): the
## types and the builders.
## The ops stay in [Packet], the op registry.
class_name UserEffectPackets
extends RefCounted

## A heal number ("amount"; buffs.md "Using a buff").
const HEAL: int = 16
## The items a quest gave and took (CW user effect 8): "entries" = [item id, count] each.
const QUEST_ITEMS: int = 8
## The quest-clear user effect (CW type 15, no payload; quests.md 1c): Game/QuestClear and BasicEff's QuestClear art
## (none live).
const QUEST_CLEAR: int = 15
## A skill's effect on the character ("skill_id", "skill_level"): its "effect" art once, for a passive's proc (MP
## Eater; CW type 1, the skill-use effect).
const SKILL_USE: int = 1
## A party buff or Heal reached the character ("skill_id"): the skill's "affected" once (buffs.md; CW type 4).
const AFFECTED: int = 4
## Citizenship (characters.md "Citizenship" 4): a contribution gain or joining (83; "town", "amount", the chat line
## when the amount isn't 0) and a promotion (84; "town").
const CITIZENSHIP_GET: int = 83
const CITIZENSHIP_GRADE_UP: int = 84
## The portal sound a server portal script plays as it sends the character on (v83's PlayPortalSE, user effect 7;
## the client's script-portal request plays none: field.md Portals 8).
const PORTAL_SOUND: int = 7


static func portal_sound_effect() -> Dictionary:
	return { "op": Packet.USER_EFFECT, "type": PORTAL_SOUND }


static func citizenship_effect(type: int, town: int, amount: int) -> Dictionary:
	return { "op": Packet.USER_EFFECT, "type": type, "town": town, "amount": amount }


static func quest_items_effect(entries: Array) -> Dictionary:
	return { "op": Packet.USER_EFFECT, "type": QUEST_ITEMS, "entries": entries }


## User effect 8 with no items (quests.md 1c): [param message] for the side messages when not empty, and
## Effect/Quest.img/[param effect] as a free effect on the character when ≥ 0 (no sound).
static func quest_effect(message: String, effect: int) -> Dictionary:
	return { "op": Packet.USER_EFFECT, "type": QUEST_ITEMS, "entries": [], "message": message, "effect": effect }


static func quest_clear_effect() -> Dictionary:
	return { "op": Packet.USER_EFFECT, "type": QUEST_CLEAR }


static func user_effect_affected(skill_id: int) -> Dictionary:
	return { "op": Packet.USER_EFFECT, "type": AFFECTED, "skill_id": skill_id }


static func user_effect_skill_use(skill_id: int, skill_level: int) -> Dictionary:
	return { "op": Packet.USER_EFFECT, "type": SKILL_USE, "skill_id": skill_id, "skill_level": skill_level }


static func user_effect_heal(amount: int) -> Dictionary:
	return { "op": Packet.USER_EFFECT, "type": HEAL, "amount": amount }
