## Reactors' messages (field.md "Reactors"): enter, change, leave and the hit request.
## The ops stay in [Packet], the op registry.
class_name ReactorPackets
extends RefCounted


static func reactor_enter(object_id: int, template_id: int, state: int, x: int, y: int, flipped: bool) -> Dictionary:
	return {
		"op": Packet.REACTOR_ENTER,
		"object_id": object_id,
		"template_id": template_id,
		"state": state,
		"x": x,
		"y": y,
		"flipped": flipped,
	}


static func reactor_change(
	object_id: int,
	state: int,
	x: int,
	y: int,
	hit_delay: int,
	event: int,
	next_hit_ms: int,
	owner_id: int,
) -> Dictionary:
	return {
		"op": Packet.REACTOR_CHANGE,
		"object_id": object_id,
		"state": state,
		"x": x,
		"y": y,
		"hit_delay": hit_delay,
		"event": event,
		"next_hit_ms": next_hit_ms,
		"owner_id": owner_id,
	}


static func reactor_leave(object_id: int, state: int, x: int, y: int) -> Dictionary:
	return { "op": Packet.REACTOR_LEAVE, "object_id": object_id, "state": state, "x": x, "y": y }


## A reactor hit: option = (on a foothold << 1) | facing left; [param delay] ms until it lands.
static func reactor_hit(object_id: int, option: int, delay: int, skill_id: int) -> Dictionary:
	return { "op": Packet.REACTOR_HIT, "object_id": object_id, "option": option, "delay": delay, "skill_id": skill_id }
