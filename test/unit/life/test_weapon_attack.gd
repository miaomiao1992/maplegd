## WeaponAttack's static rules: weapon types, CW vs v83 action numbering, action choices (melee,
## shots, skills, Final Attack, Rush), pieced actions, attack speed scales, hit effects, hit points,
## hit timing and reach.
extends "res://test/fixtures/cw_test.gd"

const SWORD: int = 1302000
const SPEAR: int = 1432000
const BOW: int = 1452000
const CROSSBOW: int = 1462000
const CLAW: int = 1472000
const STAFF: int = 1382000
const TWO_HANDED_SWORD: int = 1402000


func after_each() -> void:
	ClientRules.client = ClientRules.Client.CLASSIC_WORLD
	WeaponAttack.override_speed = WeaponAttack.SPEED_OVERRIDE_OFF


func _weapon(item_id: int) -> AvatarPartData:
	return Assets.avatar_part("Weapon", item_id)


func test_weapon_type_from_id() -> void:
	assert_eq(WeaponAttack.get_weapon_type(SWORD), WeaponAttack.WeaponType.ONE_HANDED_SWORD)
	assert_eq(WeaponAttack.get_weapon_type(CLAW), WeaponAttack.WeaponType.CLAW)
	assert_eq(WeaponAttack.get_weapon_type(1392000), WeaponAttack.WeaponType.TYPE_39)
	assert_eq(WeaponAttack.get_weapon_type(0), WeaponAttack.WeaponType.NONE)
	assert_eq(WeaponAttack.get_weapon_type(-5), WeaponAttack.WeaponType.NONE)


## CW drops v83's claw copies, so shootF / proneStab are 24 / 25 (v83: 27 / 32).
func test_action_numbers_by_client() -> void:
	assert_eq(WeaponAttack.get_action_name(25), &"proneStab")
	assert_eq(WeaponAttack.get_action_name(24), &"shootF")
	assert_eq(WeaponAttack.get_action_name(5), &"swingO1")
	assert_eq(WeaponAttack.get_action_name(51), &"")
	assert_eq(WeaponAttack.get_action_id(&"savage"), 47)
	assert_eq(WeaponAttack.get_action_id(&"nothing"), -1)
	ClientRules.client = ClientRules.Client.V83
	assert_eq(WeaponAttack.get_action_name(24), &"swingO1")
	assert_eq(WeaponAttack.get_action_name(32), &"proneStab")
	assert_eq(WeaponAttack.get_action_id(&"proneStab"), 32)
	assert_eq(WeaponAttack.get_action_id(&"shootF"), 27)


func test_melee_choices() -> void:
	var sword: AvatarPartData = _weapon(SWORD)
	var picks: Array[int] = []
	for roll: int in 5:
		picks.append(WeaponAttack.choose_action(sword, false, roll))
	assert_eq(picks, [5, 6, 7, 16, 17] as Array[int])
	assert_eq(WeaponAttack.choose_action(sword, true, 3), 25)
	assert_eq(WeaponAttack.choose_action(null, false, 0), -1)
	assert_eq(WeaponAttack.choose_action(_weapon(SPEAR), false, 7), 14)
	# Bare hands (attack 8) stab.
	assert_eq(WeaponAttack.choose_action(_weapon(1392000), false, 1), 17)
	ClientRules.client = ClientRules.Client.V83
	assert_eq(WeaponAttack.choose_action(sword, true, 0), 32)


## Bows shoot1, crossbows shoot2, claws throw with swingO1-3 (v83: its copies 24-26); melee weapons
## don't shoot.
func test_shoot_choices() -> void:
	assert_eq(WeaponAttack.choose_shoot_action(_weapon(BOW), 9), 22)
	assert_eq(WeaponAttack.choose_shoot_action(_weapon(CROSSBOW), 9), 23)
	assert_eq(WeaponAttack.choose_shoot_action(_weapon(CLAW), 4), 6)
	assert_eq(WeaponAttack.choose_shoot_action(_weapon(SWORD), 0), -1)
	assert_eq(WeaponAttack.choose_shoot_action(null, 0), -1)
	ClientRules.client = ClientRules.Client.V83
	assert_eq(WeaponAttack.choose_shoot_action(_weapon(CLAW), 4), 25)


func test_skill_action_choices() -> void:
	var double_stab: SkillData = Assets.skill(4001002)
	assert_eq(WeaponAttack.choose_skill_action(_weapon(1332000), double_stab, 0), 16)
	assert_eq(WeaponAttack.choose_skill_action(_weapon(1332000), double_stab, 3), 17)
	# No actions of its own: the weapon's choice.
	var power_strike: SkillData = Assets.skill(1001001)
	assert_eq(WeaponAttack.choose_skill_action(_weapon(SWORD), power_strike, 2), 7)
	# Rush: by weapon, not at random (CW's data lists rushO twice).
	var rush: SkillData = Assets.skill(1101005)
	assert_eq(WeaponAttack.choose_skill_action(_weapon(TWO_HANDED_SWORD), rush, 1), 62)
	assert_eq(WeaponAttack.choose_skill_action(_weapon(SWORD), rush, 0), 62)
	var two_actions: SkillData = Assets.skill(1101005).duplicate() as SkillData
	two_actions.actions = ["rushT", "rushO"] as Array[String]
	assert_eq(WeaponAttack.choose_skill_action(_weapon(TWO_HANDED_SWORD), two_actions, 1), 61)
	assert_eq(WeaponAttack.choose_skill_action(_weapon(SWORD), two_actions, 0), 62)


func test_final_attack_choices() -> void:
	assert_eq(WeaponAttack.choose_final_attack_action(_weapon(SWORD), false, 0), 8)
	assert_eq(WeaponAttack.choose_final_attack_action(_weapon(SWORD), false, 1), 18)
	assert_eq(WeaponAttack.choose_final_attack_action(_weapon(SPEAR), false, 1), 21)
	assert_eq(WeaponAttack.choose_final_attack_action(_weapon(BOW), true, 5), 24)
	assert_eq(WeaponAttack.choose_final_attack_action(_weapon(CROSSBOW), true, 5), 23)
	# No alternate row (a staff): the normal choice.
	assert_eq(
		WeaponAttack.choose_final_attack_action(_weapon(STAFF), false, 0),
		WeaponAttack.choose_action(_weapon(STAFF), false, 0),
	)
	assert_eq(WeaponAttack.choose_final_attack_action(null, false, 0), -1)


func test_pieced_actions() -> void:
	for action: int in [35, 42, 50, 57, 64]:
		assert_true(WeaponAttack.is_pieced(action), str(action))
	for action: int in [5, 34, 51, 56, 65]:
		assert_false(WeaponAttack.is_pieced(action), str(action))


## Frames last (speed + 10) / 16; CW clamps the speed to 0-12 (v83 2-10), and the scale stops at 10.
func test_delay_scale() -> void:
	var sword: AvatarPartData = _weapon(SWORD)
	assert_eq(WeaponAttack.get_delay_scale(sword), 0.875)
	assert_eq(WeaponAttack.get_delay_scale(sword, 100, -2), 0.75)
	assert_eq(WeaponAttack.get_delay_scale(sword, 100, -10), 0.625)
	# Magicians swing at the default speed 6 whatever they hold.
	assert_eq(WeaponAttack.get_delay_scale(sword, 200), 1.0)
	assert_eq(WeaponAttack.get_speed_scale(12), 1.25)
	ClientRules.client = ClientRules.Client.V83
	assert_eq(WeaponAttack.get_delay_scale(sword, 100, -10), 0.75)


func test_speed_override() -> void:
	WeaponAttack.override_speed = 0
	assert_eq(WeaponAttack.get_speed_scale(9), 0.625)
	assert_eq(WeaponAttack.get_delay_scale(_weapon(SWORD)), 0.625)
	# Past CW's range both ways, uncapped: -9 is the quickest (1/16 of the frames), 22 twice as slow as 6.
	WeaponAttack.override_speed = WeaponAttack.MIN_OVERRIDE_SPEED
	assert_eq(WeaponAttack.get_speed_scale(9), 0.0625)
	WeaponAttack.override_speed = 22
	assert_eq(WeaponAttack.get_speed_scale(9), 2.0)
	# Buffs and the request gates follow it, against the default speed (the user, 2026-10-28).
	assert_eq(PlayerCombat.get_override_factor(), 2.0)
	WeaponAttack.override_speed = WeaponAttack.MIN_OVERRIDE_SPEED
	assert_eq(PlayerCombat.get_override_factor(), 0.0625)
	WeaponAttack.override_speed = WeaponAttack.SPEED_OVERRIDE_OFF
	assert_eq(PlayerCombat.get_override_factor(), 1.0)
	# Attack skills' reuse delay too, so Power Strike keeps up with plain attacks (the user, 2026-10-29).
	var power_strike: SkillData = Assets.skill(1001001)
	assert_eq(PlayerCombat.get_skill_reuse_delay(power_strike, 1), 300)
	WeaponAttack.override_speed = WeaponAttack.MIN_OVERRIDE_SPEED
	assert_eq(PlayerCombat.get_skill_reuse_delay(power_strike, 1), 18)


func test_hit_effect_names() -> void:
	assert_eq(WeaponAttack.get_hit_effect_name(_weapon(1392000), 16, 0), "")
	assert_eq(WeaponAttack.get_hit_effect_name(_weapon(SWORD), 5, 0), "sword2")
	assert_eq(WeaponAttack.get_hit_effect_name(_weapon(SWORD), 5, 1), "sword1")
	assert_eq(WeaponAttack.get_hit_effect_name(_weapon(SWORD), 12, 1), "swordF")
	assert_eq(WeaponAttack.get_hit_effect_name(_weapon(STAFF), 5, 3), "mace1")
	assert_eq(WeaponAttack.get_hit_effect_name(_weapon(BOW), 24, 3), "maceF")


## The center of the overlap; areas that miss are first stretched to overlap by a pixel.
func test_hit_point() -> void:
	assert_eq(WeaponAttack.get_hit_point(Rect2i(0, 0, 100, 50), Rect2i(50, 10, 100, 100)), Vector2i(75, 30))
	assert_eq(WeaponAttack.get_hit_point(Rect2i(0, 0, 10, 10), Rect2i(20, 0, 10, 10)), Vector2i(20, 5))
	assert_eq(WeaponAttack.get_hit_point(Rect2i(40, 40, 10, 10), Rect2i(0, 0, 20, 20)), Vector2i(19, 19))


func test_shoot_weapons_and_ranges() -> void:
	assert_true(WeaponAttack.is_shoot_weapon(_weapon(BOW)))
	assert_true(WeaponAttack.is_shoot_weapon(_weapon(CLAW)))
	assert_false(WeaponAttack.is_shoot_weapon(_weapon(SWORD)))
	assert_false(WeaponAttack.is_shoot_weapon(null))
	assert_eq(WeaponAttack.get_shoot_range(_weapon(CROSSBOW)), 300)
	assert_eq(WeaponAttack.get_shoot_range(_weapon(CLAW)), 200)
	assert_eq(WeaponAttack.get_shoot_range(_weapon(SWORD)), 0)


func test_hit_ms_without_frames() -> void:
	assert_eq(WeaponAttack.get_hit_ms(null, &"swingO1", 600), WeaponAttack.DEFAULT_HIT_MS)
	var body: AvatarPartData = Assets.avatar_part("", 2000)
	assert_eq(WeaponAttack.get_hit_ms(body, &"no_such_action", 600), WeaponAttack.DEFAULT_HIT_MS)


func test_hit_ms_table() -> void:
	var body: AvatarPartData = Assets.avatar_part("", 2000)
	var table: Array = []
	for action: StringName in [&"swingO1", &"swingO2", &"stabO1", &"shoot1", &"proneStab", &"magic1", &"savage"]:
		table.append([action, WeaponAttack.get_hit_ms(body, action, 1000), WeaponAttack.get_hit_ms(body, action, 700)])
	assert_snapshot("life/hit_ms_table", table)


## Facing right mirrors the facing-left area; a max reach caps how far in front it goes.
func test_range_mirrors_and_caps() -> void:
	var sword: AvatarPartData = _weapon(SWORD)
	var left: Rect2i = WeaponAttack.get_range(sword, 5, Vector2i.ZERO, true)
	var right: Rect2i = WeaponAttack.get_range(sword, 5, Vector2i.ZERO, false)
	assert_true(left.has_area())
	assert_eq(right, Rect2i(-left.end.x, left.position.y, left.size.x, left.size.y))
	var capped: Rect2i = WeaponAttack.get_range(sword, 5, Vector2i.ZERO, true, 0, 65)
	assert_eq(capped.position.x, maxi(left.position.x, -65))
	var shifted: Rect2i = WeaponAttack.get_range(sword, 5, Vector2i(100, 200), true)
	assert_eq(shifted.position, left.position + Vector2i(100, 200))


func test_range_table() -> void:
	var table: Array = []
	for weapon_id: int in [SWORD, SPEAR, TWO_HANDED_SWORD, CLAW, BOW, 1392000]:
		for action: int in [5, 9, 16, 19, 25]:
			for mastery: int in [0, 5, 10]:
				table.append(
					[
						weapon_id,
						action,
						mastery,
						WeaponAttack.get_range(_weapon(weapon_id), action, Vector2i.ZERO, true, mastery),
					]
				)
	assert_snapshot("life/weapon_range_table", table)
