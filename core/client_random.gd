## Client-wide random generators of the v83 client.
class_name ClientRandom
extends RefCounted

## The generator that picks mob attacks among those in reach (and rolls many other client-side effects;
## 0xBEDD38).
static var attacks := CRand32.new(randi(), randi(), randi())
