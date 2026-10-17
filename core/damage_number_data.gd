## The images damage numbers are built from (Effect/BasicEff.img): digit sets by colour, the "Miss" images and
## the backdrop of critical hits.
class_name DamageNumberData
extends Resource

## Digit images 0-9 by set name: "NoRed", "NoBlue", "NoViolet" and "NoCri", suffixed "1" for the larger first
## digit and "0" for the rest.
@export var digits: Dictionary = {}
## "Miss" images by digit set name (only some sets have one).
@export var misses: Dictionary = {}
## Drawn behind the first digit of a critical hit ("NoCri1/effect").
@export var critical_effect: SpriteData


## Returns digit [param digit] of [param digit_set], or null.
func get_digit(digit_set: String, digit: int) -> SpriteData:
	var images: Array = digits.get(digit_set, [])
	return images[digit] as SpriteData if digit >= 0 and digit < images.size() else null


## Returns the "Miss" image of [param digit_set], or null.
func get_miss(digit_set: String) -> SpriteData:
	return misses.get(digit_set) as SpriteData
