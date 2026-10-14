## Per-object movement stats (the client's CAttrShoe).
##
## Speeds and accelerations are multipliers of the global [PhysicsConstants]: a character at 100% speed
## has [member walk_speed] 1.0. Mobs derive theirs from their template's "speed"/"flySpeed".
class_name MovementAttributes
extends RefCounted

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


## Returns attributes for an object moving at [param speed_percent]% walking speed and
## [param jump_percent]% jump strength, like a character's speed/jump stats.
static func from_stats(speed_percent: int, jump_percent: int) -> MovementAttributes:
	var attributes := MovementAttributes.new()
	attributes.walk_speed = speed_percent * 0.01
	attributes.walk_jump = jump_percent * 0.01
	return attributes


## Returns true for objects that fly instead of walking and falling.
func can_fly() -> bool:
	return fly_acceleration > 0.0
