@tool
## A projectile in flight (a mob's bullet or a character's arrow or star): its animation, turned along its
## flight. The sprites face left.
class_name ProjectileView
extends SpriteAnimationPlayer


## Turns the view to fly along [param flight].
func aim(flight: Vector2) -> void:
	if flight.x > 0.0:
		scale.x = -1.0
		rotation = atan2(flight.y, flight.x)
	else:
		scale.x = 1.0
		rotation = -atan2(flight.y, -flight.x)
