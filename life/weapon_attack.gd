## How a weapon's basic attack plays on the v83 client (CUserLocal 0x950921 with no skill): which action it
## uses, how fast, when its hit lands and where it reaches.
class_name WeaponAttack
extends RefCounted

## Weapon types: an item id / 10000 % 100 ([method get_weapon_type]).
enum WeaponType {
	NONE = 0,
	ONE_HANDED_SWORD = 30,
	ONE_HANDED_AXE = 31,
	ONE_HANDED_BLUNT = 32,
	DAGGER = 33,
	WAND = 37,
	STAFF = 38,
	## A type only Classic World's damage table lists (multiplier 1 for every action).
	TYPE_39 = 39,
	TWO_HANDED_SWORD = 40,
	TWO_HANDED_AXE = 41,
	TWO_HANDED_BLUNT = 42,
	SPEAR = 43,
	POLEARM = 44,
	BOW = 45,
	CROSSBOW = 46,
	CLAW = 47,
	KNUCKLE = 48,
	GUN = 49,
}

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
## Weapon types whose basic attacks hit with the "sword" effects; the rest of the weapons use "mace"
## (0x75A628).
const SWORD_HIT_TYPES: Array[WeaponType] = [WeaponType.ONE_HANDED_SWORD, WeaponType.ONE_HANDED_AXE,
		WeaponType.DAGGER, WeaponType.TWO_HANDED_SWORD, WeaponType.TWO_HANDED_AXE, WeaponType.SPEAR,
		WeaponType.POLEARM]
const MACE_HIT_TYPES: Array[WeaponType] = [WeaponType.ONE_HANDED_BLUNT, WeaponType.WAND, WeaponType.STAFF,
		WeaponType.TYPE_39, WeaponType.TWO_HANDED_BLUNT, WeaponType.BOW, WeaponType.CROSSBOW, WeaponType.CLAW,
		WeaponType.KNUCKLE, WeaponType.GUN]
## Final ("F") attack actions use the "F" hit effect; the others pick "1" or "2" at random.
const FINAL_ACTIONS: Array[int] = [8, 12, 15, 18, 21, 27, 30]
## Attack speeds stay within these (weapon "attackSpeed" plus boosters, 0x765066).
const MIN_SPEED: int = 2
const MAX_SPEED: int = 10
## Classic World's range (get_attack_speed 0x14083FA70).
const CLASSIC_WORLD_MIN_SPEED: int = 0
const CLASSIC_WORLD_MAX_SPEED: int = 12
const DEFAULT_SPEED: int = 6
## Frames last (speed + SPEED_OFFSET) / SPEED_DIVISOR of their normal length.
const SPEED_OFFSET: int = 10
const SPEED_DIVISOR: float = 16.0


## The action [param weapon] attacks with: proneStab when [param prone], else one of its choices picked by
## [param roll] (the character's generator). -1 when it can't attack.
## The weapon type of item [param item_id] (0 for none).
static func get_weapon_type(item_id: int) -> WeaponType:
	@warning_ignore("integer_division", "int_as_enum_without_cast")
	return (item_id / 10000 % 100) as WeaponType if item_id > 0 else WeaponType.NONE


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
static func get_delay_scale(weapon: AvatarPartData, job: int = 0) -> float:
	# Magicians attack at the default speed whatever they hold.
	@warning_ignore("integer_division")
	var speed: int = DEFAULT_SPEED if job % 1000 / 100 == 2 else int(weapon.info.get("attackSpeed", DEFAULT_SPEED))
	if ClientRules.classic_world:
		speed = clampi(speed, CLASSIC_WORLD_MIN_SPEED, CLASSIC_WORLD_MAX_SPEED)
	else:
		speed = clampi(speed, MIN_SPEED, MAX_SPEED)
	return (speed + SPEED_OFFSET) / SPEED_DIVISOR


## The hit effect (in Character/Afterimage/hit.img) a basic attack with [param weapon] using [param action]
## shows on the mobs it hits (0x75A628): "sword" or "mace" by weapon type, then "F" for final actions or "1" /
## "2" by [param roll] (the C runtime's rand()). Empty for weapons with none. Event weapons with their own
## ("anniversary") and cash weapon covers aren't handled yet.
static func get_hit_effect_name(weapon: AvatarPartData, action: int, roll: int) -> String:
	@warning_ignore("integer_division")
	var weapon_type: WeaponType = get_weapon_type(weapon.id)
	var effect: String
	if weapon_type in SWORD_HIT_TYPES:
		effect = "sword"
	elif weapon_type in MACE_HIT_TYPES:
		effect = "mace"
	else:
		return ""
	if action in FINAL_ACTIONS:
		return effect + "F"
	return effect + ("2" if roll % 2 == 0 else "1")


## Where an attack in [param area] strikes a mob whose body is [param body]: the center of their overlap, the
## attack area first shrunk or grown to overlap by at least a pixel (0x664603).
static func get_hit_point(area: Rect2i, body: Rect2i) -> Vector2i:
	var left: int = area.position.x
	var top: int = area.position.y
	var right: int = area.end.x
	var bottom: int = area.end.y
	if left >= body.end.x:
		left = body.end.x - 1
	elif right <= body.position.x:
		right = body.position.x + 1
	if top >= body.end.y:
		top = body.end.y - 1
	elif bottom <= body.position.y:
		bottom = body.position.y + 1
	var overlap_left: int = maxi(left, body.position.x)
	var overlap_top: int = maxi(top, body.position.y)
	var overlap_right: int = mini(right, body.end.x)
	var overlap_bottom: int = mini(bottom, body.end.y)
	@warning_ignore("integer_division")
	return Vector2i((overlap_right + overlap_left) / 2, (overlap_bottom + overlap_top) / 2)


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
