@tool
## Ammunition a ranged weapon fires: arrows ("Item/Consume/0206.img/<id>") or throwing stars ("0207.img").
class_name BulletData
extends Resource

@export var id: int = 0
## The item's "info" properties (e.g. "incWAT", the attack throwing stars add), keyed by their WZ name.
@export var info: Dictionary = { }
## How the projectile looks in flight (WZ "bullet"); it faces left.
@export var animation: SpriteAnimationData


## The weapon attack the projectile adds to the shot (stars; arrows add none).
func get_attack() -> int:
	return int(info.get("incWAT", 0))
