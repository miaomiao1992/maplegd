@tool
## A mob template converted from "Mob/<id>.img".
class_name MobData
extends Resource

@export var id: int
## The name from String/Mob.img.
@export var mob_name: String = ""
## The template's "info" properties (e.g. "speed", "flySpeed", "level"), keyed by WZ name.
@export var info: Dictionary = { }
## Animations by action name ("stand", "move", "jump", "fly", "hit1", "die1", ...).
@export var animations: Dictionary = { }
## Attacks in order ("attack1", "attack2", ...).
@export var attacks: Array[MobAttackData] = []
## Skills the template can be asked to use ("info/skill").
@export var skills: Array[MobSkillEntry] = []


## Returns the info property [param key], or [param default] when the template does not define it.
func get_info(key: String, default: Variant = null) -> Variant:
	return info.get(key, default)


## Whether the template is a friendly mob (info "damagedByMob" > 0; mobs.md 16c): other mobs hurt it, players can't.
func is_friendly() -> bool:
	return int(get_info("damagedByMob", 0)) > 0


## Whether the template is a boss (info "boss").
func is_boss() -> bool:
	return int(get_info("boss", 0)) != 0


## Returns the animation for [param action], or null when the mob does not have it.
func get_animation(action: StringName) -> SpriteAnimationData:
	return animations.get(action) as SpriteAnimationData


## Returns how mobs of this template move, from the animations they have ("fly", "jump", "move").
func get_move_ability() -> MobMovementController.MoveAbility:
	if get_animation(&"fly") != null:
		return MobMovementController.MoveAbility.FLY
	if get_animation(&"jump") != null:
		return MobMovementController.MoveAbility.JUMP
	if get_animation(&"move") != null:
		return MobMovementController.MoveAbility.WALK
	return MobMovementController.MoveAbility.STOP


## Mobs accelerate and brake this many times harder than characters (v83 CAttrShoe, read from a live client),
## so they turn around almost instantly.
const WALK_FORCE_SCALE: float = 10.0
## First skill action ("skill1").
const SKILL_ACTION: int = 21
## A revived mob appears playing this action ("revive").
const REVIVE_ACTION: int = 76
## First hit reaction ("hit1"), and how many there can be.
const HIT_ACTION: int = 6
const MAX_HIT_ACTIONS: int = 3
## Highest walk / fly speed, in percent.
const SPEED_CAP: int = 140
## The slowest a mob gets, in % (mobs.md 34).
const SLOW_FLOOR: int = 10


## Returns the movement stats of this template: walk and fly speed (speed + [param speed_change] + 100)% clamped to
## 0..140% (v83 CMobTemplate 0x67CF06; a slow lowers the speed term, buffs.md 17), and ten times the walking force
## and drag.
func create_movement_attributes(speed_change: int = 0) -> MovementAttributes:
	var attributes := MovementAttributes.new()
	attributes.walk_speed = _clamp_speed(int(get_info("speed", 0)) + 100, speed_change) * 0.01
	attributes.walk_acceleration = WALK_FORCE_SCALE
	attributes.walk_drag = WALK_FORCE_SCALE
	if get_animation(&"fly") != null:
		attributes.fly_acceleration = 1.0
		attributes.fly_speed = _clamp_speed(int(get_info("flySpeed", 0)) + 100, speed_change) * 0.01
	return attributes


## A speed of [param base] % changed by [param speed_change], always in 10..140 % (mobs.md 34, dec6.c:890).
static func _clamp_speed(base: int, speed_change: int) -> int:
	return clampi(base + speed_change, SLOW_FLOOR, SPEED_CAP)


## Returns how long the animation of [param action] takes to play once, in ms (CMob 0x664DA5), or 0.
func get_action_duration(action: StringName) -> int:
	var animation: SpriteAnimationData = get_animation(action)
	return animation.get_duration() if animation != null else 0


## Animation name of a mob action: "attack<n>" for attack actions (12 onwards), "skill<n>" for skill actions
## (21 onwards).
static func get_action_name(action: int) -> StringName:
	if action == REVIVE_ACTION:
		return &"revive"
	if action >= SKILL_ACTION:
		return StringName("skill%d" % (action - SKILL_ACTION + 1))
	if action >= HIT_ACTION and action < HIT_ACTION + MAX_HIT_ACTIONS:
		return StringName("hit%d" % (action - HIT_ACTION + 1))
	return StringName("attack%d" % (action - 11))


## Returns true for the hit reactions ("hit1".."hit3").
static func is_hit_action(action: int) -> bool:
	return action >= HIT_ACTION and action < HIT_ACTION + MAX_HIT_ACTIONS
