## How a weapon's basic attack plays on the v83 client (CUserLocal 0x950921 with no skill): which action it
## uses, how fast, when its hit lands and where it reaches.
class_name WeaponAttack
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
const DEFAULT_SPEED: int = 6
## Frames last (speed + SPEED_OFFSET) / SPEED_DIVISOR of their normal length.
const SPEED_OFFSET: int = 10
const SPEED_DIVISOR: float = 16.0


## The action [param weapon] attacks with: proneStab when [param prone], else one of its choices picked by
## [param roll] (the character's generator). -1 when it can't attack.
static func choose_action(weapon: AvatarPartData, prone: bool, roll: int) -> int:
	if weapon == null:
		return -1
	var choices: Array = CHOICES.get(int(weapon.info.get("attack", 0)), [])
	var action: int = PRONE_ACTION if prone else (choices[roll % choices.size()] if not choices.is_empty() else -1)
	return action if ACTIONS.has(action) else -1


## Returns the body action name of attack [param action].
static func get_action_name(action: int) -> StringName:
	return ACTIONS[action][0]


## How much longer than normal [param weapon]'s attack frames last.
static func get_delay_scale(weapon: AvatarPartData) -> float:
	var speed: int = clampi(int(weapon.info.get("attackSpeed", DEFAULT_SPEED)), MIN_SPEED, MAX_SPEED)
	return (speed + SPEED_OFFSET) / SPEED_DIVISOR


## When the hit of [param action] lands after it starts, given its frames' [param scaled_duration] in ms
## (0x950921: hit time × scaled duration / duration).
static func get_hit_ms(action: int, scaled_duration: int) -> int:
	@warning_ignore("integer_division")
	return int(ACTIONS[action][2]) * scaled_duration / int(ACTIONS[action][1])


## The area [param action] reaches: [param weapon]'s afterimage range (mirrored when facing right) at
## [param at]. The afterimage set is the character's [param mastery] for the weapon: the "mastery" value of its
## mastery skill's level, 0 without one (0x764795 → 0x764AFE, e.g. Sword Mastery 1100000 / 1200000: 1 at
## Lv 1-2 up to 10 at Lv 19-20), so leveling the skill lengthens the reach.
static func get_range(weapon: AvatarPartData, action: int, at: Vector2i, facing_left: bool,
		mastery: int = 0) -> Rect2i:
	var afterimage: AfterimageData = Assets.afterimage(str(weapon.info.get("afterImage", "")))
	if afterimage == null:
		return Rect2i()
	var area: Rect2i = afterimage.get_range(mastery, get_action_name(action))
	if not facing_left:
		area = Rect2i(-area.end.x, area.position.y, area.size.x, area.size.y)
	return Rect2i(area.position + at, area.size)
