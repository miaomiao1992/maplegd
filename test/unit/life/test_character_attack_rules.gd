## CharacterAttack's static rules that need no field: the per-mob hit delay, push immunity and the
## knockback types of basic melee hits and melee skills (TryDoingMeleeAttack, QueueDamage; combat.md
## 18).
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/life/life_helpers.gd")


func _random(seed_value: int) -> CRand32:
	return CRand32.new(seed_value * 7919, seed_value * 104729 + 1, seed_value * 1299709 + 2)


func _pushing_weapon(chance: int) -> AvatarPartData:
	return Helpers.make_part(1302999, { "knockback": chance })


func test_mob_delay() -> void:
	assert_eq(CharacterAttack.get_mob_delay(0), 0)
	assert_eq(CharacterAttack.get_mob_delay(1), 90)
	assert_eq(CharacterAttack.get_mob_delay(5), 450)


func test_push_immunity_keys() -> void:
	assert_false(CharacterAttack.is_push_immune(Assets.mob(2)))
	assert_true(CharacterAttack.is_push_immune(Assets.mob(700000)), "Mushmom is a boss")
	for key: String in ["defenseMob", "ignoreMoveImpact", "boss", "invincible"]:
		assert_true(CharacterAttack.is_push_immune(Helpers.make_mob({ key: 1 })), key)
		assert_false(CharacterAttack.is_push_immune(Helpers.make_mob({ key: 0 })), key)


## Type 2 when the draw % 100 is under the weapon's knockback (0..100), else 1; immune mobs draw
## nothing.
func test_roll_knockback() -> void:
	var mob: MobData = Assets.mob(2)
	assert_eq(CharacterAttack.roll_knockback(_pushing_weapon(100), mob, _random(1)), 2)
	assert_eq(CharacterAttack.roll_knockback(_pushing_weapon(0), mob, _random(1)), 1)
	assert_eq(CharacterAttack.roll_knockback(_pushing_weapon(500), mob, _random(1)), 2)
	assert_eq(CharacterAttack.roll_knockback(null, mob, _random(1)), 1)
	var used: CRand32 = _random(4)
	var twin: CRand32 = _random(4)
	assert_eq(CharacterAttack.roll_knockback(_pushing_weapon(100), Assets.mob(700000), used), 1)
	assert_eq(used.next(), twin.next(), "no draw for an immune mob")
	used = _random(4)
	CharacterAttack.roll_knockback(_pushing_weapon(0), mob, used)
	twin = _random(4)
	twin.next()
	assert_eq(used.next(), twin.next(), "a draw even at 0 %")


## The bow's 20 % over many draws.
func test_roll_knockback_chance() -> void:
	var bow: AvatarPartData = Assets.avatar_part("Weapon", 1452000)
	var pushed: int = 0
	for seed_value: int in 200:
		if CharacterAttack.roll_knockback(bow, Assets.mob(2), _random(seed_value)) == 2:
			pushed += 1
	assert_between(pushed, 20, 70)


## Rush 5 (immune 1); a passed Power Knockback 2 (immune 1); process 1 rolls the weapon's chance
## (immune mobs still draw); other skills 1 without a draw.
func test_skill_knockback_types() -> void:
	var mob: MobData = Assets.mob(2)
	var boss: MobData = Assets.mob(700000)
	var always: AvatarPartData = _pushing_weapon(100)
	var rush: SkillData = Assets.skill(1101005)
	assert_eq(CharacterAttack.get_skill_knockback(rush, always, mob, false, _random(1)), 5)
	assert_eq(CharacterAttack.get_skill_knockback(rush, always, boss, false, _random(1)), 1)
	var power_knockback: SkillData = Assets.skill(CharacterAttack.POWER_KNOCKBACK)
	assert_eq(
		CharacterAttack.get_skill_knockback(power_knockback, always, mob, true, _random(1)),
		2,
	)
	assert_eq(
		CharacterAttack.get_skill_knockback(power_knockback, always, boss, true, _random(1)),
		1,
	)
	assert_eq(
		CharacterAttack.get_skill_knockback(power_knockback, always, mob, false, _random(1)),
		1,
	)
	var power_strike: SkillData = Assets.skill(1001001)
	assert_eq(CharacterAttack.get_skill_knockback(power_strike, always, mob, false, _random(1)), 2)
	assert_eq(
		CharacterAttack.get_skill_knockback(
			power_strike,
			_pushing_weapon(0),
			mob,
			false,
			_random(1),
		),
		1,
	)
	var used: CRand32 = _random(6)
	var twin: CRand32 = _random(6)
	assert_eq(CharacterAttack.get_skill_knockback(power_strike, always, boss, false, used), 1)
	twin.next()
	assert_eq(used.next(), twin.next(), "an immune mob still uses up the roll")


func test_skill_knockback_without_roll() -> void:
	var mob: MobData = Assets.mob(2)
	var always: AvatarPartData = _pushing_weapon(100)
	var both: SkillData = Helpers.make_skill(
		1,
		{ "processtype": 1, "additional_process": { "0": 19, "1": 27 } },
		{ },
	)
	var used: CRand32 = _random(2)
	var twin: CRand32 = _random(2)
	assert_eq(CharacterAttack.get_skill_knockback(both, always, mob, false, used), 1)
	assert_eq(used.next(), twin.next())
	var lucky_seven: SkillData = Assets.skill(DamageFormulas.LUCKY_SEVEN)
	used = _random(2)
	twin = _random(2)
	assert_eq(CharacterAttack.get_skill_knockback(lucky_seven, always, mob, false, used), 1)
	assert_eq(used.next(), twin.next())
