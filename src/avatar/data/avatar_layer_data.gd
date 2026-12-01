## Avatar layer ordering and slot coverage, converted from "zmap.img" and "smap.img".
class_name AvatarLayerData
extends Resource

## Layer names from front-most to back-most (zmap order).
@export var order: PackedStringArray = PackedStringArray()
## Equipment slots each layer covers (smap), e.g. "cap" -> "CpHdH1H2...", keyed by layer name.
@export var slots: Dictionary = { }


## Returns the draw priority of [param layer]: higher values are drawn in front; -1 when unknown. A canvas's
## integer "z" (kept as its digits) is the client's z itself, where zmap's names stand for −1 (front-most) … −N, so 0
## draws over every named layer (avatar.md "Sprites" 7-9; e.g. the Inferno Horns' attack, jump and fly frames).
func get_priority(layer: StringName) -> int:
	var index: int = order.find(layer)
	if index >= 0:
		return order.size() - index
	var text := String(layer)
	if text.is_valid_int():
		return order.size() + 1 + text.to_int()
	return -1
