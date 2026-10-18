## Client-wide random generators.
class_name ClientRandom
extends RefCounted

## The generator that picks mob attacks among those in reach (and rolls many other client-side effects;
## 0xBEDD38).
static var attacks := CRand32.new(randi(), randi(), randi())
## The local character's own generator (CWvsContext +0x3534): picks its basic attack actions.
static var character := CRand32.new(randi(), randi(), randi())
## The local character's damage rolls (Classic World CalcDamage::PDamage's argument; which of the client's
## generators it is wasn't traced).
static var damage := CRand32.new(randi(), randi(), randi())
## Rolls for hits the local character takes (v83 CWvsContext +0x3450; Classic World draws 8 per hit,
## 0x142D1D440).
static var damage_taken := CRand32.new(randi(), randi(), randi())
