## The sprites of a mob's projectiles in flight ([Mob]): one per bullet of its [MobAttacks] that has appeared, in the
## mob's container (not following the mob), placed along its flight every drawn frame.
class_name MobBulletViews
extends RefCounted

var _mob: Mob
## Sprites of the projectiles in flight, by bullet.
var _views: Dictionary = { }


func _init(mob: Mob) -> void:
	_mob = mob


## Keeps a sprite for every projectile that has appeared, pointing along its flight (sprites face left).
func sync() -> void:
	var bullets: Array[MobAttacks.Bullet] = _mob.attacks.bullets
	for bullet: MobAttacks.Bullet in _views.keys():
		if not bullets.has(bullet):
			(_views[bullet] as Node).queue_free()
			_views.erase(bullet)
	for bullet: MobAttacks.Bullet in bullets:
		if bullet.shown_ms < 0 or _views.has(bullet) or bullet.attack.ball == null:
			continue
		var view := ProjectileView.new()
		view.animation = bullet.attack.ball
		view.aim(Vector2(bullet.end - bullet.start))
		_mob.get_parent().add_child(view)
		_views[bullet] = view


## Places each sprite where its projectile is at field time [param frame_ms].
func place(frame_ms: int) -> void:
	for bullet: MobAttacks.Bullet in _views:
		var at: Array[float] = bullet.position_at(frame_ms)
		(_views[bullet] as Node2D).position = Vector2(at[0], at[1])


## Frees every sprite (the mob left the tree).
func clear() -> void:
	for view: Node in _views.values():
		view.queue_free()
	_views.clear()
