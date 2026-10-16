## One of a mob template's attacks ("attack<n>/info"), as the v83 client reads it (CMobTemplate 0x67FD81).
class_name MobAttackData
extends Resource

## How the attack reaches its target.
enum Type {
	## Hits whatever is inside [member range] when it lands.
	RANGE = 0,
	## Hits the chosen target directly when it is within [member reach] of [member start_point] (it can't be
	## dodged once started).
	TARGETED = 1,
	## Fires a projectile ([member ball]) from [member start_point] towards the target.
	PROJECTILE = 2,
	## Area attacks striking [member area_attack_count] random columns [member range] wide: on the ground
	## near the mob's height (3) or at its height (4). Only started while the mob faces left.
	AREA_GROUND = 3,
	AREA = 4,
}

## 0 for "attack1".
@export var index: int = 0
@export var type: Type = Type.RANGE
@export var inactive: bool = false
## MP the attack costs; it is skipped while the mob has less.
@export var mp_cost: int = 0
@export var physical_damage: int = 0
@export var magic: bool = false
## Only hits targets standing on a foothold (jump to dodge).
@export var jump_attack: bool = false
## Projectile speed (px per 0.6 s per 100).
@export var bullet_speed: int = 100
@export var deadly: bool = false
## Shakes the screen when it lands.
@export var tremble: bool = false
@export var do_first: bool = false
@export var mp_burn: int = 0
## Knocks the target far away instead of the usual hit knockback.
@export var knockback: bool = false
@export var special_attack: bool = false
## Delay before the attack effect is shown and before the attack lands, in ms.
@export var effect_after: int = 0
@export var attack_after: int = 0
## Area of RANGE attacks, or of one column of area attacks, relative to the mob facing left (WZ range/lt,
## range/rb).
@export var range: Rect2i
## Projectiles and targeted attacks: where they start (facing left) and how far they reach.
@export var start_point: Vector2i
@export var reach: int = 0
## Area attacks: the first column (relative to the mob, in column widths), the number of columns (at most
## 32) and how many are struck.
@export var area_start: int = 0
@export var area_count: int = 0
@export var area_attack_count: int = 0
@export var element: String = ""
@export var effect: SpriteAnimationData
@export var ball: SpriteAnimationData
@export var hit: SpriteAnimationData
@export var area_warning: SpriteAnimationData
