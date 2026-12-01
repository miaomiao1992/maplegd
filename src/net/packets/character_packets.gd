## The character's own messages: stats, EXP, AP, regeneration, death, sitting, the Safety Charm, notice dialogs
## and auto screenshots.
## The ops stay in [Packet], the op registry.
class_name CharacterPackets
extends RefCounted


## Changed character stats, by [CharacterStats] property name (e.g. "hp", "experience", "level").
## Changed character stats; [param exclusive] clears the client's pending exclusive request (it must be set after
## an item use, or the client blocks every later use: decomp/spec/items.md "Client and server").
static func stat_changed(stats: Dictionary, exclusive: bool = false) -> Dictionary:
	return { "op": Packet.STAT_CHANGED, "stats": stats, "exclusive": exclusive }


## Asks for HP regeneration while standing still in [param action] (a CW action id, −1 for others) at ([param x],
## [param y]).
static func hp_regen(action: int, x: int, y: int) -> Dictionary:
	return { "op": Packet.HP_REGEN, "action": action, "x": x, "y": y }


static func mp_regen() -> Dictionary:
	return { "op": Packet.MP_REGEN }


static func exp_changed(delta: int) -> Dictionary:
	return { "op": Packet.EXP_CHANGED, "delta": delta }


static func safety_charm_used(item_id: int) -> Dictionary:
	return { "op": Packet.SAFETY_CHARM_USED, "item_id": item_id }


static func death_dialog(on_the_spot: bool) -> Dictionary:
	return { "op": Packet.DEATH_DIALOG, "on_the_spot": on_the_spot }


## Sits on seat [param seat_id] or chair [param chair_id] (both none: stands up).
static func sit(seat_id: int, chair_id: int) -> Dictionary:
	return { "op": Packet.SIT, "seat_id": seat_id, "chair_id": chair_id }


static func sit_result(seat_id: int, chair_id: int) -> Dictionary:
	return { "op": Packet.SIT_RESULT, "seat_id": seat_id, "chair_id": chair_id }


static func ability_up(stat: String, amount: int) -> Dictionary:
	return { "op": Packet.ABILITY_UP, "stat": stat, "amount": amount }


static func notice(text: String) -> Dictionary:
	return { "op": Packet.NOTICE, "text": text }


static func auto_screenshot(delay_ms: int) -> Dictionary:
	return { "op": Packet.AUTO_SCREENSHOT, "delay_ms": delay_ms }
