## Field effects' messages (field.md "Field effects and KPQ" 1): the subtypes and the builder.
## The ops stay in [Packet], the op registry.
class_name FieldEffectPackets
extends RefCounted

## The subtypes ("subtype").
const SUMMON: int = 0
const TREMBLE: int = 1
const OBJECT_SHOW: int = 2
const OBJECT_HIDE: int = 3
const SCREEN: int = 4
const SOUND: int = 7


## Field effect [param subtype] with its [param fields] (summon: n, x, y; tremble: heavy, delay_ms; object show /
## hide: name (and prefix); screen: path; sound: name, volume, delay_ms).
static func field_effect(subtype: int, fields: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": Packet.FIELD_EFFECT, "subtype": subtype }
	message.merge(fields)
	return message
