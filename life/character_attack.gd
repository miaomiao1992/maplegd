## The local character's basic attack (no skill) on the v83 client (CUserLocal 0x950921): rolls the weapon's
## attack action, finds the mob it reaches when it starts and works out when the hit lands ([WeaponAttack]).
class_name CharacterAttack
extends RefCounted

## A basic attack hits at most this many mobs (0x678476).
const MAX_TARGETS: int = 1


## A started attack: the action, its name and frame scale, when its hit lands, and the mob it reaches (null
## when none).
class Swing:
	var action: int = 0
	var action_name: StringName
	var delay_scale: float = 1.0
	var hit_ms: int = 0
	var target: Mob
	## The hit effect shown on the target, and where it struck relative to the target's shown position.
	var hit_effect: String = ""
	var hit_offset := Vector2i.ZERO
	## The weapon's range the attack tested (empty when the weapon has none).
	var area := Rect2i()


## Starts a basic attack with [param weapon] by a character at [param at] (its shown position) facing
## [param facing_left], lying down when [param prone], against [param mobs] (in spawn order): the nearest one
## whose body the range touches, ties going to the one that spawned first (Classic World's rule; v83 takes the
## first in spawn order, 0x678476). Nearest is measured between shown positions.
## [param avatar] gives the action's frame lengths and [param random] is the character's own generator
## (CWvsContext +0x3534), which rolls once per attack. Returns null when the weapon can't attack.
static func start(weapon: AvatarPartData, avatar: Avatar, at: Vector2i, facing_left: bool, prone: bool,
		mobs: Array[Mob], random: CRand32, job: int = 0) -> Swing:
	var action: int = WeaponAttack.choose_action(weapon, prone, random.next())
	if action < 0:
		return null
	var swing := Swing.new()
	swing.action = action
	swing.action_name = WeaponAttack.get_action_name(action)
	swing.delay_scale = WeaponAttack.get_delay_scale(weapon, job)
	swing.hit_ms = WeaponAttack.get_hit_ms(action, avatar.get_action_duration(swing.action_name, swing.delay_scale))
	var area: Rect2i = WeaponAttack.get_range(weapon, action, at, facing_left)
	swing.area = area
	if area.has_area():
		var nearest: int = -1
		for mob: Mob in mobs:
			if not mob.can_be_hit() or not area.intersects(mob.get_hit_area()):
				continue
			var distance: int = (mob.shown_position - at).length_squared()
			if nearest < 0 or distance < nearest:
				nearest = distance
				swing.target = mob
	if swing.target != null:
		swing.hit_effect = WeaponAttack.get_hit_effect_name(weapon, action, randi())
		swing.hit_offset = WeaponAttack.get_hit_point(area, swing.target.get_body_area()) \
				- swing.target.shown_position
	return swing

