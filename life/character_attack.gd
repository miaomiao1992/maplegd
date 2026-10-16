## The local character's basic attack (no skill) on the v83 client (CUserLocal 0x950921): picks the weapon's
## attack action, finds the mob it reaches when it starts and works out when the hit lands.
class_name CharacterAttack
extends RefCounted

## Action used when attacking while lying down ("proneStab").
const PRONE_ACTION: int = 32
## Basic attack actions by the weapon's "attack" type (0xBDAFD8, entry 2 × type − 2).
const CHOICES: Dictionary = {
	1: [5, 6, 7, 16, 17],
	2: [10, 13, 14, 19, 20],
	3: [9, 11],
	4: [9, 19],
	5: [9, 10, 11, 16, 17],
	6: [6],
	7: [16, 17],
	8: [16, 17],
	9: [9, 10, 10],
}
## Attack actions: body action name, length and the moment the hit lands, in ms at normal speed (action
## table 0xBEC620, read from a live client).
const ACTIONS: Dictionary = {
	5: [&"swingO1", 800, 450],
	6: [&"swingO2", 800, 450],
	7: [&"swingO3", 800, 450],
	8: [&"swingOF", 700, 400],
	9: [&"swingT1", 800, 450],
	10: [&"swingT2", 800, 450],
	11: [&"swingT3", 800, 450],
	12: [&"swingTF", 700, 500],
	13: [&"swingP1", 800, 450],
	14: [&"swingP2", 800, 450],
	15: [&"swingPF", 700, 500],
	16: [&"stabO1", 800, 350],
	17: [&"stabO2", 800, 350],
	18: [&"stabOF", 700, 400],
	19: [&"stabT1", 750, 400],
	20: [&"stabT2", 750, 400],
	21: [&"stabTF", 700, 500],
	32: [&"proneStab", 700, 300],
}
## Attack speeds stay within these (weapon "attackSpeed" plus boosters, 0x765066).
const MIN_SPEED: int = 2
const MAX_SPEED: int = 10
## Frames last (speed + SPEED_OFFSET) / SPEED_DIVISOR of their normal length.
const SPEED_OFFSET: int = 10
const SPEED_DIVISOR: float = 16.0
## A basic attack hits at most this many mobs (0x678476).
const MAX_TARGETS: int = 1


## A started attack: the action, its name, how long it plays and when its hit lands, and the mob it reaches
## (null when none).
class Swing:
	var action: int = 0
	var action_name: StringName
	var delay_scale: float = 1.0
	var hit_ms: int = 0
	var target: Mob


## Starts a basic attack with [param weapon] by a character at [param at] (its shown position) facing
## [param facing_left], lying down when [param prone], against [param mobs] in their field order. [param avatar]
## gives the action's frame lengths and [param random] is the character's own generator (CWvsContext
## +0x3534), which rolls every time. Returns null when the weapon can't attack.
static func start(weapon: AvatarPartData, avatar: Avatar, at: Vector2i, facing_left: bool, prone: bool,
		mobs: Array[Mob], random: CRand32) -> Swing:
	var roll: int = random.next()
	if weapon == null:
		return null
	var choices: Array = CHOICES.get(int(weapon.info.get("attack", 0)), [])
	var action: int = PRONE_ACTION if prone else (choices[roll % choices.size()] if not choices.is_empty() else -1)
	if not ACTIONS.has(action):
		return null
	var swing := Swing.new()
	swing.action = action
	swing.action_name = ACTIONS[action][0]
	var speed: int = clampi(int(weapon.info.get("attackSpeed", 6)), MIN_SPEED, MAX_SPEED)
	swing.delay_scale = (speed + SPEED_OFFSET) / SPEED_DIVISOR
	@warning_ignore("integer_division")
	swing.hit_ms = int(ACTIONS[action][2]) * avatar.get_action_duration(swing.action_name, swing.delay_scale) \
			/ int(ACTIONS[action][1])
	var area: Rect2i = _range(weapon, swing.action_name, at, facing_left)
	if area.has_area():
		for mob: Mob in mobs:
			if mob.can_be_hit() and _touches_any(area, mob.get_hit_areas()):
				swing.target = mob
				break
	return swing


## The area [param action_name] reaches: the weapon afterimage's range for its level (mirrored when facing
## right) at [param at].
static func _range(weapon: AvatarPartData, action_name: StringName, at: Vector2i, facing_left: bool) -> Rect2i:
	var afterimage: AfterimageData = Assets.afterimage(str(weapon.info.get("afterImage", "")))
	if afterimage == null:
		return Rect2i()
	@warning_ignore("integer_division")
	var bucket: int = int(weapon.info.get("reqLevel", 0)) / 10
	var area: Rect2i = afterimage.get_range(bucket, action_name)
	if not facing_left:
		area = Rect2i(-area.end.x, area.position.y, area.size.x, area.size.y)
	return Rect2i(area.position + at, area.size)


static func _touches_any(area: Rect2i, mob_areas: Array[Rect2i]) -> bool:
	for mob_area: Rect2i in mob_areas:
		if area.intersects(mob_area):
			return true
	return false
