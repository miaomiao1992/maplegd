@tool
## Plays an animation once where it was placed and then removes itself (attack, hit and skill effects).
class_name OneShotEffect
extends SpriteAnimationPlayer


## Adds an effect playing [param shown] to [param parent] at [param at] (in the parent's space), mirrored when
## [param mirrored]. Returns it, or null when there is nothing to show.
static func play(parent: Node, shown: SpriteAnimationData, at: Vector2, mirrored: bool = false) -> OneShotEffect:
	if shown == null or shown.frames.is_empty():
		return null
	var effect := OneShotEffect.new()
	effect.looping = false
	effect.animation = shown
	effect.position = at
	effect.scale.x = -1.0 if mirrored else 1.0
	effect.finished.connect(effect.queue_free)
	parent.add_child(effect)
	return effect
