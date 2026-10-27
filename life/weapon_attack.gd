## How a weapon's basic attack plays (v83 CUserLocal 0x950921 / 0x9537D5 with no skill; Classic World
## TryDoingMeleeAttack 0x142924230 / TryDoingShootAttack 0x14292D720): which action it uses, how fast, when
## its hit lands and where it reaches.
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

## Attack actions both clients number alike: the swings and stabs.
const SWING_STAB_ACTIONS: Dictionary = {
	5: &"swingO1",
	6: &"swingO2",
	7: &"swingO3",
	8: &"swingOF",
	9: &"swingT1",
	10: &"swingT2",
	11: &"swingT3",
	12: &"swingTF",
	13: &"swingP1",
	14: &"swingP2",
	15: &"swingPF",
	16: &"stabO1",
	17: &"stabO2",
	18: &"stabOF",
	19: &"stabT1",
	20: &"stabT2",
	21: &"stabTF",
}
## The other attack actions by client. v83 registers its actions in this order (0x4A38E7), with copies of
## swingO1-3 for claws (24-26) and of swingO1, swingO3 and stabO1 (28-30); Classic World drops the copies
## (claws throw with swingO1-3 themselves), so its shootF and proneStab move to 24 and 25, and its table goes on to
## the 2nd-job actions (combat.md 6: 26-34, 35-50, rushT 61, rushO 62; v83's numbers differ after 23).
const CLIENT_ACTIONS: Dictionary = {
	ClientRules.Client.CLASSIC_WORLD: {
		22: &"shoot1",
		23: &"shoot2",
		24: &"shootF",
		25: &"proneStab",
		26: &"prone",
		27: &"heal",
		28: &"fly",
		29: &"jump",
		30: &"sit",
		31: &"ladder",
		32: &"rope",
		33: &"dead",
		34: &"blink",
		35: &"alert2",
		36: &"alert3",
		37: &"alert4",
		38: &"alert5",
		39: &"ladder2",
		40: &"rope2",
		41: &"shoot6",
		42: &"magic1",
		43: &"magic2",
		44: &"magic3",
		45: &"burster1",
		46: &"burster2",
		47: &"savage",
		48: &"avenger",
		49: &"assaulter",
		50: &"prone2",
		61: &"rushT",
		62: &"rushO",
	},
	ClientRules.Client.V83: {
		22: &"shoot1",
		23: &"shoot2",
		24: &"swingO1",
		25: &"swingO2",
		26: &"swingO3",
		27: &"shootF",
		28: &"swingO1",
		29: &"swingO3",
		30: &"stabO1",
		32: &"proneStab",
	},
}
## Action used when attacking while lying down ("proneStab"), by client.
const PRONE_ACTIONS: Dictionary = { ClientRules.Client.CLASSIC_WORLD: 25, ClientRules.Client.V83: 32 }
## Melee actions by the weapon's "attack" type (v83 0xBDAFD8, Classic World 0x143AE46F0: row 2 × type − 2;
## the rows between are skills' alternates). The clients differ only in type 9.
const MELEE_CHOICES: Dictionary = {
	ClientRules.Client.CLASSIC_WORLD: {
		1: [5, 6, 7, 16, 17],
		2: [10, 13, 14, 19, 20],
		3: [9, 11],
		4: [9, 19],
		5: [9, 10, 11, 16, 17],
		6: [6],
		7: [16, 17],
		8: [16, 17],
		9: [9, 10],
	},
	ClientRules.Client.V83: {
		1: [5, 6, 7, 16, 17],
		2: [10, 13, 14, 19, 20],
		3: [9, 11],
		4: [9, 19],
		5: [9, 10, 11, 16, 17],
		6: [6],
		7: [16, 17],
		8: [16, 17],
		9: [9, 10, 10],
	},
}
## The alternate (Final Attack) melee rows by the weapon's "attack" type (combat.md 6); a bow's alternate shot is
## shootF.
const FINAL_ATTACK_CHOICES: Dictionary = { 1: [8, 18], 2: [15, 21], 3: [24], 5: [12, 18], 8: [16] }
const FINAL_ATTACK_SHOT: int = 24
## Rush (Fighter, Page, Spearman) picks its action by weapon, not at random: entry 0 with a two-handed weapon
## (types 40-59), else entry 1 (combat.md 6).
const RUSH_SKILLS: Array[int] = [1101005, 1201005, 1301005]
const TWO_HANDED_TYPES := Vector2i(40, 59)
## Shot actions by the weapon's "attack" type (v83 0xBDB188, Classic World 0x143AE48A0, same rows): bows
## shoot1, crossbows shoot2, claws throw with a swing. Guns (pirates) are left out.
const SHOOT_CHOICES: Dictionary = {
	ClientRules.Client.CLASSIC_WORLD: { 3: [22], 4: [23], 7: [5, 6, 7] },
	ClientRules.Client.V83: { 3: [22], 4: [23], 7: [24, 25, 26] },
}
## Weapon types whose basic attacks hit with the "sword" effects; the rest of the weapons use "mace"
## (0x75A628).
const SWORD_HIT_TYPES: Array[WeaponType] = [
	WeaponType.ONE_HANDED_SWORD,
	WeaponType.ONE_HANDED_AXE,
	WeaponType.DAGGER,
	WeaponType.TWO_HANDED_SWORD,
	WeaponType.TWO_HANDED_AXE,
	WeaponType.SPEAR,
	WeaponType.POLEARM,
]
const MACE_HIT_TYPES: Array[WeaponType] = [
	WeaponType.ONE_HANDED_BLUNT,
	WeaponType.WAND,
	WeaponType.STAFF,
	WeaponType.TYPE_39,
	WeaponType.TWO_HANDED_BLUNT,
	WeaponType.BOW,
	WeaponType.CROSSBOW,
	WeaponType.CLAW,
	WeaponType.KNUCKLE,
	WeaponType.GUN,
]
## Final ("F") attack actions use the "F" hit effect; the others pick "1" or "2" at random
## (is_final_attack_action 0x1420404C0, mask 0x1249000: swingTF, swingPF, stabOF, stabTF and shootF).
const FINAL_ACTIONS: Array[int] = [12, 15, 18, 21, 24]
## The barehands pseudo-weapon's afterimage, which marks it.
const BAREHANDS_AFTERIMAGE: String = "barehands"
## How far ranged weapons shoot (CSkillInfo::GetShootRange 0x14080EAD0 with no skill).
const SHOOT_RANGES: Dictionary = { WeaponType.BOW: 300, WeaponType.CROSSBOW: 300, WeaponType.CLAW: 200 }
## Attack speeds stay within these (weapon "attackSpeed" plus boosters, 0x765066).
const MIN_SPEED: int = 2
const MAX_SPEED: int = 10
## Classic World's range (get_attack_speed 0x14083FA70).
const CLASSIC_WORLD_MIN_SPEED: int = 0
const CLASSIC_WORLD_MAX_SPEED: int = 12
const DEFAULT_SPEED: int = 6
## An admin's attack speed override (the dev tools; [constant MIN_OVERRIDE_SPEED] to [constant MAX_OVERRIDE_SPEED],
## past CW's 0-12), [constant SPEED_OVERRIDE_OFF] for none: every swing uses it, its frame scale uncapped. Below 0
## swings get quicker still: -9 plays the frames at 1/16 of their length.
static var override_speed: int = SPEED_OVERRIDE_OFF
const MIN_OVERRIDE_SPEED: int = -9
const MAX_OVERRIDE_SPEED: int = 999
const SPEED_OVERRIDE_OFF: int = -1000
## Frames last (speed + SPEED_OFFSET) / SPEED_DIVISOR of their normal length.
const SPEED_OFFSET: int = 10
const SPEED_DIVISOR: float = 16.0
## Speeds above this scale the frames as this one (the scale caps at 10 after CW's 0..12 clamp).
const MAX_SCALED_SPEED: int = 10
## When the hit lands for an action without frames (0x950921).
const DEFAULT_HIT_MS: int = 120


## The weapon type of item [param item_id] (0 for none).
static func get_weapon_type(item_id: int) -> WeaponType:
	@warning_ignore("integer_division", "int_as_enum_without_cast")
	return (item_id / 10000 % 100) as WeaponType if item_id > 0 else WeaponType.NONE


## True for weapons that shoot ([constant SHOOT_RANGES]: bows, crossbows and claws).
static func is_shoot_weapon(weapon: AvatarPartData) -> bool:
	return weapon != null and SHOOT_RANGES.has(get_weapon_type(weapon.id))


## How far [param weapon] shoots, in pixels from the character.
static func get_shoot_range(weapon: AvatarPartData) -> int:
	return int(SHOOT_RANGES.get(get_weapon_type(weapon.id), 0))


## The melee action [param weapon] attacks with: proneStab when [param prone], else one of its choices picked
## by [param roll] (the character's generator). -1 when it can't attack.
static func choose_action(weapon: AvatarPartData, prone: bool, roll: int) -> int:
	if weapon == null:
		return -1
	if prone:
		return PRONE_ACTIONS[ClientRules.client]
	return _choose(MELEE_CHOICES, weapon, roll)


## The action [param weapon] shoots with, picked by [param roll]; -1 when it doesn't shoot.
static func choose_shoot_action(weapon: AvatarPartData, roll: int) -> int:
	return _choose(SHOOT_CHOICES, weapon, roll) if weapon != null else -1


## The action [param skill] attacks with, picked by [param roll]: one of its own actions, or [param weapon]'s
## when it has none (0x14083EEF0). -1 when it can't attack.
static func choose_skill_action(weapon: AvatarPartData, skill: SkillData, roll: int) -> int:
	if skill.actions.is_empty():
		return choose_action(weapon, false, roll)
	if skill.id in RUSH_SKILLS:
		var type: int = get_weapon_type(weapon.id) if weapon != null else 0
		var two_handed: bool = type >= TWO_HANDED_TYPES.x and type <= TWO_HANDED_TYPES.y
		return get_action_id(StringName(skill.actions[0 if two_handed or skill.actions.size() < 2 else 1]))
	return get_action_id(StringName(skill.actions[roll % skill.actions.size()]))


## The action a Final Attack swings with: one of the weapon's alternate row picked by [param roll], shootF for a
## bow's shot ([param shooting]); the normal choice when the weapon has no alternate row.
static func choose_final_attack_action(weapon: AvatarPartData, shooting: bool, roll: int) -> int:
	if weapon == null:
		return -1
	var type: int = int(weapon.info.get("attack", 0))
	if shooting:
		return FINAL_ATTACK_SHOT if type == 3 else choose_shoot_action(weapon, roll)
	var choices: Array = FINAL_ATTACK_CHOICES.get(type, [])
	return int(choices[roll % choices.size()]) if not choices.is_empty() else choose_action(weapon, false, roll)


## Whether [param action] is a pieced (composite) action: ids 35-50 and 57-64 (animation-and-effects.md 3).
static func is_pieced(action: int) -> bool:
	return (action >= 35 and action <= 50) or (action >= 57 and action <= 64)


## The client's number for attack action [param action_name] (-1 for none).
static func get_action_id(action_name: StringName) -> int:
	for table: Dictionary in [SWING_STAB_ACTIONS, CLIENT_ACTIONS[ClientRules.client]]:
		for action: int in table:
			if table[action] == action_name:
				return action
	return -1


## Returns the body action name of attack [param action] (empty for none).
static func get_action_name(action: int) -> StringName:
	return SWING_STAB_ACTIONS.get(action, CLIENT_ACTIONS[ClientRules.client].get(action, &""))


## How much longer than normal [param weapon]'s attack frames last, with [param bonus] (a Booster's x) added to the
## speed before the clamp (combat.md 7).
static func get_delay_scale(weapon: AvatarPartData, job: int = 0, bonus: int = 0) -> float:
	# Magicians attack at the default speed whatever they hold.
	@warning_ignore("integer_division")
	var speed: int = DEFAULT_SPEED if job % 1000 / 100 == 2 else int(weapon.info.get("attackSpeed", DEFAULT_SPEED))
	speed += bonus
	if ClientRules.classic_world:
		speed = clampi(speed, CLASSIC_WORLD_MIN_SPEED, CLASSIC_WORLD_MAX_SPEED)
	else:
		speed = clampi(speed, MIN_SPEED, MAX_SPEED)
	return get_speed_scale(speed)


## How much longer than normal attack frames last at attack speed [param speed] (the frame scale stops at speed
## 10 even where the speed itself reaches 12; combat.md 7).
static func get_speed_scale(speed: int) -> float:
	if override_speed != SPEED_OVERRIDE_OFF:
		return (override_speed + SPEED_OFFSET) / SPEED_DIVISOR
	return (mini(speed, MAX_SCALED_SPEED) + SPEED_OFFSET) / SPEED_DIVISOR


## The hit effect (in Character/Afterimage/hit.img) a basic attack with [param weapon] using [param action]
## shows on the mobs it hits (0x75A628): "sword" or "mace" by weapon type, then "F" for final actions or "1" /
## "2" by [param roll] (the C runtime's rand()). Empty for weapons with none. Event weapons with their own
## ("anniversary") and cash weapon covers aren't handled yet.
static func get_hit_effect_name(weapon: AvatarPartData, action: int, roll: int) -> String:
	# Barehanded hits draw nothing (CW has no "chain" set).
	if str(weapon.info.get("afterImage", "")) == BAREHANDS_AFTERIMAGE:
		return ""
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


## When the hit of [param action_name] lands after it starts, given its frames' [param scaled_duration] in ms
## (0x950921: hit time × scaled duration / duration). The client works both out from the [param body]
## frames when it loads them (v83 0x406ABD): the duration is their total |delay|, the hit time the start of
## the last frame, or for a pieced action (ids 35-50, 57-64) the sum of its negative delays (magic1 900 ms,
## savage 360; animation-and-effects.md 3-4).
static func get_hit_ms(body: AvatarPartData, action_name: StringName, scaled_duration: int) -> int:
	var frames: Array = body.get_frames(action_name) if body != null else []
	if frames.is_empty():
		return DEFAULT_HIT_MS
	var duration: int = 0
	var negative: int = 0
	for frame: AvatarFrameData in frames:
		duration += absi(frame.delay)
		negative += -frame.delay if frame.delay < 0 else 0
	if duration <= 0:
		return DEFAULT_HIT_MS
	var hit_time: int = (
		negative
		if is_pieced(get_action_id(action_name))
		else duration - absi((frames[-1] as AvatarFrameData).delay)
	)
	@warning_ignore("integer_division")
	return hit_time * scaled_duration / duration


## The area [param action] reaches: [param weapon]'s afterimage range (mirrored when facing right) at
## [param at]. The afterimage set is the character's [param mastery] for the weapon: the "mastery" value of its
## mastery skill's level, 0 without one (0x764795 → 0x764AFE, e.g. Sword Mastery 1100000 / 1200000: 1 at
## Lv 1-2 up to 10 at Lv 19-20), so leveling the skill lengthens the reach. With [param max_reach], the area
## reaches no farther in front than that (Classic World's melee try of a ranged weapon: 65 px).
static func get_range(
	weapon: AvatarPartData,
	action: int,
	at: Vector2i,
	facing_left: bool,
	mastery: int = 0,
	max_reach: int = -1,
) -> Rect2i:
	var afterimage: AfterimageData = Assets.afterimage(str(weapon.info.get("afterImage", "")))
	if afterimage == null:
		return Rect2i()
	var area: Rect2i = afterimage.get_range(mastery, get_action_name(action))
	if max_reach >= 0 and area.has_area():
		var left: int = mini(maxi(area.position.x, -max_reach), area.end.x - 1)
		area = Rect2i(left, area.position.y, area.end.x - left, area.size.y)
	if not facing_left:
		area = Rect2i(-area.end.x, area.position.y, area.size.x, area.size.y)
	return Rect2i(area.position + at, area.size)


static func _choose(table: Dictionary, weapon: AvatarPartData, roll: int) -> int:
	var choices: Array = table[ClientRules.client].get(int(weapon.info.get("attack", 0)), [])
	if choices.is_empty():
		return -1
	var action: int = choices[roll % choices.size()]
	return action if get_action_name(action) != &"" else -1
