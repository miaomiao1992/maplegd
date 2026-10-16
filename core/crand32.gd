## Nexon's CRand32: three combined Tausworthe generators (v83 0x4165EC). v83 gives every mob its own instances,
## so its decisions can be reproduced from the generator state.
class_name CRand32
extends RefCounted

const MASK: int = 0xFFFFFFFF

var seed1: int = 0
var seed2: int = 0
var seed3: int = 0


func _init(first: int = 0, second: int = 0, third: int = 0) -> void:
	seed1 = first & MASK
	seed2 = second & MASK
	seed3 = third & MASK


## Returns the next unsigned 32-bit value.
func next() -> int:
	seed1 = (((seed1 & 0xFFFFFFFE) << 12) & MASK) ^ (((seed1 & 0x7FFC0) ^ (seed1 >> 13)) >> 6)
	seed2 = (((seed2 & 0xFFFFFFF8) << 4) & MASK) ^ (((seed2 >> 2) ^ (seed2 & 0x3F800000)) >> 23)
	seed3 = (((seed3 & 0xFFFFFFF0) << 17) & MASK) ^ (((seed3 >> 3) ^ (seed3 & 0x1FFFFF00)) >> 8)
	return seed1 ^ seed2 ^ seed3
