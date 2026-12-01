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


## Turned to any angle, a frame drawn from its sprite sheet can pick a neighboring texel where the frame alone
## wouldn't (a rounding tie), so the view draws a standalone copy.
func _get_frame_texture(shown: SpriteData) -> Texture2D:
	return TextureCut.standalone(shown.texture)
