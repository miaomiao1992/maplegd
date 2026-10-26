## Avatar layer ordering and slot coverage, converted from "zmap.img" and "smap.img".
class_name AvatarLayerData
extends Resource

## Layer names from front-most to back-most (zmap order).
@export var order: PackedStringArray = PackedStringArray()
## Equipment slots each layer covers (smap), e.g. "cap" -> "CpHdH1H2...", keyed by layer name.
@export var slots: Dictionary = { }


## Returns the draw priority of [param layer]: higher values are drawn in front; -1 when unknown.
func get_priority(layer: StringName) -> int:
	var index: int = order.find(layer)
	return -1 if index < 0 else order.size() - index
