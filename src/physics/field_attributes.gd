## Environment modifiers at a point of the map (the client's CAttrField, called CAttrFluid in the alpha).
##
## Every map has a default set; swimming maps and water areas use a negative [member fly] value.
class_name FieldAttributes
extends RefCounted

## Walking-force multiplier of the field.
var walk: float = 1.0
## Drag multiplier for ground friction and air/water resistance.
var drag: float = 1.0
## Below 0 underwater (its magnitude scales swim speed); 0 or above in air (its magnitude scales flying).
var fly: float = 1.0
## Gravity multiplier; also divides jump strength.
var gravity: float = 1.0


## Returns true when this attribute set describes water.
func is_water() -> bool:
	return fly < 0.0
