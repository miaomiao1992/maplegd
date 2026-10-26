## The field clock's messages (field.md "Clocks"): the clock types and the builders.
## The ops stay in [Packet], the op registry.
class_name ClockPackets
extends RefCounted

## Clock types: the time of day, a timer.
const TIME_OF_DAY: int = 1
const TIMER: int = 2


## A timer of [param seconds] (clock type 2).
static func clock_timer(seconds: int) -> Dictionary:
	return { "op": Packet.CLOCK, "type": TIMER, "seconds": seconds }


## The time of day for the map clock (clock type 1).
static func clock_time_of_day(hour: int, minute: int, second: int) -> Dictionary:
	return { "op": Packet.CLOCK, "type": TIME_OF_DAY, "hour": hour, "minute": minute, "second": second }


static func clock_destroy() -> Dictionary:
	return { "op": Packet.CLOCK_DESTROY }
