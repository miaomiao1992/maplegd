## Per-object movement stats (the client's CAttrShoe).
##
## Speeds and accelerations are multipliers of the global [PhysicsConstants]: a character at 100% speed
## has [member walk_speed] 1.0. Mobs derive theirs from their template's "speed"/"flySpeed".
class_name MovementAttributes
extends RefCounted

## A character's speed stat counts within these bounds (percent), and Classic World adds a bonus to it.
const CW_MIN_SPEED: int = 30
const V83_MIN_SPEED: int = 100
const MAX_SPEED: int = 140
const CW_SPEED_BONUS: int = 20

## Mass the movement forces are divided by.
var mass: float = 100.0
var walk_acceleration: float = 1.0
var walk_speed: float = 1.0
var walk_drag: float = 1.0
## Steepest slope (|direction y| of the foothold) that can be stood on without slipping.
var walk_slant: float = 0.9
var walk_jump: float = 1.0
var swim_acceleration: float = 1.0
var swim_speed: float = 1.0
## Strength of an upward paddle while swimming (v83).
var swim_jump: float = 1.0
## Above 0 for objects that fly (flying mobs); they never fall.
var fly_acceleration: float = 0.0
var fly_speed: float = 0.0


## Returns a character's shoe for its [param speed] and [param jump] stats (percent) in a map whose
## "limitSpeedAndJump" is [param field_level] (CUser::UpdateShoeAttr). Classic World walks 20 % faster:
## (clamp(speed, 30, 140) + 20) / 100, where v83 used clamp(speed, 100, 140) / 100. Field level 1 ignores the
## stats (the defaults), 2 and up give a fixed fast shoe.
static func for_character(speed: int, jump: int, field_level: int = 0) -> MovementAttributes:
	var attributes := MovementAttributes.new()
	if ClientRules.classic_world and field_level == 1:
		return attributes
	if ClientRules.classic_world and field_level >= 2:
		attributes.walk_speed = 1.5
		attributes.walk_jump = 1.2
		return attributes
	if ClientRules.classic_world:
		attributes.walk_speed = (clampi(speed, CW_MIN_SPEED, MAX_SPEED) + CW_SPEED_BONUS) * 0.01
	else:
		attributes.walk_speed = clampi(speed, V83_MIN_SPEED, MAX_SPEED) * 0.01
	attributes.walk_jump = jump * 0.01
	return attributes


## Returns true for objects that fly instead of walking and falling.
func can_fly() -> bool:
	return fly_acceleration > 0.0
